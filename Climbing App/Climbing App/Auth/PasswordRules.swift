import Foundation

/// What a password has to have, and what a particular one is still missing.
///
/// Two of these together, because a rule the climber cannot see is a form
/// that refuses them without saying why. The screen shows what is left to do
/// while they type, so by the time the button is live they already know they
/// have met it.
///
/// Only new passwords are held to this. Somebody who made an account when the
/// rule was eight characters still signs in with the password they have:
/// moving the goalposts under an existing account locks a person out of their
/// own climbs, and nothing about an old password gets safer by refusing it at
/// the door.
enum PasswordRules {

    enum Rule: CaseIterable {
        case length, uppercase, lowercase, special

        /// How it reads in a list of what is still missing.
        var missing: String {
            switch self {
            case .length: return "\(PasswordRules.minimumLength) characters"
            case .uppercase: return "a capital letter"
            case .lowercase: return "a lowercase letter"
            case .special: return "a symbol"
            }
        }

        func met(by password: String) -> Bool {
            switch self {
            case .length: return password.count >= PasswordRules.minimumLength
            case .uppercase: return password.contains { $0.isUppercase }
            case .lowercase: return password.contains { $0.isLowercase }
            // Anything that is not a letter or a number: punctuation, a symbol,
            // or a space, all of which make a password harder to guess.
            case .special: return password.contains { !$0.isLetter && !$0.isNumber }
            }
        }
    }

    static let minimumLength = 8

    static func missing(from password: String) -> [Rule] {
        Rule.allCases.filter { !$0.met(by: password) }
    }

    static func meets(_ password: String) -> Bool { missing(from: password).isEmpty }

    /// What is left to do, as a sentence. Nil once there is nothing left.
    ///
    /// Written as a list rather than as the whole rule restated, so the line
    /// shortens as the climber types and they can see themselves getting
    /// there.
    static func advice(for password: String) -> String? {
        let left = missing(from: password).map(\.missing)
        guard !left.isEmpty else { return nil }
        switch left.count {
        case 1: return "Needs \(left[0])."
        case 2: return "Needs \(left[0]) and \(left[1])."
        default:
            return "Needs \(left.dropLast().joined(separator: ", ")) and \(left.last!)."
        }
    }
}
