import SwiftUI
import WidgetKit

@main
struct FillWidgetBundle: WidgetBundle {
    var body: some Widget {
        FillHomeWidget()
        FillGlanceWidget()
        FillLiveActivity()
    }
}

private let todayURL = URL(string: "fill://today")

struct FillHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FillHome", provider: FillProvider()) { entry in
            HomeWidgetView(state: entry.state)
                .containerBackground(.background, for: .widget)
                .widgetURL(todayURL)
        }
        .configurationDisplayName("Fill")
        .description("Today's bottles, with one-tap logging.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FillGlanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FillGlance", provider: FillProvider()) { entry in
            GlanceWidgetView(state: entry.state)
                .containerBackground(.background, for: .widget)
                .widgetURL(todayURL)
        }
        .configurationDisplayName("Fill glance")
        .description("Today's bottles on your Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}
