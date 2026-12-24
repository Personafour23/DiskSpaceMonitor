import XCTest
@testable import DiskMonitorCore

final class DiskSpaceFormatterTests: XCTestCase {
    func testByteFormatting() {
        let formatter = DiskSpaceFormatter.shared

        let oneGigabyte: Int64 = 1_000_000_000
        let formatted = formatter.string(fromByteCount: oneGigabyte)
        // In Russian locale "1 ГБ", in English "1 GB"
        XCTAssertTrue(formatted.contains("1") && (formatted.contains("ГБ") || formatted.contains("GB")))
    }

    func testMathematicalIntegerRoundingForBytes() {
        let formatter = DiskSpaceFormatter.shared

        // 465.49 GB rounds down to 465 GB
        let roundDown = formatter.string(fromByteCount: 465_499_999_999)
        XCTAssertTrue(roundDown.contains("465"))

        // 465.50 GB rounds up to 466 GB
        let roundUp = formatter.string(fromByteCount: 465_500_000_000)
        XCTAssertTrue(roundUp.contains("466"))

        // 994.61 GB rounds up to 995 GB
        let macintoshHD = formatter.string(fromByteCount: 994_610_000_000)
        XCTAssertTrue(macintoshHD.contains("995"))

        // 57.34 MB rounds to 57 MB
        let dmg = formatter.string(fromByteCount: 57_344_000)
        XCTAssertTrue(dmg.contains("57"))
    }

    func testMathematicalIntegerRoundingForPercentages() {
        let formatter = DiskSpaceFormatter.shared

        // 46.4% rounds down to 46%
        let roundDown = formatter.formatPercentage(0.464)
        XCTAssertTrue(roundDown.contains("46"))
        XCTAssertFalse(roundDown.contains(","))
        XCTAssertFalse(roundDown.contains("."))

        // 46.5% rounds up to 47%
        let roundUp = formatter.formatPercentage(0.465)
        XCTAssertTrue(roundUp.contains("47"))
        XCTAssertFalse(roundUp.contains(","))
        XCTAssertFalse(roundUp.contains("."))

        // 46.8% rounds up to 47%
        let roundUp2 = formatter.formatPercentage(0.468)
        XCTAssertTrue(roundUp2.contains("47"))
    }

    func testFreeSpaceSummaryFormatting() {
        let formatter = DiskSpaceFormatter.shared
        let capacity = VolumeCapacity(
            totalBytes: 500_000_000_000,
            availableBytes: 250_000_000_000
        )
        let summary = formatter.formatFreeSpaceSummary(for: capacity)
        XCTAssertTrue(summary.contains("свободно из"))
    }

    func testPurgeableSpaceFormattingThreshold() {
        let formatter = DiskSpaceFormatter.shared

        // Less than 50MB purgeable -> should return nil to avoid clutter
        let smallPurgeable = VolumeCapacity(
            totalBytes: 100_000_000_000,
            availableBytes: 50_000_000_000,
            importantUsageAvailableBytes: 50_010_000_000 // 10 MB purgeable
        )
        XCTAssertNil(formatter.formatPurgeableSpace(for: smallPurgeable))

        // Greater than 50MB purgeable -> should return formatted string
        let largePurgeable = VolumeCapacity(
            totalBytes: 100_000_000_000,
            availableBytes: 50_000_000_000,
            importantUsageAvailableBytes: 55_000_000_000 // 5 GB purgeable
        )
        let purgeableStr = formatter.formatPurgeableSpace(for: largePurgeable)
        XCTAssertNotNil(purgeableStr)
        XCTAssertTrue(purgeableStr?.contains("можно очистить") == true)
    }
}
