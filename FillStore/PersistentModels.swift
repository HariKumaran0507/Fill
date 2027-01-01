import FillCore
import Foundation
import SwiftData

enum FillSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [UserProfile.self, DayContext.self, DrinkLog.self] }

    @Model
    final class UserProfile {
        var weightLbs: Double = 180
        var useMetric: Bool = false
        var age: Int = 23
        var bottleSizeOz: Double = 24
        var manualTargetOverrideOz: Double?
        var wakeMinutesFromMidnight: Int = 450
        var sleepMinutesFromMidnight: Int = 1410
        var cutoffBufferMinutes: Int = 90
        var isOnCreatine: Bool = true
        var isCreatineLoading: Bool = false
        /// First and last of the 7 loading day keys.
        var creatineLoadingStartDayKey: String?
        var creatineLoadingEndDayKey: String?
        var isHighProtein: Bool = false
        var hapticStyleRaw: String = "standard"
        var allowTimeSensitiveFocusBreakthrough: Bool = false
        var healthKitSyncEnabled: Bool = false
        var hasCompletedOnboarding: Bool = false

        init() {}
    }

    @Model
    final class DayContext {
        @Attribute(.unique) var dayKey: String = ""
        var morningCheckInDismissed: Bool = false
        var workoutToday: Bool = false
        var heatToday: Bool = false
        var alcoholLastNight: Bool = false
        var drinkingToday: Bool = false
        var tookElectrolytes: Bool = false
        var mutedUntil: Date?
        var targetOzSnapshot: Double = 0
        var bottleOzSnapshot: Double = 24
        /// JSON-encoded `[PlannedNudge]`.
        var plannedNudges: Data = Data()

        init(dayKey: String) {
            self.dayKey = dayKey
        }
    }

    @Model
    final class DrinkLog {
        var id: UUID = UUID()
        var timestamp: Date = Date.distantPast
        var dayKey: String = ""
        var bottles: Double = 0
        var ouncesSnapshot: Double = 0
        var sourceRaw: String = "app"

        init(timestamp: Date, dayKey: String, bottles: Double, ouncesSnapshot: Double, sourceRaw: String) {
            self.timestamp = timestamp
            self.dayKey = dayKey
            self.bottles = bottles
            self.ouncesSnapshot = ouncesSnapshot
            self.sourceRaw = sourceRaw
        }
    }
}

enum FillMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [FillSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

typealias UserProfile = FillSchemaV1.UserProfile
typealias DayContext = FillSchemaV1.DayContext
typealias DrinkLog = FillSchemaV1.DrinkLog

extension FillSchemaV1.UserProfile {
    var schedule: Schedule {
        Schedule(
            wakeMinutes: wakeMinutesFromMidnight,
            sleepMinutes: sleepMinutesFromMidnight,
            cutoffBufferMinutes: cutoffBufferMinutes
        )
    }

    var intensity: NudgeIntensity { NudgeIntensity(rawValue: hapticStyleRaw) ?? .standard }

    var coreProfile: Profile {
        var loadingDays: ClosedRange<DayKey>?
        if isCreatineLoading, let start = creatineLoadingStartDayKey, let end = creatineLoadingEndDayKey,
           start <= end {
            loadingDays = DayKey(rawValue: start)...DayKey(rawValue: end)
        }
        return Profile(
            weightLbs: weightLbs,
            bottleOz: bottleSizeOz,
            age: age,
            manualTargetOverrideOz: manualTargetOverrideOz,
            schedule: schedule,
            isOnCreatine: isOnCreatine,
            creatineLoadingDays: loadingDays,
            isHighProtein: isHighProtein
        )
    }

    func isLoading(on dayKey: DayKey) -> Bool {
        guard isCreatineLoading, let end = creatineLoadingEndDayKey else { return false }
        return dayKey.rawValue <= end
    }

    func draft(on dayKey: DayKey) -> ProfileDraft {
        ProfileDraft(
            weightLbs: weightLbs,
            age: age,
            bottleOz: bottleSizeOz,
            wakeMinutes: wakeMinutesFromMidnight,
            sleepMinutes: sleepMinutesFromMidnight,
            cutoffBufferMinutes: cutoffBufferMinutes,
            isOnCreatine: isOnCreatine,
            isCreatineLoading: isLoading(on: dayKey),
            isHighProtein: isHighProtein,
            manualTargetOverrideOz: manualTargetOverrideOz,
            intensity: intensity,
            allowsTimeSensitive: allowTimeSensitiveFocusBreakthrough,
            usesMetric: useMetric
        )
    }

    /// Copies everything except creatine loading, which needs the calendar.
    func apply(_ draft: ProfileDraft) {
        weightLbs = draft.weightLbs
        age = draft.age
        bottleSizeOz = draft.bottleOz
        wakeMinutesFromMidnight = draft.wakeMinutes
        sleepMinutesFromMidnight = draft.sleepMinutes
        cutoffBufferMinutes = draft.cutoffBufferMinutes
        isOnCreatine = draft.isOnCreatine
        isHighProtein = draft.isHighProtein
        manualTargetOverrideOz = draft.manualTargetOverrideOz
        hapticStyleRaw = draft.intensity.rawValue
        allowTimeSensitiveFocusBreakthrough = draft.allowsTimeSensitive
        useMetric = draft.usesMetric
    }
}

extension FillSchemaV1.DayContext {
    var modifiers: DayModifiers {
        DayModifiers(
            workout: workoutToday,
            heat: heatToday,
            alcoholLastNight: alcoholLastNight,
            drinkingToday: drinkingToday,
            electrolytes: tookElectrolytes
        )
    }

    var history: [PlannedNudge] {
        get { (try? JSONDecoder().decode([PlannedNudge].self, from: plannedNudges)) ?? [] }
        set { plannedNudges = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    func set(_ modifier: Modifier, to isOn: Bool) {
        switch modifier {
        case .workout: workoutToday = isOn
        case .heat: heatToday = isOn
        case .alcoholLastNight: alcoholLastNight = isOn
        case .drinkingToday: drinkingToday = isOn
        case .electrolytes: tookElectrolytes = isOn
        }
    }
}

extension FillSchemaV1.DrinkLog {
    var entry: LogEntry {
        LogEntry(id: id, timestamp: timestamp, ounces: ouncesSnapshot, bottles: bottles)
    }

    var drink: LoggedDrink {
        LoggedDrink(
            id: id,
            timestamp: timestamp,
            bottles: bottles,
            ounces: ouncesSnapshot,
            source: LogSource(rawValue: sourceRaw) ?? .app
        )
    }
}

/// The records one `HydrationStore` operation works on.
@MainActor
struct DayState {
    let now: Date
    let calendar: Calendar
    let profile: UserProfile
    let window: DayWindow
    let day: DayContext
    let isNew: Bool
    let drankYesterday: Bool
    /// Newest first, as loaded.
    let logs: [DrinkLog]

    var target: Target {
        HydrationEngine.target(profile: profile.coreProfile, modifiers: day.modifiers, dayKey: window.dayKey)
    }

    /// Delivered nudges stay: they still count toward their dry spell if this change is undone.
    func dropPendingNudges() {
        day.history = day.history.filter { $0.fireDate <= now }
    }
}
