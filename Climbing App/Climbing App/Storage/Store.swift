import Foundation
import SwiftUI

/// Everything stays on the phone. Nothing is uploaded, so there is no account,
/// no backend, and no question about filming other people in a gym.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var climbs: [Climb] = []
    /// The one thing you are working on. Persists across sessions until it improves.
    @Published private(set) var focus: Focus?
    @Published private(set) var gyms: [Gym] = []
    /// Who is signed in. Identity only: nothing about this moves climbs off the phone.
    @Published private(set) var account: Account?
    /// Whether this sign-in should survive the app closing.
    ///
    /// nil means the question has not been put yet, which is the state straight
    /// after signing in. The answer needs no file of its own: keeping someone
    /// signed in *is* writing their account to disk, so the presence of that
    /// file at launch is the answer.
    @Published private(set) var staySignedIn: Bool?
    @Published private(set) var session: Session?
    @Published private(set) var routes: [Route] = []
    /// Your height and reach. Optional: everything works without it, in body lengths.
    @Published private(set) var body: BodyProfile = .empty
    /// Where each hold type sits for this climber, moved by their corrections.
    @Published private(set) var holdPrototypes = HoldShapeEngine.defaultPrototypes
    /// How many route scans have been completed on this phone, ever.
    ///
    /// Counted rather than derived from `routes.count`, because deleting a route
    /// must not hand back a free scan. It is the number of times the work was
    /// done, not the number of results still kept.
    @Published private(set) var scansUsed = 0

    static let shared = Store()

    nonisolated static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    nonisolated static var videosDirectory: URL {
        let url = documents.appendingPathComponent("Clips", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    nonisolated private static var indexURL: URL { documents.appendingPathComponent("climbs.json") }
    nonisolated private static var focusURL: URL { documents.appendingPathComponent("focus.json") }
    nonisolated private static var gymsURL: URL { documents.appendingPathComponent("gyms.json") }
    nonisolated private static var routesURL: URL { documents.appendingPathComponent("routes.json") }
    nonisolated private static var accountURL: URL { documents.appendingPathComponent("account.json") }
    nonisolated private static var bodyURL: URL { documents.appendingPathComponent("body.json") }
    nonisolated private static var scansURL: URL { documents.appendingPathComponent("scans.json") }
    nonisolated private static var holdSenseURL: URL { documents.appendingPathComponent("holdsense.json") }
    /// Who the climbs on this phone belong to.
    nonisolated private static var ownerURL: URL { documents.appendingPathComponent("owner.json") }

    nonisolated static var routePhotosDirectory: URL {
        let url = documents.appendingPathComponent("Routes", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private init() { load() }

    func load() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let data = try? Data(contentsOf: Self.indexURL) {
            climbs = (try? decoder.decode([Climb].self, from: data))?
                .sorted { $0.recordedAt > $1.recordedAt } ?? []
        }
        if let data = try? Data(contentsOf: Self.focusURL) {
            focus = try? decoder.decode(Focus.self, from: data)
        }
        if let data = try? Data(contentsOf: Self.gymsURL) {
            gyms = (try? decoder.decode([Gym].self, from: data)) ?? []
        }
        if let data = try? Data(contentsOf: Self.routesURL) {
            routes = (try? decoder.decode([Route].self, from: data)) ?? []
        }
        if let data = try? Data(contentsOf: Self.accountURL) {
            account = try? decoder.decode(Account.self, from: data)
        }
        // An account on disk is someone who asked to be kept signed in, so they
        // go straight through rather than being asked again.
        staySignedIn = account != nil ? true : nil
        if let data = try? Data(contentsOf: Self.scansURL) {
            scansUsed = (try? decoder.decode(Int.self, from: data)) ?? 0
        } else {
            // No counter file, but routes on disk: this phone scanned before the
            // counter existed. Seed it from what is there rather than handing
            // back a free scan to someone who has already had several.
            scansUsed = routes.count
        }
        if let data = try? Data(contentsOf: Self.bodyURL) {
            body = (try? decoder.decode(BodyProfile.self, from: data)) ?? .empty
        }
        if let data = try? Data(contentsOf: Self.holdSenseURL),
           let learned = try? decoder.decode([ClimbNotes.HoldType: HoldShapeEngine.Features].self, from: data) {
            holdPrototypes = HoldShapeEngine.defaultPrototypes.merging(learned) { _, l in l }
        }
        // The tokens live in the keychain, never beside the climbs.
        session = Keychain.load()

        // Phones that recorded climbs before anyone was named as their owner:
        // they belong to whoever was signed in, which is whoever is on disk.
        // Without this an upgrade would look like a stranger arriving and take
        // the climber's own history away from them.
        if owner == nil, let key = account?.ownerKey { owner = key; persistOwner() }

        // Re-judge the focus at launch. Without this a focus that was already met
        // keeps showing as open until the next climb happens to be saved.
        refreshFocus()
    }

    func save(_ climb: Climb) {
        climbs.insert(climb, at: 0)
        persist()
        refreshFocus()
    }

    /// The climber's verdict on a finding. Tapping the same thumb again
    /// withdraws it.
    func rate(_ finding: Finding, in climb: Climb, helpful: Bool) {
        guard let c = climbs.firstIndex(where: { $0.id == climb.id }),
              let f = climbs[c].findings.firstIndex(where: { $0.id == finding.id }) else { return }
        climbs[c].findings[f].helpful = climbs[c].findings[f].helpful == helpful ? nil : helpful
        persist()
    }

    func delete(_ climb: Climb) {
        try? FileManager.default.removeItem(at: climb.videoURL)
        Thumbnails.remove(for: climb)
        climbs.removeAll { $0.id == climb.id }
        persist()
        refreshFocus()
    }

    // MARK: Focus

    func refreshFocus() {
        focus = FocusEngine.evaluate(existing: focus, climbs: climbs)
        persistFocus()
    }

    /// Retire the current focus by hand, for when the climber disagrees with it.
    func dismissFocus() {
        guard var f = focus else { return }
        f.resolvedAt = Date()
        focus = f
        persistFocus()
    }

    private func persistFocus() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let focus, let data = try? encoder.encode(focus) else {
            try? FileManager.default.removeItem(at: Self.focusURL)
            return
        }
        try? data.write(to: Self.focusURL, options: .atomic)
    }

    /// What the climber said about one attempt. Cleared rather than stored when
    /// they empty it, so a note taken back leaves nothing behind.
    func setNotes(_ notes: ClimbNotes, for climb: Climb) {
        guard let i = climbs.firstIndex(where: { $0.id == climb.id }) else { return }
        climbs[i].notes = notes.isEmpty ? nil : notes
        persist()
    }

    func rename(_ climb: Climb, to label: String) {
        guard let i = climbs.firstIndex(where: { $0.id == climb.id }) else { return }
        climbs[i].label = label
        persist()
    }

    /// Renames every attempt in a library entry at once.
    ///
    /// The entry only exists because its attempts share a label, so renaming one
    /// of them would silently split the route in two.
    func rename(_ entry: LibraryEntry, to label: String) {
        let ids = Set(entry.attempts.map(\.id))
        for i in climbs.indices where ids.contains(climbs[i].id) {
            climbs[i].label = label
        }
        persist()
    }

    /// Deletes every attempt in a library entry.
    func delete(_ entry: LibraryEntry) {
        for climb in entry.attempts {
            try? FileManager.default.removeItem(at: climb.videoURL)
            Thumbnails.remove(for: climb)
        }
        let ids = Set(entry.attempts.map(\.id))
        climbs.removeAll { ids.contains($0.id) }
        persist()
        refreshFocus()
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(climbs) else { return }
        try? data.write(to: Self.indexURL, options: .atomic)
    }

    // MARK: Account

    /// Signs in for this session only. Nothing is written until the climber
    /// says whether they want to be kept signed in, so declining costs no
    /// cleanup: there is simply nothing on disk to remove.
    func signedIn(session: Session, name: String = "") {
        self.session = session
        var acc = Account.signedIn(session: session, name: name)
        // Keep a name already typed on this phone rather than losing it on sign-in.
        if acc.name.isEmpty, let existing = account, !existing.name.isEmpty {
            acc.name = existing.name
        }
        account = acc
        staySignedIn = nil
        if let key = acc.ownerKey { claim(key) }
    }

    /// The answer to that question.
    func keepSignedIn(_ keep: Bool) {
        staySignedIn = keep
        guard keep else { return }
        if let session { Keychain.save(session) }
        persistAccount()
    }

    /// An account that belongs to this phone and to nothing else.
    ///
    /// `staySignedIn` is answered here rather than asked. The question means
    /// "should Trace keep your session on this phone", and a local account has
    /// no session: saying no would delete the only record of who is using the
    /// app and drop the climber straight back onto the screen they just left.
    func continueLocally(name: String) {
        session = nil
        Keychain.clear()
        // Typing the demo climber's address where the name goes starts the
        // demo climber, who has Pro without paying for it. There is no sign-in
        // in this build, so this screen is the only way in and therefore the
        // only place such a thing can live.
        //
        // Debug only, for the same reason the demo pair on the sign-in screen
        // is: shipped, a name anybody could guess that hands out a paid
        // subscription is a hole in the subscription rather than a way to
        // demonstrate the app. Xcode builds Debug, which is where it is wanted.
        #if DEBUG
        account = DemoAccount.named(name) ? DemoAccount.account() : .local(name: name)
        #else
        account = .local(name: name)
        #endif
        staySignedIn = true
        persistAccount()
    }

    /// Clears the identity and the tokens. Climbs are not touched: they belong to
    /// the phone, and signing out of an identity should never delete a person's
    /// training history.
    /// Sign in as the demo climber: an account with no server behind it.
    ///
    /// Trace cannot be used without an account, and there is no auth server yet,
    /// which would otherwise leave the app unreachable on a fresh install. This
    /// is the way in. It is a real account as far as the app is concerned, it is
    /// written to this phone like any other, and everything it records stays
    /// here, because that was always true.
    func signedInAsDemo() {
        session = nil
        account = DemoAccount.account()
        staySignedIn = nil
        persistAccount()
    }

    /// Whose climbs these are: the account id of the last person to use the
    /// phone. Nil on a phone nobody has signed into yet.
    private var owner: String? = {
        guard let data = try? Data(contentsOf: ownerURL) else { return nil }
        return try? JSONDecoder().decode(String.self, from: data)
    }()

    private func persistOwner() {
        guard let owner, let data = try? JSONEncoder().encode(owner) else { return }
        try? data.write(to: Self.ownerURL, options: .atomic)
    }

    /// Hand the phone over to whoever has just signed in.
    ///
    ///
    /// Everything Trace records stays on the phone, which is the point of it,
    /// but it still belongs to a person rather than to a device. Somebody
    /// signing into their own account on a friend's phone, or on a demo phone
    /// at a gym, must not open the app and find somebody else's climbs, photos
    /// of their walls and their training history sitting there. So the climbs
    /// are stamped with the account that made them, and a different account
    /// arriving starts empty.
    ///
    /// The same person signing back in keeps everything: signing out has never
    /// deleted a climb and still does not.
    private func claim(_ key: String) {
        defer { owner = key; persistOwner() }
        if Store.handsOver(from: owner, to: key) { wipeTheClimbing() }
    }

    /// Whether the phone is changing hands. A phone nobody has claimed keeps
    /// what is on it: a climber who used Trace before accounts existed, or
    /// before signing in for the first time, is not a stranger to their own
    /// climbs.
    nonisolated static func handsOver(from owner: String?, to key: String) -> Bool {
        guard let owner else { return false }
        return owner != key
    }

    /// Everything the climbing is made of, gone. Not the account being signed
    /// in, and not the subscription, which belongs to an Apple ID rather than
    /// to Trace.
    private func wipeTheClimbing() {
        let fm = FileManager.default
        for url in [Self.indexURL, Self.focusURL, Self.gymsURL, Self.routesURL,
                    Self.bodyURL, Self.scansURL, Self.holdSenseURL] {
            try? fm.removeItem(at: url)
        }
        for dir in [Self.videosDirectory, Self.routePhotosDirectory,
                    Self.documents.appendingPathComponent("Thumbs", isDirectory: true)] {
            try? fm.removeItem(at: dir)
        }
        climbs = []
        focus = nil
        gyms = []
        routes = []
        body = .empty
        holdPrototypes = HoldShapeEngine.defaultPrototypes
        scansUsed = 0
    }

    func signOut() {
        if let session { Task { await AuthClient.signOut(session: session) } }
        session = nil
        account = nil
        Keychain.clear()
        try? FileManager.default.removeItem(at: Self.accountURL)
    }

    /// Refreshes an expired token in the background. A failure is not fatal:
    /// everything the app does works offline anyway.
    func refreshSessionIfNeeded() async {
        guard let current = session, current.isExpired, AuthClient.isConfigured else { return }
        if let renewed = try? await AuthClient.refresh(session: current) {
            session = renewed
            Keychain.save(renewed)
        }
    }

    private func persistAccount() {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        guard let account, let data = try? e.encode(account) else { return }
        try? data.write(to: Self.accountURL, options: .atomic)
    }

    /// Editing who you are, rather than signing in as someone else.
    func updateAccount(name: String, place: String) {
        guard var acc = account else { return }
        acc.name = name.trimmingCharacters(in: .whitespaces)
        acc.place = place.trimmingCharacters(in: .whitespaces)
        account = acc
        persistAccount()
    }

    // MARK: Gyms and routes

    @discardableResult
    func addGym(named name: String, venueID: String? = nil) -> Gym {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let existing = gyms.first(where: {
            $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }) {
            // Adding from Explore a gym that was typed by hand earlier. Keep the
            // one that has the climbs in it and give it the id, so the directory
            // recognizes it from now on.
            if existing.venueID == nil, let venueID,
               let i = gyms.firstIndex(where: { $0.id == existing.id }) {
                gyms[i].venueID = venueID
                persistGyms()
                return gyms[i]
            }
            return existing
        }
        let gym = Gym(name: trimmed, venueID: venueID)
        gyms.append(gym)
        persistGyms()
        return gym
    }

    nonisolated static var gymImagesDirectory: URL {
        let dir = documents.appendingPathComponent("GymImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Puts a picture on a gym, replacing any it already had.
    func setImage(_ data: Data, for gym: Gym) {
        guard let i = gyms.firstIndex(where: { $0.id == gym.id }) else { return }
        if let old = gyms[i].imageURL { try? FileManager.default.removeItem(at: old) }
        let name = "\(gym.id.uuidString).jpg"
        let url = Self.gymImagesDirectory.appendingPathComponent(name)
        guard (try? data.write(to: url, options: .atomic)) != nil else { return }
        gyms[i].imageFilename = name
        persistGyms()
    }

    func clearImage(for gym: Gym) {
        guard let i = gyms.firstIndex(where: { $0.id == gym.id }) else { return }
        if let old = gyms[i].imageURL { try? FileManager.default.removeItem(at: old) }
        gyms[i].imageFilename = nil
        persistGyms()
    }

    func deleteGym(_ gym: Gym) {
        if let image = gym.imageURL { try? FileManager.default.removeItem(at: image) }
        routes.filter { $0.gymID == gym.id }.forEach { deleteRoute($0) }
        gyms.removeAll { $0.id == gym.id }
        persistGyms()
    }

    /// The route the scan screen just saved. The home stack opens it and
    /// clears it; saving a route and landing back on the add menu left the
    /// climber to go and find what they had just made.
    @Published var justSaved: Route?

    func save(_ route: Route) {
        if let i = routes.firstIndex(where: { $0.id == route.id }) {
            routes[i] = route
        } else {
            routes.insert(route, at: 0)
            scansUsed += 1
            try? JSONEncoder().encode(scansUsed).write(to: Self.scansURL, options: .atomic)
        }
        persistRoutes()
    }

    /// How many free goes there are before Trace asks to be paid for.
    ///
    /// Three, and they are spent on anything that produces feedback: a climb
    /// recorded, a clip imported, or a wall scanned. One was never enough to
    /// judge the app by. Nobody can tell from a screenshot whether the tracking
    /// copes with their gym's lighting or their phone's angle, and a climber
    /// who gets one clip back has seen the app work once, not seen what it is
    /// for. Three is enough to compare two attempts at the same problem, which
    /// is the thing Trace actually does.
    static let freeAnalyses = 3

    /// Everything that has cost one of the free goes: clips analyzed and walls
    /// scanned.
    var analysesUsed: Int { climbs.count + scansUsed }

    /// Whether the next clip or scan opens, or the paywall does.
    var needsPro: Bool { analysesUsed >= Self.freeAnalyses }

    /// How many are left, for the screen that says so.
    var freeAnalysesLeft: Int { max(0, Self.freeAnalyses - analysesUsed) }

    /// Kept for the scanner's own call site, which asks the same question.
    var scanNeedsPro: Bool { needsPro }

    func deleteRoute(_ route: Route) {
        try? FileManager.default.removeItem(at: route.photoURL)
        routes.removeAll { $0.id == route.id }
        persistRoutes()
    }

    func toggleSent(_ route: Route) {
        guard let i = routes.firstIndex(where: { $0.id == route.id }) else { return }
        routes[i].sent.toggle()
        persistRoutes()
    }

    func routes(in gym: Gym) -> [Route] {
        routes.filter { $0.gymID == gym.id }.sorted { $0.scannedAt > $1.scannedAt }
    }

    func routeCount(in gym: Gym) -> (total: Int, sent: Int) {
        let r = routes(in: gym)
        return (r.count, r.filter(\.sent).count)
    }

    /// Writes a scanned wall photo into the container and returns its filename.
    func saveRoutePhoto(_ data: Data) throws -> String {
        let name = "\(UUID().uuidString).jpg"
        try data.write(to: Self.routePhotosDirectory.appendingPathComponent(name), options: .atomic)
        return name
    }

    private func persistGyms() {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        try? e.encode(gyms).write(to: Self.gymsURL, options: .atomic)
    }
    private func persistRoutes() {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
        try? e.encode(routes).write(to: Self.routesURL, options: .atomic)
    }

    /// Copies a clip into the app container and keeps the returned filename.
    func importVideo(from source: URL) throws -> String {
        let name = "\(UUID().uuidString).mov"
        let dest = Self.videosDirectory.appendingPathComponent(name)
        try FileManager.default.copyItem(at: source, to: dest)
        return name
    }

    /// Deletes the account and everything on this phone with it.
    ///
    /// The server goes first, deliberately. If the account record cannot be
    /// deleted, nothing local is touched and this throws: wiping the phone on a
    /// failed call would leave the account alive with every trace of it gone
    /// from the only device that could ask about it again. A local-only account
    /// has no server call to make and cannot fail here.
    func deleteAccount() async throws {
        if let session { try await AuthClient.deleteAccount(session: session) }
        deleteEverything()
    }

    /// Removes everything Trace holds on this phone, then signs out.
    ///
    /// The phone is where everything is, so this is the whole of the deletion
    /// for a local account and the second half of it for a signed-in one.
    /// `deleteAccount()` above is the way in; this is not called on its own.
    private func deleteEverything() {
        for climb in climbs {
            try? FileManager.default.removeItem(at: climb.videoURL)
            Thumbnails.remove(for: climb)
        }
        for url in [Self.indexURL, Self.focusURL, Self.gymsURL, Self.routesURL,
                    Self.accountURL, Self.bodyURL, Self.scansURL, Self.holdSenseURL] {
            try? FileManager.default.removeItem(at: url)
        }
        EfficiencyCache.forgetEverything()
        try? FileManager.default.removeItem(at: Self.routePhotosDirectory)
        try? FileManager.default.removeItem(at: Self.videosDirectory)
        try? FileManager.default.removeItem(at: Thumbnails.directory)

        climbs = []; focus = nil; gyms = []; routes = []; body = .empty; scansUsed = 0
        Keychain.clear()
        session = nil
        account = nil
    }

    // MARK: The figure's body

    /// The proportions the climbing figure is drawn with: this person's own,
    /// read off every clip Trace could track, with the profile's height and
    /// span standing in until there is footage.
    var figureShape: BetaEngine.Shape {
        let frames = climbs.filter { $0.metrics.isTrustworthy }.flatMap(\.frames)
        return BodyMeasure.shape(from: frames, fallback: BetaEngine.Shape(body)) ?? BetaEngine.Shape(body)
    }

    // MARK: Hold sense

    /// The scanned route a climb is an attempt on, by name, same gym first.
    func route(for climb: Climb) -> Route? {
        let key = climb.label.trimmingCharacters(in: .whitespaces).lowercased()
        guard !key.isEmpty else { return nil }
        let named = routes.filter { $0.name.trimmingCharacters(in: .whitespaces).lowercased() == key }
        return named.first { $0.gymID == climb.gymID } ?? named.first
    }

    /// The climber's tags, set against what Trace guessed, moving the guess.
    func learnHolds(from features: [HoldShapeEngine.Features?], chosen: Set<ClimbNotes.HoldType>) {
        var p = holdPrototypes
        HoldShapeEngine.learn(from: features, chosen: chosen, prototypes: &p)
        holdPrototypes = p
        try? JSONEncoder().encode(p).write(to: Self.holdSenseURL, options: .atomic)
    }

    // MARK: Body

    func updateBody(_ profile: BodyProfile) {
        body = profile
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try? encoder.encode(profile).write(to: Self.bodyURL, options: .atomic)
    }

    // MARK: Attempt grouping
    //
    // Attempts on the same route, grouped by the free-text label the user typed.
    // This is what makes attempt-over-attempt comparison possible without the app
    // ever knowing anything about the wall.

    /// The library: one entry per route, every attempt on it gathered together.
    /// Untitled climbs stay separate, because an empty label is not a route name
    /// shared with anything else.
    func library() -> [LibraryEntry] {
        var grouped: [String: [Climb]] = [:]
        var loose: [Climb] = []
        for climb in climbs {
            let key = climb.label.trimmingCharacters(in: .whitespaces).lowercased()
            if key.isEmpty { loose.append(climb) } else { grouped[key, default: []].append(climb) }
        }
        var out = grouped.values.map { LibraryEntry(attempts: $0) }
        out += loose.map { LibraryEntry(attempts: [$0]) }
        return out.sorted { $0.lastClimbed > $1.lastClimbed }
    }

    // The three decisions about filing are pure functions on arrays, so they can
    // be tested without a singleton that writes to disk. The methods below are
    // the store applying them to its own state.

    /// Every attempt filmed at one gym, newest first.
    nonisolated static func climbs(_ all: [Climb], in gymID: UUID) -> [Climb] {
        all.filter { $0.gymID == gymID }
            .sorted { $0.recordedAt > $1.recordedAt }
    }

    /// Filing an attempt applies to every attempt on the same route, because
    /// attempts on one route are attempts at one gym. An untitled climb has no
    /// route to spread across, so it files alone.
    nonisolated static func filing(_ gymID: UUID?, for climb: Climb, in all: [Climb]) -> [Climb] {
        let key = climb.label.trimmingCharacters(in: .whitespaces).lowercased()
        return all.map { other in
            var copy = other
            let otherKey = other.label.trimmingCharacters(in: .whitespaces).lowercased()
            if other.id == climb.id || (!key.isEmpty && otherKey == key) {
                copy.gymID = gymID
            }
            return copy
        }
    }

    /// The gym to offer by default: wherever you were last time, or the only
    /// gym there is. Never a guess from your location, because the phone being
    /// near a gym is not the same as you climbing in it.
    nonisolated static func likelyGym(climbs: [Climb], gyms: [Gym]) -> Gym? {
        let recent = climbs.sorted { $0.recordedAt > $1.recordedAt }
            .compactMap(\.gymID).first
        if let recent, let gym = gyms.first(where: { $0.id == recent }) { return gym }
        return gyms.count == 1 ? gyms.first : nil
    }

    func climbs(in gym: Gym) -> [Climb] { Self.climbs(climbs, in: gym.id) }

    /// The library, narrowed to one gym: one entry per route climbed there.
    func library(in gym: Gym) -> [LibraryEntry] {
        let ids = Set(climbs(in: gym).map(\.id))
        return library()
            .map { LibraryEntry(attempts: $0.attempts.filter { ids.contains($0.id) }) }
            .filter { !$0.attempts.isEmpty }
            .sorted { $0.lastClimbed > $1.lastClimbed }
    }

    /// Files an attempt at a gym, or removes the association when passed nil.
    func setGym(_ gymID: UUID?, for climb: Climb) {
        climbs = Self.filing(gymID, for: climb, in: climbs)
        persist()
    }

    var likelyGym: Gym? { Self.likelyGym(climbs: climbs, gyms: gyms) }

    /// Marks one attempt as topped out, or un-marks it.
    func toggleSent(_ climb: Climb) {
        guard let i = climbs.firstIndex(where: { $0.id == climb.id }) else { return }
        climbs[i].sent = !(climbs[i].sent ?? false)
        persist()
    }

    func attempts(matching label: String) -> [Climb] {
        let key = label.trimmingCharacters(in: .whitespaces).lowercased()
        guard !key.isEmpty else { return [] }
        return climbs
            .filter { $0.label.trimmingCharacters(in: .whitespaces).lowercased() == key }
            .sorted { $0.recordedAt < $1.recordedAt }
    }
}
