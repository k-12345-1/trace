import Foundation
import StoreKit
import Combine

/// Trace Pro: one subscription, billed monthly or yearly, bought through the
/// App Store.
///
/// Apple takes the payment. Apple Pay, the card on the Apple ID, or whatever
/// else the person has set up is the App Store's business, not Trace's, which is
/// why there is no card form anywhere in this app and no payment detail ever
/// reaches it. Apple requires that for a subscription unlocking features inside
/// the app, and it is also the arrangement that keeps Trace's promise that
/// nothing about you leaves the phone: a payment Trace never sees is a payment
/// Trace cannot leak.
///
/// Entitlement is read from StoreKit itself rather than from a flag Trace writes
/// down. A local flag would be one canceled subscription away from being a lie,
/// and it would be trivially editable on a jailbroken device. `Transaction`
/// is the truth, it is verified by Apple, and it survives a reinstall.
@MainActor
final class Subscription: ObservableObject {

    static let shared = Subscription()

    /// Two products, one subscription. Same features either way: the choice is
    /// how often it bills, not what you get, because a cheaper tier that takes
    /// something away would make the paywall a menu rather than a decision.
    enum Plan: String, CaseIterable, Identifiable {
        case yearly  = "co.traceclimb.pro.yearly"
        case monthly = "co.traceclimb.pro.monthly"

        var id: String { rawValue }

        /// The subscription's own name, as App Store Connect carries it.
        ///
        /// Guideline 3.1.2(c) asks for the title of the auto-renewing
        /// subscription on the screen that sells it. "Yearly" is the billing
        /// period, not the title, so the row now names the product.
        var title: String { self == .yearly ? "Trace Pro, yearly" : "Trace Pro, monthly" }
    }

    static var productIDs: [String] { Plan.allCases.map(\.rawValue) }

    /// What the store says right now.
    @Published private(set) var isPro = false
    /// Pro without a purchase: the account is on the comped list. Shown as
    /// such, so nobody reads a price they were never charged.
    @Published private(set) var isComped = false
    /// The plan actually being paid for, and when it renews, read off the
    /// transaction rather than off whatever the paywall had selected. Nil when
    /// nothing is active.
    @Published private(set) var active: (plan: Plan, renews: Date?)?
    /// The products, once the App Store has handed them over. Empty while
    /// loading, and empty forever if the device is offline, which the paywall
    /// has to survive.
    @Published private(set) var products: [Plan: Product] = [:]
    /// Which one the paywall has selected. Yearly leads because it is the
    /// cheaper way to pay for the same thing.
    @Published var plan: Plan = .yearly
    @Published private(set) var isPurchasing = false

    /// Whether the App Store has answered yet.
    ///
    /// The paywall used to have no idea. It drew the fallback prices whether
    /// the products had arrived or not, so an offline phone showed a finished
    /// screen with a live Subscribe button on it, and the only way to find out
    /// the store had never answered was to press that button and be told so.
    /// A button that cannot succeed should say so before it is pressed.
    enum StoreState { case loading, ready, unavailable }
    @Published private(set) var storeState: StoreState = .loading
    var canBuy: Bool { products[plan] != nil }
    /// Set when a purchase fails for a reason worth showing. Cancellation is not
    /// one: someone who taps Cancel does not need to be told they canceled.
    @Published var problem: String?

    private var updates: Task<Void, Never>?

    private init() {
        // Started before anything else. A subscription can change outside the
        // app (renewal, cancellation, a refund, a family member's purchase) and
        // this is the only way Trace hears about it.
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if case .verified(let t) = result { await t.finish() }
                await self.refresh()
            }
        }
        Task { await load(); await refresh() }
        // A comp is tied to the account, so signing in or out re-reads it.
        accountWatch = Store.shared.$account
            .map { $0?.email }
            .removeDuplicates()
            .sink { [weak self] _ in Task { await self?.refresh() } }
    }

    private var accountWatch: AnyCancellable?

    // MARK: Comps

    /// Accounts that have Pro without paying for it. The owner's own, so the
    /// app can be used and demonstrated without a live subscription on every
    /// phone it is installed on. An address here is not a secret and the App
    /// Store sees it as nothing: StoreKit is never asked.
    /// The demo climber is here too, and in a shipped build it is a real
    /// account: demo@trace.co exists in Supabase, confirmed, so App Review
    /// signs in with it like anybody else and this entry is what gives them
    /// Pro to look at. The Debug-only shortcut on the sign-in screen is a
    /// convenience for a simulator with no network, not the mechanism.
    nonisolated static let comped: Set<String> = ["knrobinson1023@gmail.com",
                                                  DemoAccount.email]

    // MARK: Whose subscription it is

    /// The account that bought Pro on this phone.
    ///
    /// StoreKit knows about an Apple ID, not about a Trace account, so on a
    /// phone that two people sign into the second one inherited the first
    /// one's subscription. The buyer is written down when the purchase or the
    /// restore happens, and a different account signing in sees the paywall.
    nonisolated private static var buyerURL: URL {
        Store.documents.appendingPathComponent("buyer.json")
    }

    nonisolated static func buyer() -> String? {
        guard let data = try? Data(contentsOf: buyerURL) else { return nil }
        return try? JSONDecoder().decode(String.self, from: data)
    }

    nonisolated static func recordBuyer(_ key: String?) {
        guard let key, let data = try? JSONEncoder().encode(key) else { return }
        try? data.write(to: buyerURL, options: .atomic)
    }

    /// Whether a subscription on this Apple ID belongs to whoever is signed in.
    ///
    /// A purchase nobody is written against belongs to whoever is here: it was
    /// made before Trace wrote this down, or restored onto a fresh install,
    /// and refusing it would lock the person who paid out of what they paid
    /// for. That is the worse mistake of the two, and Restore a purchase is
    /// the way back from the other one.
    nonisolated static func belongs(buyer: String?, to account: String?) -> Bool {
        guard let buyer else { return true }
        guard let account else { return false }
        return buyer == account
    }

    nonisolated static func isComped(_ email: String?) -> Bool {
        guard let email else { return false }
        return comped.contains(email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    deinit { updates?.cancel() }

    // MARK: Reading the store

    /// Ask the App Store for the two products.
    ///
    /// Called on every appearance of the paywall rather than once at launch.
    /// Once was the bug: `Subscription` is a singleton built the first time
    /// anything touches it, which on a cold launch is before the phone has
    /// finished joining a network, and nothing ever asked again. The store
    /// stayed permanently empty for the life of the process and every purchase
    /// failed with a message about the connection on a phone that was online.
    ///
    /// A failure is distinguished from an answer. `Product.products(for:)`
    /// returns only the ids the store recognises, so an empty array is the App
    /// Store saying these products do not exist, which is a different problem
    /// from not reaching it at all, and a person can act on neither if both
    /// read the same.
    @discardableResult
    func load() async -> Bool {
        do {
            let fetched = try await Product.products(for: Self.productIDs)
            products = Dictionary(uniqueKeysWithValues: fetched.compactMap { p in
                Plan(rawValue: p.id).map { ($0, p) }
            })
            storeState = products.isEmpty ? .unavailable : .ready
        } catch {
            products = [:]
            storeState = .unavailable
        }
        return storeState == .ready
    }

    /// The live entitlement, straight from StoreKit.
    func refresh() async {
        isComped = Self.isComped(Store.shared.account?.email)
        if isComped { isPro = true; active = nil; return }
        let account = Store.shared.account?.ownerKey
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result,
                  let plan = Plan(rawValue: t.productID),
                  t.revocationDate == nil else { continue }
            // An expired subscription still appears here, so the date is checked
            // rather than assumed.
            if let expiry = t.expirationDate, expiry < .now { continue }
            // And whose it is. A subscription on this Apple ID is not
            // everybody who signs into this phone's subscription.
            guard Self.belongs(buyer: Self.buyer(), to: account) else { continue }
            if Self.buyer() == nil { Self.recordBuyer(account) }
            active = (plan, t.expirationDate)
            isPro = true
            return
        }
        active = nil
        isPro = false
    }

    // MARK: Buying

    /// Returns true when the purchase went through, so the caller can carry on
    /// into whatever the person was trying to do.
    @discardableResult
    func buy() async -> Bool {
        isPurchasing = true
        defer { isPurchasing = false }

        // One more try before giving up. The products may simply not have
        // arrived yet: the paywall can be opened within a second of launch, and
        // the first request can lose a race with the network coming up.
        if products[plan] == nil { await load() }
        guard let product = products[plan] else {
            problem = "Trace could not reach the App Store to load its prices. Check your connection and try again."
            return false
        }

        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let t) = verification else {
                    problem = "That purchase could not be verified by Apple."
                    return false
                }
                await t.finish()
                // Whoever is signed in paid for it.
                Self.recordBuyer(Store.shared.account?.ownerKey)
                await refresh()
                return isPro
            case .pending:
                // Ask to Buy, or a payment the bank still has to approve.
                problem = "That purchase is waiting on approval. Trace will unlock as soon as it goes through."
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            problem = error.localizedDescription
            return false
        }
    }

    /// For someone who already paid on another device, or who reinstalled.
    /// Apple requires this control to exist wherever a purchase can be made.
    func restore() async {
        do {
            try await AppStore.sync()
            // Restoring is how somebody says "this one is mine": a reinstall,
            // a second device, or a phone whose last owner is written down as
            // somebody else. It needs their own Apple ID to produce anything.
            Self.recordBuyer(Store.shared.account?.ownerKey)
            await refresh()
            if !isPro { problem = "No subscription was found on this Apple ID." }
        } catch {
            problem = error.localizedDescription
        }
    }

    // MARK: Display

    /// The price as the App Store formats it, in the person's own currency.
    ///
    /// Nil when the store has not handed the products over. There used to be
    /// hard-coded dollar figures here, on the reasoning that an offer with no
    /// price on it is worse than an offer with a stale one. That is true in
    /// the United States and wrong everywhere else: the fallback renders in
    /// the wrong currency for most of the world, and a wrong price on a
    /// subscription screen is what guideline 3.1.2 is about. The button is
    /// disabled in this state and the screen already says the prices could
    /// not be loaded, so showing nothing costs a sale that could not have
    /// happened anyway.
    func price(_ plan: Plan) -> String? { products[plan]?.displayPrice }

    func period(_ plan: Plan) -> String {
        plan == .yearly ? "year" : "month"
    }

    var priceText: String? { price(plan) }
    var periodText: String { period(plan) }

    /// What the Subscription screen says, which is what is being paid for
    /// rather than what the paywall happens to have selected. Somebody on the
    /// monthly plan was shown the yearly price, because the paywall opens on
    /// yearly and nothing reset it afterwards.
    var activePlanName: String { active.map { $0.plan.title } ?? "Trace Pro" }
    var activePriceText: String? { active.flatMap { price($0.plan) } }
    var activePeriodText: String? { active.map { period($0.plan) } }

    /// When it renews, as a date a person reads. Nil when the store has not
    /// said, which happens on a comped account and in the sandbox.
    var renewalText: String? {
        guard let renews = active?.renews else { return nil }
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: renews)
    }

    /// What a year costs when paid monthly, so the yearly saving is a number
    /// rather than a claim. Nil when the two prices are not comparable.
    var yearlySaving: Int? {
        // Nil, not 50. The old fallback worked out the saving from the two
        // hard-coded dollar figures, so a phone that could not reach the
        // store showed a discount claim computed from prices it was not
        // being offered. A saving is a comparison of two real prices or it
        // is nothing. The paywall already draws this only when it is there.
        guard let m = products[.monthly]?.price, let y = products[.yearly]?.price else {
            return nil
        }
        let full = m * 12
        guard full > y, full > 0 else { return nil }
        return Int((((full - y) / full) * 100 as Decimal as NSDecimalNumber).doubleValue.rounded())
    }

    /// The yearly price said per month, which is how people compare the two.
    var yearlyPerMonth: String? {
        // Same rule as the price itself: no product, no figure. The format
        // style belongs to the product too, so without one there is not even
        // a currency to render this in.
        guard let y = products[.yearly] else { return nil }
        return y.priceFormatStyle.format(y.price / 12)
    }
}
