import Foundation

/// Value type representing disk capacity details and metrics.
public struct VolumeCapacity: Sendable, Codable, Hashable {
    /// Total capacity in bytes.
    public let totalBytes: Int64

    /// Standard available space in bytes (conservative estimation).
    public let availableBytes: Int64

    /// Available space considering purgeable space on APFS volumes.
    public let importantUsageAvailableBytes: Int64

    /// Creates a VolumeCapacity instance with safe calculation of derived metrics.
    public init(
        totalBytes: Int64,
        availableBytes: Int64,
        importantUsageAvailableBytes: Int64 = 0
    ) {
        self.totalBytes = max(0, totalBytes)
        self.availableBytes = max(0, availableBytes)
        self.importantUsageAvailableBytes = max(0, importantUsageAvailableBytes)
    }

    /// Effective available space in bytes.
    /// Accounts for macOS APFS purgeable files when available.
    public var effectiveAvailableBytes: Int64 {
        max(availableBytes, importantUsageAvailableBytes)
    }

    /// Space that can be purged automatically by macOS (caches, snapshots, iCloud local copies).
    public var purgeableBytes: Int64 {
        max(0, effectiveAvailableBytes - availableBytes)
    }

    /// Used capacity in bytes.
    public var usedBytes: Int64 {
        max(0, totalBytes - effectiveAvailableBytes)
    }

    /// Used space percentage from 0.0 to 1.0.
    public var usedPercentage: Double {
        guard totalBytes > 0 else { return 0.0 }
        let ratio = Double(usedBytes) / Double(totalBytes)
        return min(max(ratio, 0.0), 1.0)
    }

    /// Available space percentage from 0.0 to 1.0.
    public var availablePercentage: Double {
        guard totalBytes > 0 else { return 0.0 }
        let ratio = Double(effectiveAvailableBytes) / Double(totalBytes)
        return min(max(ratio, 0.0), 1.0)
    }

    /// Purgeable space percentage from 0.0 to 1.0.
    public var purgeablePercentage: Double {
        guard totalBytes > 0 else { return 0.0 }
        let ratio = Double(purgeableBytes) / Double(totalBytes)
        return min(max(ratio, 0.0), 1.0)
    }
}
