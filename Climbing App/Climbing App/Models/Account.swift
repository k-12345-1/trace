import Foundation

/// Who is using this phone.
///
/// An account is identity, not storage. Signing in proves who you are; it does
/// not move anything off the device. Climbs, clips and wall photos stay local
/// whether you have an account or not, which is what makes filming in a gym full
/// of other people unproblematic.
struct Account: Codable, Equatable {
    /// The Supabase user id, or a locally generated one for an account that
    /// never touched a server.
    var id: String
    var email: String
    var name: String
    var createdAt: Date = Date()
    /// Where you climb, as a city and state. Typed, or filled in once from the
    /// phone's location and then left alone: it is a label, not a live position,
    /// and nothing tracks it. Empty for everyone who has not set it, including
    /// every account saved before the field existed, which decodes cleanly
    /// because the default is here.
    var place: String = ""

    /// True for a name typed on this phone with no server behind it.
    var isLocalOnly: Bool { email.isEmpty }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        // Fall back to the part of the email before the @, which is usually a name.
        if let at = email.firstIndex(of: "@") { return String(email[..<at]) }
        return "Climber"
    }

    /// Who the climbs on this phone belong to, for an account that has one.
    ///
    /// The email, because that is what "a different person" means here and it
    /// is the same string every time they sign in, on this phone or any other.
    /// Nil for a name typed on this phone with no server behind it: a local
    /// account is issued a fresh id every time it is made, so it cannot be
    /// told from another one, and taking a guess would delete somebody's
    /// climbs on the strength of it.
    var ownerKey: String? {
        let key = email.trimmingCharacters(in: .whitespaces).lowercased()
        return key.isEmpty ? nil : key
    }

    static func local(name: String) -> Account {
        Account(id: UUID().uuidString, email: "", name: name)
    }

    static func signedIn(session: Session, name: String = "") -> Account {
        Account(id: session.userID, email: session.email, name: name)
    }
}
