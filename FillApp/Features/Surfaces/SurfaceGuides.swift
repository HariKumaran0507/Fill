/// Text for the Shortcuts tab. The menu names follow iOS wording.
struct Surface: Identifiable {
    struct Guide: Identifiable {
        let title: String
        let steps: [String]
        var id: String { title }
    }

    let id: String
    let title: String
    let symbol: String
    let effort: String
    let summary: String
    var warning: String?
    let guides: [Guide]
}

extension Surface {
    static let all = [widgets, liveActivity, actionButton, backTap, nfc]

    private static let widgets = Surface(
        id: "widgets",
        title: "Home Screen and Lock Screen widgets",
        symbol: "square.grid.2x2",
        effort: "1 tap",
        summary: "The Home Screen widget logs a bottle. The Lock Screen widget shows progress and opens Fill.",
        guides: [
            Guide(title: "Add to the Home Screen", steps: [
                "Touch and hold an empty part of the Home Screen until the apps jiggle.",
                "Tap Edit, then Add Widget.",
                "Search for Fill and choose a size.",
                "Tap Add Widget, then Done."
            ]),
            Guide(title: "Add to the Lock Screen", steps: [
                "Touch and hold the Lock Screen, then tap Customize.",
                "Choose the Lock Screen, then tap the widget area below the clock.",
                "Choose Fill and pick a widget.",
                "Tap Done."
            ])
        ]
    )

    private static let liveActivity = Surface(
        id: "liveActivity",
        title: "Live Activity",
        symbol: "lock.iphone",
        effort: "1 tap",
        summary: "Shows your day on the Lock Screen and in the Dynamic Island. Log without opening Fill.",
        guides: [
            Guide(title: "How to turn it on", steps: [
                "On iOS 26 or later, it starts by itself at wake time. "
                    + "The day before, open Fill or log from a widget, Siri or the Live Activity.",
                "During the day, opening Fill or logging a drink also starts it.",
                "If it does not appear, open Settings, then Apps, then Fill, and turn on Live Activities."
            ])
        ]
    )

    private static let actionButton = Surface(
        id: "actionButton",
        title: "Action Button",
        symbol: "button.programmable",
        effort: "1 press and hold",
        summary: "For iPhone models that have an Action Button.",
        guides: [
            Guide(title: "How to set it up", steps: [
                "Open Settings, then Action Button.",
                "Swipe to Shortcut.",
                "Tap Choose a Shortcut.",
                "Pick Log Bottle from Fill."
            ])
        ]
    )

    private static let backTap = Surface(
        id: "backTap",
        title: "Back Tap",
        symbol: "hand.tap",
        effort: "2 or 3 taps",
        summary: "Tap the back of your iPhone to log a bottle.",
        guides: [
            Guide(title: "Set up Back Tap", steps: [
                "In the Shortcuts app, tap + and add the Log Bottle action from Fill. "
                    + "Name the shortcut Log Bottle.",
                "Open Settings, then Accessibility, Touch, Back Tap.",
                "Choose Double Tap or Triple Tap.",
                "Under Shortcuts, choose Log Bottle."
            ])
        ]
    )

    private static let nfc = Surface(
        id: "nfc",
        title: "NFC sticker (optional)",
        symbol: "wave.3.right",
        effort: "0 taps",
        summary: "Hold your iPhone near a sticker to log a bottle. The screen must be awake.",
        warning: "Metal or insulated bottles block ordinary stickers. Use on-metal NTAG215 tags.",
        guides: [
            Guide(title: "Set up an NFC sticker", steps: [
                "Open the Shortcuts app and go to Automation.",
                "Tap + and choose NFC.",
                "Tap Scan, hold the top of your iPhone near the sticker, and name the tag.",
                "Choose Run Immediately, turn Notify When Run off, then tap Next.",
                "Add the Log Bottle action from Fill.",
                "Set \"Logged from\" to NFC tag, then tap Done."
            ])
        ]
    )
}
