import Foundation

/// Categorizes the type of mounted volume.
public enum VolumeType: String, Sendable, Codable, CaseIterable {
    case internalSystem
    case internalData
    case externalDrive
    case removableDisk
    case diskImage
    case networkVolume
    case unknown

    /// Recommended SF Symbol icon for this volume type.
    public var sfSymbolName: String {
        switch self {
        case .internalSystem:
            return "internaldrive.fill"
        case .internalData:
            return "internaldrive"
        case .externalDrive:
            return "externaldrive.fill"
        case .removableDisk:
            return "externaldrive.connected.to.line.below"
        case .diskImage:
            return "doc.zipper"
        case .networkVolume:
            return "server.rack"
        case .unknown:
            return "opticaldiscdrive"
        }
    }

    /// User-friendly localized category title.
    public var localizedTitle: String {
        switch self {
        case .internalSystem:
            return "Внутренний системный диск"
        case .internalData:
            return "Внутренний диск данных"
        case .externalDrive:
            return "Внешний диск"
        case .removableDisk:
            return "Съемный накопитель"
        case .diskImage:
            return "Образ диска (DMG)"
        case .networkVolume:
            return "Сетевой том"
        case .unknown:
            return "Накопитель"
        }
    }
}
