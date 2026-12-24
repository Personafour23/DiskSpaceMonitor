import WidgetKit
import SwiftUI
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// Provides timeline entries for the DiskSpaceWidget.
struct DiskTimelineProvider: TimelineProvider {
    typealias Entry = DiskWidgetEntry

    func placeholder(in context: Context) -> DiskWidgetEntry {
        DiskWidgetEntry.mock
    }

    func getSnapshot(in context: Context, completion: @escaping (DiskWidgetEntry) -> Void) {
        if context.isPreview {
            completion(DiskWidgetEntry.mock)
            return
        }
        Task { @MainActor in
            let entry = await fetchSnapshot()
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DiskWidgetEntry>) -> Void) {
        Task { @MainActor in
            let entry = await fetchSnapshot()
            // Schedule next update in 15 minutes
            let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
            let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
            completion(timeline)
        }
    }

    @MainActor
    private func fetchSnapshot() async -> DiskWidgetEntry {
        let service = SystemDiskMonitoringService.shared
        let volumes = (try? await service.fetchVolumes()) ?? []
        let totalCapacity = volumes.reduce(0) { $0 + $1.capacity.totalBytes }
        let totalAvailable = volumes.reduce(0) { $0 + $1.capacity.effectiveAvailableBytes }
        let thermal = HardwareThermalService.shared.fetchMetrics()

        return DiskWidgetEntry(
            date: Date(),
            volumes: volumes,
            totalCapacityBytes: totalCapacity,
            totalAvailableBytes: totalAvailable,
            isPlaceholder: false,
            cpuTemperature: thermal.cpuTemperature,
            gpuTemperature: thermal.gpuTemperature
        )
    }
}
