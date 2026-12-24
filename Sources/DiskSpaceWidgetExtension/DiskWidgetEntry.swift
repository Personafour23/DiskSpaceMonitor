import Foundation
import WidgetKit
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// Data snapshot representing disk storage and thermal metrics for WidgetKit timelines.
public struct DiskWidgetEntry: TimelineEntry, Sendable {
    public let date: Date
    public let volumes: [DiskVolume]
    public let totalCapacityBytes: Int64
    public let totalAvailableBytes: Int64
    public let isPlaceholder: Bool
    public let cpuTemperature: Int?
    public let gpuTemperature: Int?

    public init(
        date: Date = Date(),
        volumes: [DiskVolume] = [],
        totalCapacityBytes: Int64 = 0,
        totalAvailableBytes: Int64 = 0,
        isPlaceholder: Bool = false,
        cpuTemperature: Int? = nil,
        gpuTemperature: Int? = nil
    ) {
        self.date = date
        self.volumes = volumes
        self.totalCapacityBytes = totalCapacityBytes
        self.totalAvailableBytes = totalAvailableBytes
        self.isPlaceholder = isPlaceholder
        self.cpuTemperature = cpuTemperature
        self.gpuTemperature = gpuTemperature
    }

    /// Primary system boot volume.
    public var primaryVolume: DiskVolume? {
        volumes.first { $0.isRootVolume } ?? volumes.first
    }

    /// Overall available percentage across all drives.
    public var overallAvailablePercentage: Double {
        guard totalCapacityBytes > 0 else { return 0.0 }
        return Double(totalAvailableBytes) / Double(totalCapacityBytes)
    }

    /// Overall used percentage across all drives.
    public var overallUsedPercentage: Double {
        guard totalCapacityBytes > 0 else { return 0.0 }
        let used = max(0, totalCapacityBytes - totalAvailableBytes)
        return Double(used) / Double(totalCapacityBytes)
    }

    public static var mock: DiskWidgetEntry {
        let capacity = VolumeCapacity(
            totalBytes: 1_000_000_000_000,
            availableBytes: 462_000_000_000,
            importantUsageAvailableBytes: 465_000_000_000
        )
        let primary = DiskVolume(
            id: "mac-hd",
            name: "Macintosh HD",
            mountURL: URL(fileURLWithPath: "/"),
            fileSystemType: "APFS",
            volumeType: .internalSystem,
            isInternal: true,
            isRemovable: false,
            isEjectable: false,
            isReadOnly: false,
            capacity: capacity
        )
        return DiskWidgetEntry(
            date: Date(),
            volumes: [primary],
            totalCapacityBytes: 1_000_000_000_000,
            totalAvailableBytes: 465_000_000_000,
            isPlaceholder: false,
            cpuTemperature: 37,
            gpuTemperature: 35
        )
    }
}
