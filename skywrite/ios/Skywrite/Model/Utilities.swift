import CryptoKit
import Foundation
import Security

enum InviteLink {
  static let scheme = "skywrite"

  /// skywrite://join/K7Q2MX
  static func url(for code: String) -> URL {
    URL(string: "\(scheme)://join/\(code)")!
  }

  /// Accepts skywrite://join/K7Q2MX and https://<any-host>/j/K7Q2MX
  static func code(from url: URL) -> String? {
    let parts = url.pathComponents.filter { $0 != "/" }
    let candidate: String?
    if url.scheme == scheme, url.host == "join" {
      candidate = parts.first
    } else if parts.count >= 2, parts[parts.count - 2] == "j" {
      candidate = parts.last
    } else {
      candidate = nil
    }
    guard let raw = candidate else { return nil }
    let code = normalize(raw)
    return code.count == 6 ? code : nil
  }

  /// "k7q-2mx" -> "K7Q2MX"
  static func normalize(_ raw: String) -> String {
    raw.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
  }
}

enum PhoneNumber {
  /// Minimal E.164 normalisation. Bare 10-digit numbers are assumed US/Canada (+1).
  /// Swap for libphonenumber before supporting other regions.
  static func e164(_ raw: String) -> String? {
    let hasPlus = raw.trimmingCharacters(in: .whitespaces).hasPrefix("+")
    let digits = raw.filter(\.isNumber)
    if hasPlus { return (8...15).contains(digits.count) ? "+" + digits : nil }
    if digits.count == 10 { return "+1" + digits }
    if digits.count == 11, digits.hasPrefix("1") { return "+" + digits }
    return nil
  }
}

enum Crypto {
  static func sha256Hex(_ s: String) -> String {
    SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
  }

  /// Random nonce for Sign in with Apple; Apple receives its SHA-256, Supabase the raw value.
  static func randomNonce(length: Int = 32) -> String {
    let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
    var bytes = [UInt8](repeating: 0, count: length)
    let status = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
    precondition(status == errSecSuccess, "Unable to generate nonce")
    return String(bytes.map { charset[Int($0) % charset.count] })
  }
}

extension Error {
  /// Turns Postgres error codes raised by our RPCs into readable text.
  var userMessage: String {
    let text = String(describing: self)
    if text.contains("invalid_invite_code") { return "That invite code doesn't match a group." }
    if text.contains("rate_limited") { return "You're posting a lot. Try again in a bit." }
    if text.contains("not_group_owner") { return "Only the group owner can do that." }
    if text.contains("row-level security") { return "You're not a member of that group." }
    return localizedDescription
  }
}
