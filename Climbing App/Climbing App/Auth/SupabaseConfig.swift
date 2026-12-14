import Foundation

/// Where Trace's accounts live.
///
/// Two values, in source, because both are meant to be public. The URL is a
/// hostname and the anon key is the publishable key: Supabase issues it to be
/// shipped inside client apps, it identifies the project rather than granting
/// anything, and every permission it carries is whatever row-level security
/// says an anonymous caller may do. On this project that is nothing, because
/// Trace stores no data on the server. The only thing the key can reach is
/// Auth, which is the point of it.
///
/// The key that must never be here is the service role key. It bypasses every
/// policy, anyone can pull it out of a shipped binary, and it is why deleting
/// an account goes through the security-definer function in `Supabase.sql`
/// rather than through Supabase's own admin endpoint.
///
/// Empty values mean accounts are switched off, and the app runs in local-only
/// mode: `LocalStartScreen` asks for a name and everything stays on the phone.
/// That is a supported state, not a broken one.
enum SupabaseConfig {
    /// The project's API URL, from Settings, Data API.
    ///
    /// Trace's own project, in Trace's own Supabase organization. It had been
    /// paused rather than deleted, which is a free-plan project's answer to a
    /// week with no traffic and is what App Review ran into: the app's own
    /// sign-in works, the server behind it is asleep. Resuming it brought the
    /// data back. It needs the Pro plan before the next submission, because
    /// nothing in the app can stop it pausing again.
    ///
    /// Email confirmation is off on it, so a sign-up returns a session there
    /// and then. ConfirmEmailScreen and AuthError.needsConfirmation are still
    /// the right path if it is ever turned back on.
    static let url = "https://uksqwnfmqytwftpttbdk.supabase.co"

    /// The anon, or publishable, key from the same page.
    ///
    /// The `sb_publishable_` form rather than the old JWT: same role, not a
    /// token, and it carries no claims to inspect. It is meant to be read out
    /// of the app, which is why it is here in the open rather than hidden
    /// somewhere that would only suggest it was a secret. The key that must
    /// never be here is the service role one, and it is not.
    static let anonKey = "sb_publishable_FYBUdavq73PfEobeGUp-Xw_8Ckk9aP7"
}
