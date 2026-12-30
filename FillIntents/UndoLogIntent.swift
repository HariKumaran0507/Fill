import AppIntents
import Foundation

struct UndoLogIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Undo a Drink"
    static let openAppWhenRun = false
    static let isDiscoverable = false

    @Parameter(title: "Log ID")
    var logID: String

    init() {}

    init(logID: String) {
        self.logID = logID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let undo = IntentActions.undo, let id = UUID(uuidString: logID) else { throw IntentError.notUndone }
        do {
            try await undo(id)
        } catch {
            throw IntentError.notUndone
        }
        return .result()
    }
}
