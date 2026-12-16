import Foundation

public enum WidgetSpoilerMode: String, Codable, CaseIterable, Sendable {
    case showQuote, hideUntilRevealed
    public var label: String { self == .showQuote ? "Show today's quote" : "Hide until I reveal it" }
}

public enum NotificationContentMode: String, Codable, CaseIterable, Sendable {
    case reminderOnly, showQuote
    public var label: String { self == .reminderOnly ? "Reminder only (no spoilers)" : "Show the quote" }
}

/// Preferences shared by app and widget through the App Group's UserDefaults suite.
public final class SharedSettings: @unchecked Sendable {
    public let defaults: UserDefaults
    public init(defaults: UserDefaults) { self.defaults = defaults }
    public convenience init(appGroup: String?) {
        self.init(defaults: appGroup.flatMap(UserDefaults.init(suiteName:)) ?? .standard)
    }

    private func get<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
        defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
    }
    private func bool(_ key: String, _ fallback: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }

    public var scripturePreference: ScripturePreference {
        get { get("scripturePreference", .both) } set { defaults.set(newValue.rawValue, forKey: "scripturePreference") }
    }
    public var widgetSpoilerMode: WidgetSpoilerMode {
        get { get("widgetSpoilerMode", .showQuote) } set { defaults.set(newValue.rawValue, forKey: "widgetSpoilerMode") }
    }
    public var notificationContent: NotificationContentMode {
        get { get("notificationContent", .reminderOnly) } set { defaults.set(newValue.rawValue, forKey: "notificationContent") }
    }
    public var hapticsEnabled: Bool { get { bool("haptics", true) } set { defaults.set(newValue, forKey: "haptics") } }
    /// Sound is on unless turned off (owner's choice, 14 Dec 2026): the reveal clips play their
    /// own sound. It uses the ambient session, so the silent switch still mutes everything.
    public var soundEnabled: Bool { get { bool("sound", true) } set { defaults.set(newValue, forKey: "sound") } }
    /// Set when the person taps "Don't show again" on the silent-mode sound tip before a reveal.
    public var soundTipDismissed: Bool { get { bool("soundTipDismissed", false) } set { defaults.set(newValue, forKey: "soundTipDismissed") } }
    public var motionEnabled: Bool { get { bool("motion", true) } set { defaults.set(newValue, forKey: "motion") } }
    public var reducedIntensity: Bool { get { bool("reducedIntensity", false) } set { defaults.set(newValue, forKey: "reducedIntensity") } }
    public var onboardingComplete: Bool { get { bool("onboardingComplete", false) } set { defaults.set(newValue, forKey: "onboardingComplete") } }
    public var remindersEnabled: Bool { get { bool("remindersEnabled", false) } set { defaults.set(newValue, forKey: "remindersEnabled") } }
    /// Minutes after local midnight; default 8:00.
    public var reminderMinutes: Int {
        get { defaults.object(forKey: "reminderMinutes") as? Int ?? 8 * 60 } set { defaults.set(newValue, forKey: "reminderMinutes") }
    }
}
