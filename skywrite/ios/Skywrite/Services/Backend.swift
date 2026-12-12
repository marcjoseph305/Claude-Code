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
  static var supabaseURL: URL { URL(string: "https://\(value("SUPABASE_HOST"))")! }
  static var supabaseAnonKey: String { value("SUPABASE_ANON_KEY") }
  static var arcoreAPIKey: String { value("ARCORE_API_KEY") }
}

let supabase = SupabaseClient(supabaseURL: AppConfig.supabaseURL, supabaseKey: AppConfig.supabaseAnonKey)
