import Foundation
import WidgetKit

struct FillEntry: TimelineEntry {
    let date: Date
    /// Nil before setup or when the store cannot be read.
    let state: WidgetState?

    static var sample: FillEntry {
        let now = Date()
        let state = WidgetState(
            date: now, loggedBottles: 2, targetBottles: 4.5, bottleOz: 24, status: .onPace, fraction: 2 / 4.5
        )
        return FillEntry(date: now, state: state)
    }
}

struct FillProvider: TimelineProvider {
    func placeholder(in context: Context) -> FillEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (FillEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
            return
        }
        Task { @MainActor in
            completion(Self.entries()?.first ?? FillEntry(date: Date(), state: nil))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<FillEntry>) -> Void) {
        Task { @MainActor in
            if let entries = Self.entries() {
                completion(Timeline(entries: entries, policy: .atEnd))
            } else {
                // The app reloads after setup; this retries a passing read error.
                let retry = Date().addingTimeInterval(1800)
                completion(Timeline(entries: [FillEntry(date: Date(), state: nil)], policy: .after(retry)))
            }
        }
    }

    @MainActor private static func entries() -> [FillEntry]? {
        do {
            let store = HydrationStore(container: try StoreContainer.make(inMemory: false))
            return try store.widgetEntries()?.map { FillEntry(date: $0.date, state: $0) }
        } catch {
            return nil
        }
    }
}
