import Testing
import Foundation
@testable import ClimbingApp

/// The demo climber, who has Pro without paying for it.
///
/// Pro without paying is granted by matching an account's email against
/// `Subscription.comped`. A local account has no email by definition
/// (`isLocalOnly` is `email.isEmpty`), so for as long as the demo climber was
/// made with `Account.local` the comp could never fire, and the list sat there
/// looking like it worked.
@Suite("The demo climber")
struct DemoPremiumTests {
    /// The thing that was broken: an address to match on.
    @Test func theDemoAccountCarriesItsAddress() {
        let a = DemoAccount.account()
        #expect(a.email == "demo@trace.co")
        #expect(a.isLocalOnly == false, "no address means the comp cannot match")
        #expect(a.ownerKey == "demo@trace.co")
    }

    /// And the comp fires on it.
    @Test func theDemoAccountIsComped() {
        #expect(Subscription.isComped(DemoAccount.account().email))
    }

    /// Typing it where the name goes starts that climber, forgiving the case
    /// and whitespace that iOS autocapitalization produces.
    @Test func typingTheAddressStartsTheDemoClimber() {
        #expect(DemoAccount.named("demo@trace.co"))
        #expect(DemoAccount.named("  Demo@Trace.co  "))
        #expect(!DemoAccount.named("demo"))
        #expect(!DemoAccount.named("Katie"))
        #expect(!DemoAccount.named(""))
    }

    /// An ordinary name is still an ordinary local account, with no address
    /// and no comp. If this fails, everybody is on the demo climber's plan.
    @Test func anOrdinaryNameIsNotComped() {
        let a = Account.local(name: "Katie")
        #expect(a.isLocalOnly)
        #expect(a.ownerKey == nil)
        #expect(!Subscription.isComped(a.email))
    }

    /// Both doors reach one climber: the Debug pair on the sign-in screen and
    /// the address typed on the local start screen.
    @Test func bothWaysInAgree() {
        #expect(DemoAccount.matches(email: DemoAccount.email, password: DemoAccount.password))
        #expect(DemoAccount.named(DemoAccount.email))
    }

    /// Nothing is comped by accident. The list is two addresses and both are
    /// meant to be there.
    @Test func onlyTheIntendedAddressesAreComped() {
        #expect(Subscription.comped.count == 2)
        #expect(Subscription.comped.contains("demo@trace.co"))
        #expect(!Subscription.isComped(""))
        #expect(!Subscription.isComped(nil))
    }
}
