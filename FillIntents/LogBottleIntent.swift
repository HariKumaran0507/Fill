import AppIntents

enum IntentAmount: String, AppEnum {
    case full, half

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Amount"
    static let caseDisplayRepresentations: [IntentAmount: DisplayRepresentation] = [
        .full: "Full bottle",
        .half: "Half bottle"
    ]

    var logAmount: LogAmount {
        switch self {
        case .full: .full
        case .half: .half
        }
    }
}

enum IntentSource: String, AppEnum {
    case shortcut, nfc, widget, liveActivity, alarm

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Logged from"
    static let caseDisplayRepresentations: [IntentSource: DisplayRepresentation] = [
        .shortcut: "Shortcut",
        .nfc: "NFC tag",
        .widget: "Widget",
        .liveActivity: "Live Activity",
        .alarm: "Alarm"
    ]

    var logSource: LogSource {
        switch self {
        case .shortcut: .shortcut
        case .nfc: .nfc
        case .widget: .widget
        case .liveActivity: .liveActivity
        case .alarm: .alarm
        }
    }
}

/// A `LiveActivityIntent` runs in the app's process, even from a widget, which leaves one writer.
struct LogBottleIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log Bottle"
    static let description = IntentDescription("Logs water in Fill without opening the app.")
    static let openAppWhenRun = false

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) from \(\.$source)")
    }

    @Parameter(title: "Amount", default: .full)
    var amount: IntentAmount

    @Parameter(title: "Logged from", default: .shortcut)
    var source: IntentSource

    init() {}

    init(amount: IntentAmount, source: IntentSource) {
        self.amount = amount
        self.source = source
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let log = IntentActions.log else { throw IntentError.notLogged }
        do {
            try await log(amount.logAmount, source.logSource)
        } catch {
            throw IntentError.notLogged
        }
        let dialog: IntentDialog = amount == .full ? "Logged a bottle." : "Logged half a bottle."
        return .result(dialog: dialog)
    }
}
