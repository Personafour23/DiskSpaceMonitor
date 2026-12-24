import SwiftUI
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// View row rendering details, metrics, and actions for an individual disk volume.
public struct VolumeRowView: View {
    public let volume: DiskVolume
    public let onEject: (() -> Void)?
    public let onOpen: (() -> Void)?

    private let formatter = DiskSpaceFormatter.shared

    public init(
        volume: DiskVolume,
        onEject: (() -> Void)? = nil,
        onOpen: (() -> Void)? = nil
    ) {
        self.volume = volume
        self.onEject = onEject
        self.onOpen = onOpen
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header: Clickable disk info + Eject Button
            HStack(alignment: .center, spacing: 8) {
                Button {
                    onOpen?()
                } label: {
                    HStack(alignment: .center, spacing: 8) {
                        Image(systemName: volume.volumeType.sfSymbolName)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(iconColor)
                            .frame(width: 22, height: 22)

                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text(volume.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .lineLimit(1)

                                if volume.isRootVolume {
                                    Text("Системный")
                                        .font(.system(size: 9, weight: .medium))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Color.accentColor.opacity(0.15))
                                        .foregroundStyle(Color.accentColor)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                }

                                if volume.isReadOnly {
                                    Text("Только чтение")
                                        .font(.system(size: 9, weight: .medium))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Color.secondary.opacity(0.15))
                                        .foregroundStyle(.secondary)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                }
                            }

                            Text("\(volume.fileSystemType) • \(volume.volumeType.localizedTitle)")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        // Warning indicator icon if space is running low
                        if volume.warningLevel != .normal {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(volume.warningLevel == .critical ? Color.red : Color.orange)
                                .help(volume.warningLevel.localizedDescription)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(onOpen == nil)
                .help("Открыть «\(volume.name)» в Finder")

                // Eject Button for ejectable or removable non-root drives
                if (volume.isEjectable || volume.isRemovable) && !volume.isRootVolume, let onEject = onEject {
                    Button(action: onEject) {
                        Image(systemName: "eject.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(5)
                            .background(Color.secondary.opacity(0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Безопасно извлечь том «\(volume.name)»")
                }
            }

            // Clickable progress bar & capacity summary
            Button {
                onOpen?()
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    // Storage Progress Bar
                    StorageBarView(
                        capacity: volume.capacity,
                        warningLevel: volume.warningLevel,
                        height: 7
                    )

                    // Storage Details
                    HStack {
                        Text(formatter.formatFreeSpaceSummary(for: volume.capacity))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.primary)

                        Spacer()

                        Text(formatter.formatPercentage(volume.capacity.availablePercentage) + " свободно")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    // Purgeable space notice if significant
                    if let purgeableText = formatter.formatPurgeableSpace(for: volume.capacity) {
                        Text(purgeableText)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(onOpen == nil)
            .help("Открыть «\(volume.name)» в Finder")
        }
        .padding(.vertical, 4)
    }

    private var iconColor: Color {
        switch volume.warningLevel {
        case .normal:
            return volume.isInternal ? Color.accentColor : Color.teal
        case .warning:
            return Color.orange
        case .critical:
            return Color.red
        }
    }
}
