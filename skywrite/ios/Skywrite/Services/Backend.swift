import Foundation
import Supabase

enum AppConfig {
  private static func value(_ key: String) -> String {
    guard let v = Bundle.main.object(forInfoDictionaryKey: key) as? String, !v.isEmpty,
      !v.hasPrefix("your-")
    else {
      fatalError("Missing \(key). Copy ios/Config/Config.example.xcconfig to Config.xcconfig.")
    }
    return v
  }
  /// "http" for the local dev stack on your Mac, "https" for hosted Supabase.
  static var supabaseURL: URL {
    let scheme = (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_SCHEME") as? String) ?? ""
    return URL(string: "\(scheme.isEmpty ? "https" : scheme)://\(value("SUPABASE_HOST"))")!
  }
  static var supabaseAnonKey: String { value("SUPABASE_ANON_KEY") }
  /// Optional so the rest of the app works before the Google Cloud key is set up.
  static var arcoreAPIKey: String? {
    guard let v = Bundle.main.object(forInfoDictionaryKey: "ARCORE_API_KEY") as? String,
      !v.isEmpty, !v.hasPrefix("your-")
    else { return nil }
    return v
  }
}

let supabase = SupabaseClient(supabaseURL: AppConfig.supabaseURL, supabaseKey: AppConfig.supabaseAnonKey)
