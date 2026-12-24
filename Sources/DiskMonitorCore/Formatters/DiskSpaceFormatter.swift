import Foundation

/// Utility formatter for human-readable byte sizes, percentages, and storage summaries.
/// Formats all numbers rounded to whole integers according to standard mathematical rules.
public final class DiskSpaceFormatter: Sendable {
    public static let shared = DiskSpaceFormatter()

    public init() {}

    /// Formats a raw byte count into a localized string rounded to the nearest integer
    /// according to standard mathematical rules (.toNearestOrAwayFromZero).
    /// Examples:
    ///   465_850_000_000 (465.85 GB) -> "466 ГБ"
    ///   994_610_000_000 (994.61 GB) -> "995 ГБ"
    ///   57_344_000 (57.34 MB)       -> "57 МБ"
    public func string(fromByteCount byteCount: Int64) -> String {
        let doubleVal = Double(max(0, byteCount))

        // Determine appropriate unit threshold
        // >= 0.9995 TB rounds to 1 TB, >= 0.9995 GB rounds to 1 GB, etc.
        let unit: UnitInformationStorage
        if doubleVal >= 999_500_000_000 {
            unit = .terabytes
        } else if doubleVal >= 999_500_000 {
            unit = .gigabytes
        } else if doubleVal >= 999_500 {
            unit = .megabytes
        } else if doubleVal >= 1_000 {
            unit = .kilobytes
        } else {
            unit = .bytes
        }

        let measurement = Measurement(value: doubleVal, unit: UnitInformationStorage.bytes).converted(to: unit)
        let roundedValue = measurement.value.rounded(.toNearestOrAwayFromZero)
        let roundedMeasurement = Measurement(value: roundedValue, unit: unit)

        return roundedMeasurement.formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
        )
    }

    /// Formats a ratio (0.0 to 1.0) as a localized percentage rounded to the nearest whole integer
    /// according to standard mathematical rules (.toNearestOrAwayFromZero).
    /// Examples:
    ///   0.468 -> "47%"
    ///   0.464 -> "46%"
    public func formatPercentage(_ ratio: Double) -> String {
        ratio.formatted(
            .percent.precision(.fractionLength(0)).rounded(rule: .toNearestOrAwayFromZero)
        )
    }

    /// Formats a complete free space summary for a volume capacity.
    /// Example: "466 ГБ свободно из 995 ГБ"
    public func formatFreeSpaceSummary(for capacity: VolumeCapacity) -> String {
        let freeStr = string(fromByteCount: capacity.effectiveAvailableBytes)
        let totalStr = string(fromByteCount: capacity.totalBytes)
        return "\(freeStr) свободно из \(totalStr)"
    }

    /// Formats a complete used space summary for a volume capacity.
    /// Example: "529 ГБ занято (53%)"
    public func formatUsedSpaceSummary(for capacity: VolumeCapacity) -> String {
        let usedStr = string(fromByteCount: capacity.usedBytes)
        let pctStr = formatPercentage(capacity.usedPercentage)
        return "\(usedStr) занято (\(pctStr))"
    }

    /// Formats purgeable space info if present.
    /// Example: "7 ГБ можно очистить"
    public func formatPurgeableSpace(for capacity: VolumeCapacity) -> String? {
        guard capacity.purgeableBytes > 50 * 1024 * 1024 else { return nil } // Only display if > 50 MB
        let purgeableStr = string(fromByteCount: capacity.purgeableBytes)
        return "\(purgeableStr) можно очистить"
    }
}
