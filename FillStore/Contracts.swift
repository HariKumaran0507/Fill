import FillCore
import Foundation

enum LogSource: String, CaseIterable, Sendable {
    case app, widget, liveActivity, nfc, notification, shortcut, alarm
}

enum LogAmount: Equatable, Sendable {
    case full
    case half
    case ounces(Double)
}

enum LogOutcome: Equatable, Sendable {
    case logged(UUID)
    case debounced(UUID)
}

enum Modifier: CaseIterable, Sendable {
    case workout, heat, alcoholLastNight, drinkingToday, electrolytes
}

enum NudgeIntensity: String, CaseIterable, Sendable {
    case gentle, standard
}

struct ProfileDraft: Equatable, Sendable {
    var weightLbs: Double = 180
    var age: Int = 23
    var bottleOz: Double = 24
    var wakeMinutes: Int = 450
    var sleepMinutes: Int = 1410
    var cutoffBufferMinutes: Int = 90
    var isOnCreatine = true
    var isCreatineLoading = false
    var isHighProtein = false
    var manualTargetOverrideOz: Double?
    var intensity: NudgeIntensity = .standard
    var allowsTimeSensitive = false
    var usesMetric = false
}

struct LoggedDrink: Identifiable, Equatable, Sendable {
    let id: UUID
    let timestamp: Date
    let bottles: Double
    let ounces: Double
    let source: LogSource
}

struct TodaySnapshot: Equatable, Sendable {
    let now: Date
    let window: DayWindow
    let target: Target
    let pace: Pace
    let modifiers: DayModifiers
    /// Newest first.
    let drinks: [LoggedDrink]
    let mutedUntil: Date?
    let nextNudge: Date?
    /// Today's nudges after the next one, before the cutoff.
    let laterNudges: [Date]
    let tomorrowWindow: DayWindow
    let tomorrowTarget: Target
    let isCheckInCollapsed: Bool
    /// Alcohol was carried over from yesterday; also hides the alcohol chip.
    let showsAlcoholCarryOver: Bool
    let showsElectrolyteTip: Bool
}

struct NudgeRequest: Equatable, Sendable {
    let nudge: PlannedNudge
    let title: String
    let body: String
}

struct NudgeSchedule: Equatable, Sendable {
    let requests: [NudgeRequest]
    let bottleOz: Double
    let intensity: NudgeIntensity
    let allowsTimeSensitive: Bool
    var usesMetric = false
}
