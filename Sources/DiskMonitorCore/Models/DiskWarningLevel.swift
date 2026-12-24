import Foundation

/// Health indicator for available storage.
public enum DiskWarningLevel: String, Sendable, Codable, CaseIterable {
    case normal
    case warning
    case critical

    /// Evaluates the warning level given an available percentage (0.0 ... 1.0).
    public static func evaluate(availablePercentage: Double) -> DiskWarningLevel {
        if availablePercentage <= 0.05 {
            return .critical
        } else if availablePercentage <= 0.15 {
            return .warning
        } else {
            return .normal
        }
    }

    /// Localized status message.
    public var localizedDescription: String {
        switch self {
        case .normal:
            return "Достаточно места"
        case .warning:
            return "Заканчивается место (менее 15%)"
        case .critical:
            return "Критически мало места (менее 5%)"
        }
    }
}
