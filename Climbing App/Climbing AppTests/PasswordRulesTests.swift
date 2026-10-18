import Testing
import Foundation
@testable import ClimbingApp

/// What a new password has to have, and what the screen says is missing.
@Suite("Password rules")
struct PasswordRulesTests {

    @Test func aGoodPasswordPasses() {
        #expect(PasswordRules.meets("Crimpy!23"))
        #expect(PasswordRules.advice(for: "Crimpy!23") == nil)
    }

    @Test func eachRuleIsChecked() {
        #expect(!PasswordRules.meets("Short!1"))           // seven characters
        #expect(!PasswordRules.meets("climbon!"))          // no capital
        #expect(!PasswordRules.meets("CLIMBON!"))          // no lowercase
        #expect(!PasswordRules.meets("ClimbOn123"))        // no symbol
    }

    /// A space is a symbol: it is not a letter and not a number, and a
    /// passphrase should not be refused for being made of words.
    @Test func aSpaceCounts() {
        #expect(PasswordRules.meets("Two Crimps"))
    }

    /// The line says what is left rather than restating the whole rule, so it
    /// shortens as they type.
    @Test func theAdviceNamesWhatIsMissing() {
        #expect(PasswordRules.advice(for: "climbon") == "Needs 8 characters, a capital letter and a symbol.")
        #expect(PasswordRules.advice(for: "climbonnow") == "Needs a capital letter and a symbol.")
        #expect(PasswordRules.advice(for: "ClimbOnNow") == "Needs a symbol.")
    }

    /// Signing in is held to length alone. Someone who made an account when
    /// the rule was eight characters still gets into their own climbs.
    @Test func anOldPasswordStillSignsIn() {
        #expect(AuthClient.validatePassword("climbon1"))
        #expect(!PasswordRules.meets("climbon1"))
        #expect(!AuthClient.validatePassword("climb"))
    }
}
