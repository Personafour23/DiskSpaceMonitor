import XCTest
@testable import DiskMonitorCore

final class AlertEvaluatorTests: XCTestCase {
    private func makeVolume(
        id: String = "vol-1",
        name: String = "Macintosh HD",
        availableBytes: Int64,
        totalBytes: Int64 = 100_000_000_000,
        isReadOnly: Bool = false
    ) -> DiskVolume {
        DiskVolume(
            id: id,
            name: name,
            mountURL: URL(fileURLWithPath: "/"),
            fileSystemType: "APFS",
            volumeType: .internalSystem,
            isInternal: true,
            isRemovable: false,
            isEjectable: false,
            isReadOnly: isReadOnly,
            capacity: VolumeCapacity(totalBytes: totalBytes, availableBytes: availableBytes)
        )
    }

    func testDiskWarningTriggersOnceAndEscalatesToCritical() {
        let evaluator = AlertEvaluator(diskCooldown: 1800)
        let t0 = Date(timeIntervalSince1970: 1_000)

        // Normal: no alert
        XCTAssertTrue(evaluator.evaluateVolumes([makeVolume(availableBytes: 50_000_000_000)], now: t0).isEmpty)

        // Warning (10%): fires once
        let warningAlerts = evaluator.evaluateVolumes([makeVolume(availableBytes: 10_000_000_000)], now: t0.addingTimeInterval(10))
        XCTAssertEqual(warningAlerts.count, 1)
        XCTAssertTrue(warningAlerts[0].title.contains("Заканчивается место"))

        // Same warning within cooldown: suppressed
        XCTAssertTrue(evaluator.evaluateVolumes([makeVolume(availableBytes: 9_000_000_000)], now: t0.addingTimeInterval(60)).isEmpty)

        // Escalation to critical (4%): fires immediately even within cooldown
        let criticalAlerts = evaluator.evaluateVolumes([makeVolume(availableBytes: 4_000_000_000)], now: t0.addingTimeInterval(90))
        XCTAssertEqual(criticalAlerts.count, 1)
        XCTAssertTrue(criticalAlerts[0].title.contains("Критически мало места"))

        // Same critical within cooldown: suppressed
        XCTAssertTrue(evaluator.evaluateVolumes([makeVolume(availableBytes: 3_000_000_000)], now: t0.addingTimeInterval(120)).isEmpty)

        // Back to normal resets state; next warning fires immediately
        XCTAssertTrue(evaluator.evaluateVolumes([makeVolume(availableBytes: 40_000_000_000)], now: t0.addingTimeInterval(150)).isEmpty)
        let rearmedAlerts = evaluator.evaluateVolumes([makeVolume(availableBytes: 12_000_000_000)], now: t0.addingTimeInterval(180))
        XCTAssertEqual(rearmedAlerts.count, 1)
    }

    func testReadOnlyVolumeNeverAlerts() {
        let evaluator = AlertEvaluator()
        let dmg = makeVolume(id: "dmg", name: "Installer", availableBytes: 0, isReadOnly: true)
        XCTAssertTrue(evaluator.evaluateVolumes([dmg]).isEmpty)
    }

    func testThermalAlertRequiresSustainedHotAndHysteresis() {
        let evaluator = AlertEvaluator(thermalCooldown: 900, requiredHotSamples: 3, thermalResetThreshold: 75)
        let t0 = Date(timeIntervalSince1970: 2_000)

        let hot = HardwareThermalMetrics(cpuTemperature: 85, gpuTemperature: 78)
        XCTAssertNil(evaluator.evaluateThermal(hot, now: t0))
        XCTAssertNil(evaluator.evaluateThermal(hot, now: t0.addingTimeInterval(3)))

        let alert = evaluator.evaluateThermal(hot, now: t0.addingTimeInterval(6))
        XCTAssertNotNil(alert)
        XCTAssertTrue(alert?.body.contains("CPU: 85°C") == true)

        // Suppressed during cooldown even if still hot
        XCTAssertNil(evaluator.evaluateThermal(hot, now: t0.addingTimeInterval(60)))

        // Still inside hysteresis band (76°C >= 75°C): stays active
        XCTAssertNil(evaluator.evaluateThermal(HardwareThermalMetrics(cpuTemperature: 76, gpuTemperature: 70), now: t0.addingTimeInterval(120)))

        // Drops below reset threshold (70°C < 75°C): re-arms after 3 hot readings again
        XCTAssertNil(evaluator.evaluateThermal(HardwareThermalMetrics(cpuTemperature: 70, gpuTemperature: 65), now: t0.addingTimeInterval(180)))
        XCTAssertNil(evaluator.evaluateThermal(hot, now: t0.addingTimeInterval(183)))
        XCTAssertNil(evaluator.evaluateThermal(hot, now: t0.addingTimeInterval(186)))
        XCTAssertNotNil(evaluator.evaluateThermal(hot, now: t0.addingTimeInterval(189)))
    }
}
