import Foundation

public struct DayKey: RawRepresentable, Hashable, Comparable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct Schedule: Equatable, Sendable {
    public var wakeMinutes: Int
    public var sleepMinutes: Int
    public var cutoffBufferMinutes: Int

    public init(wakeMinutes: Int, sleepMinutes: Int, cutoffBufferMinutes: Int) {
        self.wakeMinutes = wakeMinutes
        self.sleepMinutes = sleepMinutes
        self.cutoffBufferMinutes = cutoffBufferMinutes
    }
}

public struct Profile: Equatable, Sendable {
    public var weightLbs: Double
    public var bottleOz: Double
    public var age: Int
    public var manualTargetOverrideOz: Double?
    public var schedule: Schedule
    public var isOnCreatine: Bool
    /// The 7 inclusive day keys of creatine loading; nil when off.
    public var creatineLoadingDays: ClosedRange<DayKey>?
    public var isHighProtein: Bool

    public init(
        weightLbs: Double,
        bottleOz: Double,
        age: Int,
        manualTargetOverrideOz: Double?,
        schedule: Schedule,
        isOnCreatine: Bool,
        creatineLoadingDays: ClosedRange<DayKey>?,
        isHighProtein: Bool
    ) {
        self.weightLbs = weightLbs
        self.bottleOz = bottleOz
        self.age = age
        self.manualTargetOverrideOz = manualTargetOverrideOz
        self.schedule = schedule
        self.isOnCreatine = isOnCreatine
        self.creatineLoadingDays = creatineLoadingDays
        self.isHighProtein = isHighProtein
    }
}

public struct DayModifiers: Equatable, Sendable {
    public var workout: Bool
    public var heat: Bool
    public var alcoholLastNight: Bool
    public var drinkingToday: Bool
    public var electrolytes: Bool

    public init(
        workout: Bool = false,
        heat: Bool = false,
        alcoholLastNight: Bool = false,
        drinkingToday: Bool = false,
        electrolytes: Bool = false
    ) {
        self.workout = workout
        self.heat = heat
        self.alcoholLastNight = alcoholLastNight
        self.drinkingToday = drinkingToday
        self.electrolytes = electrolytes
    }
}

public struct Target: Equatable, Sendable {
    public var rawOz: Double
    public var bottles: Double
    public var bottleOz: Double
    public var oz: Double { bottles * bottleOz }

    public init(rawOz: Double, bottles: Double, bottleOz: Double) {
        self.rawOz = rawOz
        self.bottles = bottles
        self.bottleOz = bottleOz
    }
}

public struct LogEntry: Equatable, Sendable {
    public var id: UUID
    public var timestamp: Date
    public var ounces: Double
    public var bottles: Double

    public init(id: UUID, timestamp: Date, ounces: Double, bottles: Double) {
        self.id = id
        self.timestamp = timestamp
        self.ounces = ounces
        self.bottles = bottles
    }
}

public struct DayWindow: Equatable, Sendable {
    public var dayKey: DayKey
    /// Rollover boundary that opens the day.
    public var start: Date
    public var wake: Date
    public var cutoffStart: Date
    public var sleep: Date
    /// Rollover boundary that closes the day.
    public var end: Date

    public init(dayKey: DayKey, start: Date, wake: Date, cutoffStart: Date, sleep: Date, end: Date) {
        self.dayKey = dayKey
        self.start = start
        self.wake = wake
        self.cutoffStart = cutoffStart
        self.sleep = sleep
        self.end = end
    }
}

public enum PaceStatus: String, Codable, Equatable, Sendable {
    case goalMet
    case quietWindow
    case muted
    case behindPace
    case ahead
    case onPace
}

public struct Pace: Equatable, Sendable {
    public var status: PaceStatus
    public var loggedOz: Double
    public var loggedBottles: Double
    public var expectedBottles: Double
    public var deltaBottles: Double
    public var remainingBottles: Double
    public var remainingMinutes: Double

    public init(
        status: PaceStatus,
        loggedOz: Double,
        loggedBottles: Double,
        expectedBottles: Double,
        deltaBottles: Double,
        remainingBottles: Double,
        remainingMinutes: Double
    ) {
        self.status = status
        self.loggedOz = loggedOz
        self.loggedBottles = loggedBottles
        self.expectedBottles = expectedBottles
        self.deltaBottles = deltaBottles
        self.remainingBottles = remainingBottles
        self.remainingMinutes = remainingMinutes
    }
}

public enum LogEdit: Equatable, Sendable {
    case add(bottles: Double, ounces: Double)
    case resize(id: UUID, bottles: Double, ounces: Double)
    case delete(id: UUID)
}

public struct PlannedNudge: Equatable, Codable, Sendable {
    public enum Ordinal: Int, Codable, Sendable {
        case first = 1
        case followUp = 2
    }

    public var fireDate: Date
    public var ordinal: Ordinal
    public var isAnchor: Bool

    public init(fireDate: Date, ordinal: Ordinal, isAnchor: Bool) {
        self.fireDate = fireDate
        self.ordinal = ordinal
        self.isAnchor = isAnchor
    }
}

public struct PlanInput: Equatable, Sendable {
    public var now: Date
    public var window: DayWindow
    public var tomorrowWindow: DayWindow
    public var logs: [LogEntry]
    public var target: Target
    public var tomorrowTarget: Target
    public var mutedUntil: Date?
    /// Nudges planned earlier in the current dry spell.
    public var history: [PlannedNudge]

    public init(
        now: Date,
        window: DayWindow,
        tomorrowWindow: DayWindow,
        logs: [LogEntry],
        target: Target,
        tomorrowTarget: Target,
        mutedUntil: Date?,
        history: [PlannedNudge]
    ) {
        self.now = now
        self.window = window
        self.tomorrowWindow = tomorrowWindow
        self.logs = logs
        self.target = target
        self.tomorrowTarget = tomorrowTarget
        self.mutedUntil = mutedUntil
        self.history = history
    }
}
