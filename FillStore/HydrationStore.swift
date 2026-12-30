import FillCore
import Foundation
import SwiftData

/// The only writer. Every operation uses its own context, so a failed save leaves nothing behind.
@MainActor
final class HydrationStore {
    /// Called once after every successful write, except by `today()` and `replan()`.
    var afterChange: (() -> Void)?
    /// Replaced by tests to make a save fail.
    var persist: @MainActor (ModelContext) throws -> Void = { try $0.save() }

    private let container: ModelContainer
    private let calendar: () -> Calendar
    private let now: () -> Date

    init(
        container: ModelContainer,
        calendar: @escaping () -> Calendar = { .autoupdatingCurrent },
        now: @escaping () -> Date = { Date() }
    ) {
        self.container = container
        self.calendar = calendar
        self.now = now
    }
}

// MARK: - Profile

extension HydrationStore {
    var hasCompletedOnboarding: Bool {
        get throws {
            try read { try storedProfile($0)?.hasCompletedOnboarding ?? false }
        }
    }

    func profile() throws -> ProfileDraft {
        try read { context -> ProfileDraft in
            let stored = try storedProfile(context) ?? UserProfile()
            return stored.draft(on: window(at: now(), schedule: stored.schedule).dayKey)
        }
    }

    func save(_ draft: ProfileDraft) throws {
        if let error = Self.validate(draft).first { throw error }
        try read { context in
            let existing = try storedProfile(context)
            let stored = existing ?? UserProfile()
            if existing == nil { context.insert(stored) }
            stored.apply(draft)
            setLoading(draft.isCreatineLoading, on: stored)
            stored.hasCompletedOnboarding = true
            refreshSnapshots(try load(context))
            try commit(context)
        }
        afterChange?()
    }

    static func validate(_ draft: ProfileDraft) -> [StoreError] {
        let minutes = 0..<1440
        let awake = (draft.sleepMinutes - draft.wakeMinutes + 1440) % 1440
        let cutoff = draft.cutoffBufferMinutes
        let isTargetValid = draft.manualTargetOverrideOz.map { $0 >= 2 * draft.bottleOz && $0 <= 200 } ?? true
        let checks: [(isValid: Bool, error: StoreError)] = [
            ((80...400).contains(draft.weightLbs),
             .invalid(field: "weight", reason: "Enter a weight from 80 to 400 lb.")),
            ((14...100).contains(draft.age),
             .invalid(field: "age", reason: "Enter an age from 14 to 100.")),
            ((8...128).contains(draft.bottleOz),
             .invalid(field: "bottle", reason: "Choose a bottle from 8 to 128 oz.")),
            (minutes.contains(draft.wakeMinutes) && minutes.contains(draft.sleepMinutes) && awake >= 120,
             .invalid(field: "sleep", reason: "Wake and sleep must be at least 2 hours apart.")),
            ((30...180).contains(cutoff) && cutoff.isMultiple(of: 15),
             .invalid(field: "cutoff", reason: "Choose 30 to 180 minutes, in steps of 15.")),
            (isTargetValid,
             .invalid(field: "target", reason: "The target must be from 2 bottles up to 200 oz."))
        ]
        return checks.filter { !$0.isValid }.map(\.error)
    }

    /// Stamps the 7 loading days when loading is switched on; an active run keeps its days.
    private func setLoading(_ isOn: Bool, on stored: UserProfile) {
        var day = window(at: now(), schedule: stored.schedule)
        if isOn && stored.isLoading(on: day.dayKey) { return }
        stored.isCreatineLoading = isOn
        stored.creatineLoadingStartDayKey = isOn ? day.dayKey.rawValue : nil
        for _ in 1..<7 {
            day = window(at: day.end, schedule: stored.schedule)
        }
        stored.creatineLoadingEndDayKey = isOn ? day.dayKey.rawValue : nil
    }
}

// MARK: - Today

extension HydrationStore {
    func today() throws -> TodaySnapshot {
        try read { context -> TodaySnapshot in
            let state = try load(context)
            if state.isNew {
                refreshSnapshots(state)
                try commit(context)
            }
            return snapshot(state)
        }
    }

    @discardableResult
    func log(_ amount: LogAmount, source: LogSource) throws -> LogOutcome {
        if case .ounces(let value) = amount, !(1...128).contains(value) {
            throw StoreError.invalid(field: "ounces", reason: "Enter an amount from 1 to 128 oz.")
        }
        return try change { context, state -> (LogOutcome, Bool) in
            if source != .app, let newest = try newestLog(context),
               abs(state.now.timeIntervalSince(newest.timestamp)) < 1.5 {
                return (LogOutcome.debounced(newest.id), false)
            }
            let bottleOz = state.profile.bottleSizeOz
            let ounces: Double
            switch amount {
            case .full: ounces = bottleOz
            case .half: ounces = bottleOz / 2
            case .ounces(let value): ounces = value
            }
            let added = insertLog(ounces / bottleOz, ounces: ounces, source: source, state: state, in: context)
            state.day.history = []
            return (LogOutcome.logged(added), true)
        }
    }

    func undoLast() throws {
        try change { context, state -> (Void, Bool) in
            guard let newest = state.logs.first else { return ((), false) }
            context.delete(newest)
            state.day.history = []
            return ((), true)
        }
    }

    @discardableResult
    func undo(logID: UUID) throws -> Bool {
        try change { context, state -> (Bool, Bool) in
            let descriptor = FetchDescriptor<DrinkLog>(predicate: #Predicate { $0.id == logID })
            guard let found = try context.fetch(descriptor).first else { return (false, false) }
            context.delete(found)
            state.day.history = []
            return (true, true)
        }
    }

    func tapSlot(_ index: Int) throws {
        try change { context, state -> (Void, Bool) in
            let entries = state.logs.map(\.entry)
            let edits = HydrationEngine.edits(tappingSlot: index, logs: entries, target: state.target)
            for edit in edits {
                apply(edit, state: state, in: context)
            }
            if !edits.isEmpty { state.day.history = [] }
            return ((), !edits.isEmpty)
        }
    }

    @discardableResult
    func muteTwoHours() throws -> Date? {
        try change { _, state -> (Date?, Bool) in
            guard let end = HydrationEngine.muteEnd(now: state.now, window: state.window) else {
                return (nil, false)
            }
            state.day.mutedUntil = end
            state.day.history = []
            return (end, true)
        }
    }

    func setModifier(_ modifier: Modifier, on isOn: Bool) throws {
        try change { _, state -> (Void, Bool) in
            state.day.set(modifier, to: isOn)
            return ((), true)
        }
    }

    func dismissCheckIn() throws {
        try change { _, state -> (Void, Bool) in
            state.day.morningCheckInDismissed = true
            return ((), true)
        }
    }

    /// Plans the nudges and records today's. Does not call `afterChange`, which would replan again.
    func replan() throws -> NudgeSchedule {
        try read { context -> NudgeSchedule in
            let state = try load(context)
            let input = planInput(state)
            let plan = NotificationPlanner.plan(input)
            state.day.history = input.history + plan.filter { $0.fireDate < state.window.end }
            refreshSnapshots(state)
            try commit(context)
            return NudgeSchedule(
                requests: plan.map { NudgeCopy.request(for: $0, input: input, calendar: state.calendar) },
                bottleOz: state.profile.bottleSizeOz,
                intensity: state.profile.intensity,
                allowsTimeSensitive: state.profile.allowTimeSensitiveFocusBreakthrough
            )
        }
    }
}

// MARK: - Internals

extension HydrationStore {
    func read<Value>(_ body: (ModelContext) throws -> Value) throws -> Value {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        // Models do not keep their context alive.
        defer { withExtendedLifetime(context) {} }
        do {
            return try body(context)
        } catch let error as StoreError {
            throw error
        } catch {
            throw StoreError.unavailable
        }
    }

    private func commit(_ context: ModelContext) throws {
        do {
            try persist(context)
        } catch {
            context.rollback()
            throw StoreError.saveFailed
        }
    }

    /// Runs a write. The body returns its result and whether anything changed.
    @discardableResult
    private func change<Value>(_ body: (ModelContext, DayState) throws -> (Value, Bool)) throws -> Value {
        let (value, changed) = try read { context -> (Value, Bool) in
            let state = try load(context)
            let result = try body(context, state)
            if result.1 {
                refreshSnapshots(state)
                try commit(context)
            }
            return result
        }
        if changed { afterChange?() }
        return value
    }

    private func window(at date: Date, schedule: Schedule) -> DayWindow {
        HydrationEngine.window(for: date, schedule: schedule, calendar: calendar())
    }

    func storedProfile(_ context: ModelContext) throws -> UserProfile? {
        try context.fetch(FetchDescriptor<UserProfile>()).first
    }

    private func storedDay(_ key: DayKey, in context: ModelContext) throws -> DayContext? {
        let text = key.rawValue
        return try context.fetch(FetchDescriptor<DayContext>(predicate: #Predicate { $0.dayKey == text })).first
    }

    private func newestLog(_ context: ModelContext) throws -> DrinkLog? {
        var descriptor = FetchDescriptor<DrinkLog>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Today's records. A missing day is inserted but not saved; readers pass `inserting: false`.
    func load(_ context: ModelContext, inserting: Bool = true) throws -> DayState {
        let stored = try storedProfile(context) ?? UserProfile()
        let moment = now()
        let current = window(at: moment, schedule: stored.schedule)
        let previous = window(at: current.start.addingTimeInterval(-1), schedule: stored.schedule)
        let drankYesterday = try storedDay(previous.dayKey, in: context)?.drinkingToday ?? false
        let existing = try storedDay(current.dayKey, in: context)
        let day = existing ?? DayContext(dayKey: current.dayKey.rawValue)
        if existing == nil {
            day.alcoholLastNight = drankYesterday
            if inserting { context.insert(day) }
        }
        let text = current.dayKey.rawValue
        let logs = FetchDescriptor<DrinkLog>(
            predicate: #Predicate { $0.dayKey == text },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        return DayState(
            now: moment,
            calendar: calendar(),
            profile: stored,
            window: current,
            day: day,
            isNew: existing == nil,
            drankYesterday: drankYesterday,
            logs: try context.fetch(logs)
        )
    }

    private func refreshSnapshots(_ state: DayState) {
        let target = state.target
        state.day.targetOzSnapshot = target.oz
        state.day.bottleOzSnapshot = target.bottleOz
    }

    private func insertLog(
        _ bottles: Double,
        ounces: Double,
        source: LogSource,
        state: DayState,
        in context: ModelContext
    ) -> UUID {
        let added = DrinkLog(
            timestamp: state.now,
            dayKey: state.window.dayKey.rawValue,
            bottles: bottles,
            ouncesSnapshot: ounces,
            sourceRaw: source.rawValue
        )
        context.insert(added)
        return added.id
    }

    private func apply(_ edit: LogEdit, state: DayState, in context: ModelContext) {
        switch edit {
        case .add(let bottles, let ounces):
            _ = insertLog(bottles, ounces: ounces, source: .app, state: state, in: context)
        case .resize(let id, let bottles, let ounces):
            let found = state.logs.first { $0.id == id }
            found?.bottles = bottles
            found?.ouncesSnapshot = ounces
        case .delete(let id):
            if let found = state.logs.first(where: { $0.id == id }) {
                context.delete(found)
            }
        }
    }

    func planInput(_ state: DayState) -> PlanInput {
        let tomorrow = window(at: state.window.end, schedule: state.profile.schedule)
        let tomorrowTarget = HydrationEngine.target(
            profile: state.profile.coreProfile,
            modifiers: DayModifiers(alcoholLastNight: state.day.drinkingToday),
            dayKey: tomorrow.dayKey
        )
        return PlanInput(
            now: state.now,
            window: state.window,
            tomorrowWindow: tomorrow,
            logs: state.logs.map(\.entry),
            target: state.target,
            tomorrowTarget: tomorrowTarget,
            mutedUntil: state.day.mutedUntil,
            history: state.day.history.filter { $0.fireDate <= state.now }
        )
    }

    private func snapshot(_ state: DayState) -> TodaySnapshot {
        let modifiers = state.day.modifiers
        let target = state.target
        let pace = HydrationEngine.pace(
            logs: state.logs.map(\.entry),
            target: target,
            window: state.window,
            mutedUntil: state.day.mutedUntil,
            now: state.now
        )
        // A recorded plan is what iOS has pending; planning again would push the next nudge back.
        let recorded = state.day.history
        let next = (recorded.isEmpty ? NotificationPlanner.plan(planInput(state)) : recorded)
            .first { $0.fireDate > state.now && $0.fireDate < state.window.end }
        let noon = state.calendar.date(bySettingHour: 12, minute: 0, second: 0, of: state.window.wake)
        let collapseAt = max(noon ?? state.window.wake, state.window.wake.addingTimeInterval(4 * 3600))
        let isAlcoholDay = modifiers.alcoholLastNight || modifiers.drinkingToday
        let isHardDay = modifiers.workout && modifiers.heat
        return TodaySnapshot(
            now: state.now,
            window: state.window,
            target: target,
            pace: pace,
            modifiers: modifiers,
            drinks: state.logs.map(\.drink),
            mutedUntil: state.day.mutedUntil.flatMap { $0 > state.now ? $0 : nil },
            nextNudge: next?.fireDate,
            isCheckInCollapsed: state.day.morningCheckInDismissed || !state.logs.isEmpty || state.now >= collapseAt,
            showsAlcoholCarryOver: state.drankYesterday && modifiers.alcoholLastNight,
            showsElectrolyteTip: (isAlcoholDay || isHardDay) && !modifiers.electrolytes
        )
    }
}
