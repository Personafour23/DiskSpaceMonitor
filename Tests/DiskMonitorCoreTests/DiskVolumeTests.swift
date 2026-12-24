import XCTest
@testable import DiskMonitorCore

final class DiskVolumeTests: XCTestCase {
    func testVolumeCapacityCalculations() {
        // 1 TB total, 400 GB available, 450 GB important-usage available (50 GB purgeable)
        let capacity = VolumeCapacity(
            totalBytes: 1_000_000_000_000,
            availableBytes: 400_000_000_000,
            importantUsageAvailableBytes: 450_000_000_000
        )

        XCTAssertEqual(capacity.totalBytes, 1_000_000_000_000)
        XCTAssertEqual(capacity.availableBytes, 400_000_000_000)
        XCTAssertEqual(capacity.effectiveAvailableBytes, 450_000_000_000)
        XCTAssertEqual(capacity.purgeableBytes, 50_000_000_000)
        XCTAssertEqual(capacity.usedBytes, 550_000_000_000)

        // Ratios
        XCTAssertEqual(capacity.usedPercentage, 0.55, accuracy: 0.001)
        XCTAssertEqual(capacity.availablePercentage, 0.45, accuracy: 0.001)
        XCTAssertEqual(capacity.purgeablePercentage, 0.05, accuracy: 0.001)
    }

    func testZeroCapacityDoesNotDivideByZero() {
        let capacity = VolumeCapacity(totalBytes: 0, availableBytes: 0)
        XCTAssertEqual(capacity.usedPercentage, 0.0)
        XCTAssertEqual(capacity.availablePercentage, 0.0)
        XCTAssertEqual(capacity.purgeablePercentage, 0.0)
        XCTAssertEqual(capacity.usedBytes, 0)
    }

    func testWarningLevels() {
        // Above 15% is normal
        XCTAssertEqual(DiskWarningLevel.evaluate(availablePercentage: 0.50), .normal)
        XCTAssertEqual(DiskWarningLevel.evaluate(availablePercentage: 0.16), .normal)

        // 5% - 15% is warning
        XCTAssertEqual(DiskWarningLevel.evaluate(availablePercentage: 0.15), .warning)
        XCTAssertEqual(DiskWarningLevel.evaluate(availablePercentage: 0.08), .warning)

        // <= 5% is critical
        XCTAssertEqual(DiskWarningLevel.evaluate(availablePercentage: 0.05), .critical)
        XCTAssertEqual(DiskWarningLevel.evaluate(availablePercentage: 0.01), .critical)
        XCTAssertEqual(DiskWarningLevel.evaluate(availablePercentage: 0.0), .critical)
    }

    func testDiskVolumeRootDetection() {
        let rootVolume = DiskVolume(
            id: "root-uuid",
            name: "Macintosh HD",
            mountURL: URL(fileURLWithPath: "/"),
            fileSystemType: "APFS",
            volumeType: .internalSystem,
            isInternal: true,
            isRemovable: false,
            isEjectable: false,
            isReadOnly: false,
            capacity: VolumeCapacity(totalBytes: 100, availableBytes: 50)
        )
        XCTAssertTrue(rootVolume.isRootVolume)

        let externalVolume = DiskVolume(
            id: "ext-uuid",
            name: "Backup SSD",
            mountURL: URL(fileURLWithPath: "/Volumes/Backup SSD"),
            fileSystemType: "APFS",
            volumeType: .externalDrive,
            isInternal: false,
            isRemovable: true,
            isEjectable: true,
            isReadOnly: false,
            capacity: VolumeCapacity(totalBytes: 100, availableBytes: 50)
        )
        XCTAssertFalse(externalVolume.isRootVolume)
        XCTAssertTrue(externalVolume.isEjectable)
    }
}
