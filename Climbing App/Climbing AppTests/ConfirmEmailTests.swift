import Testing
import Foundation
@testable import ClimbingApp

/// Confirming the address with a code before the account works.
@Suite("Email confirmation")
struct ConfirmEmailTests {

    @Test func aCodeIsSixDigits() {
        #expect(AuthClient.validateCode("123456"))
        #expect(!AuthClient.validateCode("12345"))
        #expect(!AuthClient.validateCode("1234567"))
        #expect(!AuthClient.validateCode(""))
        #expect(!AuthClient.validateCode("12 34 56"))
        #expect(!AuthClient.validateCode("abcdef"))
        #expect(!AuthClient.validateCode("12345a"))
    }

    /// Supabase says several different things when a code is wrong or stale,
    /// and all of them have to read as one message to the climber rather than
    /// as "that email and password do not match", which is about the password
    /// and would send them to the wrong screen.
    @Test func aStaleCodeReadsAsAStaleCode() {
        func mapped(_ status: Int, _ message: String) -> AuthClient.AuthError {
            AuthClient.mapError(status: status, data: Data(#"{"msg":"\#(message)"}"#.utf8))
        }
        #expect(mapped(401, "Token has expired or is invalid") == .wrongCode)
        #expect(mapped(403, "Invalid token") == .wrongCode)
        #expect(mapped(403, "Otp has expired") == .wrongCode)
        #expect(mapped(400, "Invalid login credentials") == .wrongCredentials)
    }

    /// The message names the address, because the climber has to go and look
    /// in it, and it says code rather than link because that is what arrives.
    @Test func theMessageSaysWhereToLook() {
        let message = AuthClient.AuthError.needsConfirmation("katie@example.com").errorDescription
        #expect(message == "Enter the code sent to katie@example.com.")
    }
}
