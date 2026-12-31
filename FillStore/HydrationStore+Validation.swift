import Foundation

extension HydrationStore {
    /// Limits are in pounds and ounces; messages name them in the draft's units.
    static func validate(_ draft: ProfileDraft) -> [StoreError] {
        let minutes = 0..<1440
        let awake = (draft.sleepMinutes - draft.wakeMinutes + 1440) % 1440
        let cutoff = draft.cutoffBufferMinutes
        let isTargetValid = draft.manualTargetOverrideOz.map { $0 >= 2 * draft.bottleOz && $0 <= 200 } ?? true
        let metric = draft.usesMetric
        let weight = "\(Format.weightLimits(80...400, metric: metric)) \(metric ? "kg" : "lb")"
        let bottle = "\(Format.volumeLimits(8...128, metric: metric)) \(Format.unit(metric: metric))"
        let target = "\(Format.volumeCeiling(200, metric: metric)) \(Format.unit(metric: metric))"
        let checks: [(isValid: Bool, error: StoreError)] = [
            ((80...400).contains(draft.weightLbs),
             .invalid(field: "weight", reason: "Enter a weight from \(weight).")),
            ((14...100).contains(draft.age),
             .invalid(field: "age", reason: "Enter an age from 14 to 100.")),
            ((8...128).contains(draft.bottleOz),
             .invalid(field: "bottle", reason: "Choose a bottle from \(bottle).")),
            (minutes.contains(draft.wakeMinutes) && minutes.contains(draft.sleepMinutes) && awake >= 120,
             .invalid(field: "sleep", reason: "Wake and sleep must be at least 2 hours apart.")),
            ((30...180).contains(cutoff) && cutoff.isMultiple(of: 15),
             .invalid(field: "cutoff", reason: "Choose 30 to 180 minutes, in steps of 15.")),
            (isTargetValid,
             .invalid(field: "target", reason: "The target must be from 2 bottles up to \(target)."))
        ]
        return checks.filter { !$0.isValid }.map(\.error)
    }
}
