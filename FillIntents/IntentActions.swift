import AppIntents
import Foundation

/// The app installs these at launch. The widget target has no AppModel, and these intents run in the app.
@MainActor
enum IntentActions {
    static var log: (@MainActor (LogAmount, LogSource) async throws -> Void)?
    static var undo: (@MainActor (UUID) async throws -> Void)?
}

enum IntentError: Error, CustomLocalizedStringResourceConvertible, LocalizedError {
    case notLogged, notUndone

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notLogged: "Your drink was not logged. Open Fill and try again."
        case .notUndone: "The drink was not removed. Open Fill and try again."
        }
    }

    var errorDescription: String? { String(localized: localizedStringResource) }
}
