import AuthenticationServices
import Foundation
import Supabase

@MainActor
final class SessionStore: ObservableObject {
  enum State: Equatable {
    case loading
    case signedOut
    case signedIn(UUID)
  }

  @Published private(set) var state: State = .loading
  @Published var errorMessage: String?
  private var currentNonce: String?

  var userId: UUID? {
    if case .signedIn(let id) = state { return id }
    return nil
  }

  /// Long-running: mirrors Supabase auth state into `state`.
  func observeAuth() async {
    // An expired stored session is still reported here; the client refreshes it and emits
    // `signedOut` if that fails, so treating any session as signed in avoids a sign-in flash.
    for await (_, session) in supabase.auth.authStateChanges {
      state = session.map { .signedIn($0.user.id) } ?? .signedOut
    }
  }

  // MARK: Sign in with Apple

  func prepare(_ request: ASAuthorizationAppleIDRequest) {
    let nonce = Crypto.randomNonce()
    currentNonce = nonce
    request.requestedScopes = []  // We don't need name or email.
    request.nonce = Crypto.sha256Hex(nonce)
  }

  func complete(_ result: Result<ASAuthorization, Error>, phone: String) async {
    errorMessage = nil
    do {
      let auth = try result.get()
      guard let credential = auth.credential as? ASAuthorizationAppleIDCredential,
        let tokenData = credential.identityToken,
        let idToken = String(data: tokenData, encoding: .utf8),
        let nonce = currentNonce
      else { throw SignInError.missingToken }

      _ = try await supabase.auth.signInWithIdToken(
        credentials: OpenIDConnectCredentials(provider: .apple, idToken: idToken, nonce: nonce))

      if !phone.trimmingCharacters(in: .whitespaces).isEmpty {
        try await savePhone(phone)
      }
    } catch let error as ASAuthorizationError where error.code == .canceled {
      // User backed out; nothing to show.
    } catch {
      errorMessage = error.userMessage
    }
  }

  /// Stores only a SHA-256 of the E.164 number, used for contact matching.
  func savePhone(_ raw: String) async throws {
    guard let e164 = PhoneNumber.e164(raw) else { throw SignInError.badPhone }
    let user = try await supabase.auth.session.user
    struct Row: Encodable {
      let id: UUID
      let phone_sha256: String
    }
    try await supabase.from("profile_private")
      .upsert(Row(id: user.id, phone_sha256: Crypto.sha256Hex(e164)))
      .execute()
  }

  #if DEBUG
    /// Local development without a paid Apple developer account: an anonymous Supabase user.
    func devSignIn() async {
      errorMessage = nil
      do {
        _ = try await supabase.auth.signInAnonymously()
      } catch {
        errorMessage = "Dev sign-in failed. Is the backend on your Mac running? \(error.localizedDescription)"
      }
    }
  #endif

  func signOut() async {
    try? await supabase.auth.signOut()
  }

  enum SignInError: LocalizedError {
    case missingToken, badPhone
    var errorDescription: String? {
      switch self {
      case .missingToken: return "Apple didn't return a sign-in token. Try again."
      case .badPhone: return "That phone number doesn't look right. Include the country code."
      }
    }
  }
}
