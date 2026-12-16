import Foundation

/// Values from Info.plist (filled from Config/Secrets.xcconfig) and launch arguments.
struct AppConfig {
    let appGroup: String?
    let supabaseURL: URL?
    let supabaseAnonKey: String?
    let inviteHost: String?
    let isUITesting: Bool
    let resetState: Bool

    static let current: AppConfig = {
        let info = Bundle.main.infoDictionary ?? [:]
        func value(_ k: String) -> String? {
            guard let s = info[k] as? String, !s.isEmpty, !s.contains("$(") else { return nil }
            return s
        }
        let args = ProcessInfo.processInfo.arguments
        let url = value("BodhSupabaseURL").flatMap(URL.init(string:)).flatMap { $0.host == nil ? nil : $0 }
        return AppConfig(appGroup: value("BodhAppGroup"), supabaseURL: url,
                         supabaseAnonKey: value("BodhSupabaseAnonKey"), inviteHost: value("BodhInviteHost"),
                         isUITesting: args.contains("-UITestMode"), resetState: args.contains("-ResetState"))
    }()

    var isBackendConfigured: Bool { supabaseURL != nil && supabaseAnonKey != nil }
}
