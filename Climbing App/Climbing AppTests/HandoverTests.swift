import Testing
import Foundation
@testable import ClimbingApp

/// Whose climbs are on this phone.
///
/// Everything Trace records stays on the device, which is the point of it,
/// but it belongs to a person rather than to a device. Signing into your own
/// account on a friend's phone, or on one handed round a gym, must not open
/// on somebody else's climbs, their walls and their training history.
@Suite("Handing the phone over")
struct HandoverTests {

    @Test func aDifferentPersonStartsEmpty() {
        #expect(Store.handsOver(from: "katie@example.com", to: "sam@example.com"))
    }

    @Test func theSamePersonKeepsEverything() {
        #expect(!Store.handsOver(from: "katie@example.com", to: "katie@example.com"))
    }

    /// A phone that has climbs on it and nobody named as their owner: the
    /// climber who recorded them, before they ever signed in or before the
    /// app knew to ask. Taking those away would be the worse mistake.
    @Test func anUnclaimedPhoneKeepsWhatIsOnIt() {
        #expect(!Store.handsOver(from: nil, to: "katie@example.com"))
    }

    /// The same address typed differently is the same person.
    @Test func theKeyIsTheEmailPlainlyWritten() {
        let session = Session(accessToken: "a", refreshToken: "r",
                              expiresAt: Date().addingTimeInterval(3600),
                              userID: "u1", email: "  Katie@Example.COM ")
        #expect(Account.signedIn(session: session).ownerKey == "katie@example.com")
    }

    /// A name typed on this phone has no key: a local account is issued a new
    /// id every time it is made, so one cannot be told from another, and a
    /// guess would delete somebody's climbs on the strength of it.
    @Test func aLocalNameClaimsNothing() {
        #expect(Account.local(name: "Katie").ownerKey == nil)
    }
}
