import Foundation

/// Thermal status level for hardware monitoring.
public enum ThermalWarningLevel: String, Sendable, Codable {
    case normal
    case warm
    case hot

    public var localizedTitle: String {
        switch self {
        case .normal: return "В норме"
        case .warm: return "Нагрев"
        case .hot: return "Высокая"
        }
    }
}

/// Snapshot of hardware thermal sensor metrics (CPU and GPU).
public struct HardwareThermalMetrics: Sendable, Codable, Equatable {
    /// Average or primary CPU temperature in degrees Celsius (integer rounded).
    public let cpuTemperature: Int?

    /// Average or primary GPU temperature in degrees Celsius (integer rounded).
    public let gpuTemperature: Int?

    /// Thermal status level.
    public var level: ThermalWarningLevel {
        let maxTemp = max(cpuTemperature ?? 0, gpuTemperature ?? 0)
        if maxTemp >= 82 {
            return .hot
        } else if maxTemp >= 65 {
            return .warm
        } else {
            return .normal
        }
    }

    public init(cpuTemperature: Int? = nil, gpuTemperature: Int? = nil) {
        self.cpuTemperature = cpuTemperature
        self.gpuTemperature = gpuTemperature
    }

    public static let unavailable = HardwareThermalMetrics(cpuTemperature: nil, gpuTemperature: nil)
}
