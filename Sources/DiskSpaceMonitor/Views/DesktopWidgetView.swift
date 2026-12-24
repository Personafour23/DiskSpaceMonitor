import SwiftUI
import AppKit
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// Liquid Glass styled desktop widget displaying live disk storage, CPU/GPU temperatures, and quick actions.
public struct DesktopWidgetView: View {
    @ObservedObject public var viewModel: DiskMonitorViewModel
    public var onClose: (() -> Void)?
    public var onTogglePin: (() -> Void)?

    private let formatter = DiskSpaceFormatter.shared

    public init(
        viewModel: DiskMonitorViewModel,
        onClose: (() -> Void)? = nil,
        onTogglePin: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.onClose = onClose
        self.onTogglePin = onTogglePin
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Widget Header: App Title, Pin, Close
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.accentColor)

                Text("Дисковое пространство")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.primary)

                Spacer()

                HStack(spacing: 6) {
                    if let onTogglePin = onTogglePin {
                        Button {
                            onTogglePin()
                        } label: {
                            Image(systemName: viewModel.isWidgetAlwaysOnTop ? "pin.fill" : "pin")
                                .font(.system(size: 11))
                                .foregroundStyle(viewModel.isWidgetAlwaysOnTop ? Color.accentColor : Color.secondary)
                                .frame(width: 20, height: 20)
                                .background(Color.secondary.opacity(0.12))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(viewModel.isWidgetAlwaysOnTop ? "Закреплен поверх всех окон" : "Обычный уровень рабочего стола")
                    }

                    if let onClose = onClose {
                        Button {
                            onClose()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Color.secondary)
                                .frame(width: 20, height: 20)
                                .background(Color.secondary.opacity(0.12))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Скрыть виджет с рабочего стола")
                    }
                }
            }

            // Liquid Glass Thermal Badges (CPU & GPU)
            HStack(spacing: 8) {
                // CPU Temperature Pill
                HStack(spacing: 5) {
                    Image(systemName: "cpu")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(cpuColor)

                    Text("CPU")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)

                    if let temp = viewModel.thermalMetrics.cpuTemperature {
                        Text("\(temp)°C")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(cpuColor)
                    } else {
                        Text("—")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    Capsule()
                        .fill(Color.secondary.opacity(0.12))
                )
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                )

                // GPU Temperature Pill
                HStack(spacing: 5) {
                    Image(systemName: "display")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(gpuColor)

                    Text("GPU")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)

                    if let temp = viewModel.thermalMetrics.gpuTemperature {
                        Text("\(temp)°C")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(gpuColor)
                    } else {
                        Text("—")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    Capsule()
                        .fill(Color.secondary.opacity(0.12))
                )
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                )

                Spacer()

                // Thermal state dot indicator
                Circle()
                    .fill(cpuColor)
                    .frame(width: 7, height: 7)
                    .help(viewModel.thermalMetrics.level.localizedTitle)
            }

            Divider()
                .opacity(0.3)

            // Volumes List
            if viewModel.volumes.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Чтение дисков...")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.vertical, 6)
            } else {
                VStack(spacing: 9) {
                    ForEach(viewModel.volumes.prefix(3)) { volume in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .center) {
                                Button {
                                    viewModel.open(volume: volume)
                                } label: {
                                    HStack(alignment: .center) {
                                        Image(systemName: volume.volumeType.sfSymbolName)
                                            .font(.system(size: 11))
                                            .foregroundStyle(volumeColor(for: volume))

                                        Text(volume.name)
                                            .font(.system(size: 12, weight: .semibold))
                                            .lineLimit(1)

                                        Spacer()

                                        Text(formatter.string(fromByteCount: volume.capacity.effectiveAvailableBytes) + " своб.")
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .help("Открыть «\(volume.name)» в Finder")

                                // Safe Eject Button for ejectable or removable non-root drives
                                if (volume.isEjectable || volume.isRemovable) && !volume.isRootVolume {
                                    Button {
                                        viewModel.eject(volume: volume)
                                    } label: {
                                        Image(systemName: "eject.fill")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(Color.secondary)
                                            .padding(3.5)
                                            .background(Color.secondary.opacity(0.15))
                                            .clipShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .help("Извлечь том «\(volume.name)»")
                                }
                            }

                            // Storage Bar & Summary (clickable to open in Finder)
                            Button {
                                viewModel.open(volume: volume)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    StorageBarView(
                                        capacity: volume.capacity,
                                        warningLevel: volume.warningLevel,
                                        height: 5
                                    )

                                    HStack {
                                        Text("\(formatter.string(fromByteCount: volume.capacity.totalBytes)) всего")
                                            .font(.system(size: 9))
                                            .foregroundStyle(.tertiary)

                                        Spacer()

                                        Text(formatter.formatPercentage(volume.capacity.availablePercentage))
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help("Открыть «\(volume.name)» в Finder")
                        }

                        if volume.id != viewModel.volumes.prefix(3).last?.id {
                            Divider().opacity(0.2)
                        }
                    }
                }
            }

            Divider()
                .opacity(0.3)

            // Quick Actions Footer Bar
            HStack(spacing: 8) {
                // Empty Trash Button
                Button {
                    viewModel.emptyTrash()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: viewModel.isTrashEmpty ? "trash" : "trash.fill")
                            .font(.system(size: 9, weight: .semibold))
                        Text(viewModel.compactTrashButtonTitle)
                            .font(.system(size: 10, weight: .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(Color.secondary.opacity(viewModel.isTrashEmpty ? 0.06 : 0.12))
                    .foregroundStyle(viewModel.isTrashEmpty ? Color.secondary.opacity(0.6) : Color.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isTrashEmpty)
                .help(viewModel.trashHelpText)

                // Storage Settings Button
                Button {
                    viewModel.openStorageSettings()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "externaldrive.badge.person.crop")
                            .font(.system(size: 9, weight: .semibold))
                        Text("Хранилище")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help("Открыть системный раздел «Управление хранилищем»")
            }
        }
        .padding(14)
        .frame(width: 290)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.25), radius: 18, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.35),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
    }

    private var cpuColor: Color {
        guard let temp = viewModel.thermalMetrics.cpuTemperature else { return .secondary }
        if temp >= 82 { return .red }
        if temp >= 65 { return .orange }
        return .green
    }

    private var gpuColor: Color {
        guard let temp = viewModel.thermalMetrics.gpuTemperature else { return .secondary }
        if temp >= 82 { return .red }
        if temp >= 65 { return .orange }
        return .green
    }

    private func volumeColor(for volume: DiskVolume) -> Color {
        switch volume.warningLevel {
        case .critical:
            return Color.red
        case .warning:
            return Color.orange
        case .normal:
            return volume.isInternal ? Color.accentColor : Color.teal
        }
    }
}
