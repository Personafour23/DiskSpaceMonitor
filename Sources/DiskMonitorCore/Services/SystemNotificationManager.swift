import Foundation
import UserNotifications

/// Outcome of evaluating current disk and thermal metrics for alerts.
public struct AlertDecision: Sendable, Equatable {
    public let identifier: String
    public let title: String
    public let body: String

    public init(identifier: String, title: String, body: String) {
        self.identifier = identifier
        self.title = title
        self.body = body
    }
}

/// Stateful hysteresis and cooldown evaluator preventing notification spam.
/// Pure logic kept separate from UserNotifications so it can be unit-tested directly.
public final class AlertEvaluator: @unchecked Sendable {
    private let diskCooldown: TimeInterval
    private let thermalCooldown: TimeInterval
    private let requiredHotSamples: Int
    private let thermalResetThreshold: Int

    private var lastDiskLevelByVolume: [String: DiskWarningLevel] = [:]
    private var lastDiskAlertTime: [String: Date] = [:]
    private var consecutiveHotSamples: Int = 0
    private var thermalAlertActive: Bool = false
    private var lastThermalAlertTime: Date?

    public init(
        diskCooldown: TimeInterval = 30 * 60,
        thermalCooldown: TimeInterval = 15 * 60,
        requiredHotSamples: Int = 3,
        thermalResetThreshold: Int = 75
    ) {
        self.diskCooldown = diskCooldown
        self.thermalCooldown = thermalCooldown
        self.requiredHotSamples = max(1, requiredHotSamples)
        self.thermalResetThreshold = thermalResetThreshold
    }

    /// Evaluates disk volumes and returns notifications to post.
    public func evaluateVolumes(
        _ volumes: [DiskVolume],
        formatter: DiskSpaceFormatter = .shared,
        now: Date = Date()
    ) -> [AlertDecision] {
        var alerts: [AlertDecision] = []
        let activeIds = Set(volumes.map(\.id))

        // Clean up state for unmounted volumes
        lastDiskLevelByVolume = lastDiskLevelByVolume.filter { activeIds.contains($0.key) }
        lastDiskAlertTime = lastDiskAlertTime.filter { activeIds.contains($0.key) }

        for volume in volumes {
            // Skip read-only volumes (e.g. mounted DMG installers)
            guard !volume.isReadOnly else { continue }

            let level = volume.warningLevel
            let previousLevel = lastDiskLevelByVolume[volume.id] ?? .normal

            if level == .normal {
                lastDiskLevelByVolume[volume.id] = .normal
                continue
            }

            let isEscalation = (previousLevel == .warning && level == .critical)
            let isNewWarning = (previousLevel == .normal)
            let cooldownElapsed = lastDiskAlertTime[volume.id].map { now.timeIntervalSince($0) >= diskCooldown } ?? true

            if isNewWarning || isEscalation || cooldownElapsed {
                let freeStr = formatter.string(fromByteCount: volume.capacity.effectiveAvailableBytes)
                let pctStr = formatter.formatPercentage(volume.capacity.availablePercentage)
                let title = level == .critical
                    ? "Критически мало места: \(volume.name)"
                    : "Заканчивается место: \(volume.name)"
                let body = "Свободно \(freeStr) (\(pctStr)). Рекомендуется очистить ненужные файлы или Корзину."

                alerts.append(AlertDecision(
                    identifier: "disk-alert-\(volume.id)",
                    title: title,
                    body: body
                ))
                lastDiskLevelByVolume[volume.id] = level
                lastDiskAlertTime[volume.id] = now
            }
        }

        return alerts
    }

    /// Evaluates hardware temperatures and returns an alert if sustained overheating occurs.
    public func evaluateThermal(
        _ metrics: HardwareThermalMetrics,
        now: Date = Date()
    ) -> AlertDecision? {
        let cpu = metrics.cpuTemperature
        let gpu = metrics.gpuTemperature
        let maxTemp = max(cpu ?? 0, gpu ?? 0)
        guard cpu != nil || gpu != nil else { return nil }

        if maxTemp < thermalResetThreshold {
            consecutiveHotSamples = 0
            thermalAlertActive = false
            return nil
        }

        guard metrics.level == .hot else {
            consecutiveHotSamples = 0
            return nil
        }

        consecutiveHotSamples += 1
        guard consecutiveHotSamples >= requiredHotSamples else { return nil }

        let cooldownElapsed = lastThermalAlertTime.map { now.timeIntervalSince($0) >= thermalCooldown } ?? true
        guard !thermalAlertActive || cooldownElapsed else { return nil }

        var parts: [String] = []
        if let cpu = cpu { parts.append("CPU: \(cpu)°C") }
        if let gpu = gpu { parts.append("GPU: \(gpu)°C") }

        thermalAlertActive = true
        lastThermalAlertTime = now

        return AlertDecision(
            identifier: "thermal-alert-hot",
            title: "Высокая температура Mac",
            body: "Зафиксирован длительный нагрев (\(parts.joined(separator: ", ")))."
        )
    }

    /// Resets alert state (for example when user re-enables notifications).
    public func reset() {
        lastDiskLevelByVolume.removeAll()
        lastDiskAlertTime.removeAll()
        consecutiveHotSamples = 0
        thermalAlertActive = false
        lastThermalAlertTime = nil
    }
}

/// Manages macOS user notifications for low disk space and high CPU/GPU temperatures.
public final class SystemNotificationManager: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    public static let shared = SystemNotificationManager()

    private let evaluator = AlertEvaluator()

    /// True only when running inside a proper `.app` bundle where UserNotifications is supported.
    public var isSupported: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    private override init() {
        super.init()
    }

    /// Configures notification delegate so banners appear even when the menu bar app is active.
    public func configureDelegate() {
        guard isSupported else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    /// Checks whether notifications are currently authorized.
    public func isAuthorized() async -> Bool {
        guard isSupported else { return false }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    /// Requests user permission to send alert, badge, and sound notifications.
    public func requestAuthorization() async -> Bool {
        guard isSupported else { return false }
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    /// Evaluates disk volumes and dispatches notifications if needed.
    public func checkVolumes(_ volumes: [DiskVolume]) {
        guard isSupported else { return }
        let alerts = evaluator.evaluateVolumes(volumes)
        for alert in alerts {
            post(alert)
        }
    }

    /// Evaluates CPU/GPU temperatures and dispatches a notification if sustained overheating occurs.
    public func checkThermal(_ metrics: HardwareThermalMetrics) {
        guard isSupported else { return }
        if let alert = evaluator.evaluateThermal(metrics) {
            post(alert)
        }
    }

    /// Resets cooldown/hysteresis state.
    public func resetState() {
        evaluator.reset()
    }

    private func post(_ decision: AlertDecision) {
        let content = UNMutableNotificationContent()
        content.title = decision.title
        content.body = decision.body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: decision.identifier,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - UNUserNotificationCenterDelegate

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
