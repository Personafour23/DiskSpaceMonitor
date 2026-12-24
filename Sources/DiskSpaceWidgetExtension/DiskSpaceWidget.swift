import WidgetKit
import SwiftUI
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

@main
struct DiskSpaceWidgetBundle: WidgetBundle {
    var body: some Widget {
        DiskSpaceWidget()
    }
}

struct DiskSpaceWidget: Widget {
    let kind: String = "DiskSpaceWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DiskTimelineProvider()) { entry in
            DiskSpaceWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Дисковое пространство")
        .description("Текущее свободное и занятое место на дисках.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
