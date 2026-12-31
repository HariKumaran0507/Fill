import ActivityKit
import Foundation

/// Shared by the app, which drives the Live Activity, and the widget extension, which draws it.
struct FillActivityAttributes: ActivityAttributes {
    struct LastLog: Codable, Hashable, Sendable {
        let id: String
        /// Such as "+1".
        let label: String
        let undoUntil: Date
    }

    struct ContentState: Codable, Hashable, Sendable {
        static let undoWindow: TimeInterval = 6

        var loggedBottles: Double
        var targetBottles: Double
        var bottleOz: Double
        var wake: Date
        var cutoff: Date
        var lastLog: LastLog?

        var isGoalMet: Bool { loggedBottles >= targetBottles - 0.01 }
    }

    /// ActivityKit does not say how old an activity is.
    let startedAt: Date
}
