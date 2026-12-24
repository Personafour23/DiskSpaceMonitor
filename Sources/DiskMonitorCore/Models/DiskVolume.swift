import Foundation

/// Entity representing a mounted volume on macOS.
public struct DiskVolume: Identifiable, Sendable, Codable, Hashable {
    /// Unique identifier for the volume (UUID string or URL path fallback).
    public let id: String

    /// Human-readable display name of the volume.
    public let name: String

    /// File system mount point URL (e.g. file:/// or file:///Volumes/External).
    public let mountURL: URL

    /// Underlying file system description (e.g. "APFS", "Mac OS Extended (Journaled)", "ExFAT").
    public let fileSystemType: String

    /// Volume category classification.
    public let volumeType: VolumeType

    /// Whether this volume resides on an internal drive.
    public let isInternal: Bool

    /// Whether this volume is on removable media (USB, SD card, etc.).
    public let isRemovable: Bool

    /// Whether the volume can be programmatically unmounted and ejected.
    public let isEjectable: Bool

    /// Whether the volume is read-only.
    public let isReadOnly: Bool

    /// Storage metrics for this volume.
    public let capacity: VolumeCapacity

    /// Storage warning state based on free space percentage.
    public var warningLevel: DiskWarningLevel {
        DiskWarningLevel.evaluate(availablePercentage: capacity.availablePercentage)
    }

    /// Whether this volume is the primary boot/root volume of macOS (`/`).
    public var isRootVolume: Bool {
        mountURL.path == "/"
    }

    public init(
        id: String,
        name: String,
        mountURL: URL,
        fileSystemType: String,
        volumeType: VolumeType,
        isInternal: Bool,
        isRemovable: Bool,
        isEjectable: Bool,
        isReadOnly: Bool,
        capacity: VolumeCapacity
    ) {
        self.id = id
        self.name = name
        self.mountURL = mountURL
        self.fileSystemType = fileSystemType
        self.volumeType = volumeType
        self.isInternal = isInternal
        self.isRemovable = isRemovable
        self.isEjectable = isEjectable
        self.isReadOnly = isReadOnly
        self.capacity = capacity
    }
}
