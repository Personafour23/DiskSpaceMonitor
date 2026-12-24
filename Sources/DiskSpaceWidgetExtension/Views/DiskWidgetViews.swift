import SwiftUI
import WidgetKit
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

// MARK: - Root Entry View

struct DiskSpaceWidgetEntryView: View {
    var entry: DiskWidgetEntry
    @Environment(\.widgetFamily) var family

    private let formatter = DiskSpaceFormatter.shared

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                SmallDiskWidgetView(entry: entry)
            case .systemMedium:
                MediumDiskWidgetView(entry: entry)
            case .systemLarge:
                LargeDiskWidgetView(entry: entry)
            default:
                SmallDiskWidgetView(entry: entry)
            }
        }
        .containerBackground(for: .widget) {
            Color(nsColor: .windowBackgroundColor)
        }
    }
}

// MARK: - Small Widget (1x1)

struct SmallDiskWidgetView: View {
    let entry: DiskWidgetEntry
    private let formatter = DiskSpaceFormatter.shared

    var body: some View {
        let volume = entry.primaryVolume
        let capacity = volume?.capacity ?? VolumeCapacity(totalBytes: 0, availableBytes: 0)
        let usedRatio = capacity.usedPercentage

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.accentColor)

                Text(volume?.name ?? "Диск")
                    .font(.system(size: 11, weight: .bold))
                    .lineLimit(1)

                Spacer()

                if entry.cpuTemperature != nil || entry.gpuTemperature != nil {
                    HStack(spacing: 3) {
                        if let cpu = entry.cpuTemperature {
                            HStack(spacing: 1.5) {
                                Image(systemName: "cpu")
                                    .font(.system(size: 7))
                                Text("\(cpu)°")
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .foregroundStyle(tempColor(cpu))
                        }

                        if let gpu = entry.gpuTemperature {
                            HStack(spacing: 1.5) {
                                Image(systemName: "display")
                                    .font(.system(size: 7))
                                Text("\(gpu)°")
                                    .font(.system(size: 8, weight: .bold))
                            }
                            .foregroundStyle(tempColor(gpu))
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(Capsule())
                }
            }

            Spacer()

            // Large Number Free Space
            VStack(alignment: .leading, spacing: 0) {
                Text(formatter.string(fromByteCount: capacity.effectiveAvailableBytes))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Text("свободно")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.secondary.opacity(0.2))
                        .frame(height: 5)

                    RoundedRectangle(cornerRadius: 3)
                        .fill(progressColor(for: capacity.availablePercentage))
                        .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(usedRatio))), height: 5)
                }
            }
            .frame(height: 5)

            HStack {
                Text("Всего: \(formatter.string(fromByteCount: capacity.totalBytes))")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)

                Spacer()

                Text(formatter.formatPercentage(capacity.availablePercentage))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(4)
    }

    private func progressColor(for availableRatio: Double) -> Color {
        if availableRatio <= 0.05 {
            return .red
        } else if availableRatio <= 0.15 {
            return .orange
        } else {
            return .accentColor
        }
    }

    private func tempColor(_ temp: Int) -> Color {
        if temp >= 82 { return .red }
        if temp >= 65 { return .orange }
        return .green
    }
}

// MARK: - Medium Widget (2x1)

struct MediumDiskWidgetView: View {
    let entry: DiskWidgetEntry
    private let formatter = DiskSpaceFormatter.shared

    var body: some View {
        HStack(spacing: 14) {
            // Left Column: Total Summary & CPU/GPU Temperatures
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.accentColor)

                    Text("Память")
                        .font(.system(size: 12, weight: .bold))
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(formatter.string(fromByteCount: entry.totalAvailableBytes))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text("свободно суммарно")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Thermal Badges
                HStack(spacing: 6) {
                    if let cpu = entry.cpuTemperature {
                        HStack(spacing: 3) {
                            Image(systemName: "cpu")
                                .font(.system(size: 8))
                            Text("\(cpu)°C")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(tempColor(cpu))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2.5)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Capsule())
                    }

                    if let gpu = entry.gpuTemperature {
                        HStack(spacing: 3) {
                            Image(systemName: "display")
                                .font(.system(size: 8))
                            Text("\(gpu)°C")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(tempColor(gpu))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2.5)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Capsule())
                    }
                }

                Text("Всего: \(formatter.string(fromByteCount: entry.totalCapacityBytes))")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
            .frame(width: 120)

            Divider()

            // Right Column: Disks breakdown
            VStack(alignment: .leading, spacing: 8) {
                ForEach(entry.volumes.prefix(2)) { volume in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Image(systemName: volume.volumeType.sfSymbolName)
                                .font(.system(size: 10))
                                .foregroundStyle(Color.accentColor)

                            Text(volume.name)
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)

                            Spacer()

                            Text(formatter.string(fromByteCount: volume.capacity.effectiveAvailableBytes))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.primary)
                        }

                        // Capacity Bar
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.secondary.opacity(0.2))
                                    .frame(height: 5)

                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.accentColor)
                                    .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(volume.capacity.usedPercentage))), height: 5)
                            }
                        }
                        .frame(height: 5)

                        HStack {
                            Text(formatter.formatPercentage(volume.capacity.availablePercentage) + " свободно")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("из \(formatter.string(fromByteCount: volume.capacity.totalBytes))")
                                .font(.system(size: 9))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    if volume.id != entry.volumes.prefix(2).last?.id {
                        Divider().opacity(0.3)
                    }
                }
            }
        }
        .padding(4)
    }

    private func tempColor(_ temp: Int) -> Color {
        if temp >= 82 { return .red }
        if temp >= 65 { return .orange }
        return .green
    }
}

// MARK: - Large Widget (2x2)

struct LargeDiskWidgetView: View {
    let entry: DiskWidgetEntry
    private let formatter = DiskSpaceFormatter.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header with Storage summary & Thermal badges
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: "internaldrive.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.accentColor)

                        Text("Дисковое пространство")
                            .font(.system(size: 13, weight: .bold))
                    }

                    Text("\(formatter.string(fromByteCount: entry.totalAvailableBytes)) свободно из \(formatter.string(fromByteCount: entry.totalCapacityBytes))")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Thermal Badges
                HStack(spacing: 5) {
                    if let cpu = entry.cpuTemperature {
                        HStack(spacing: 3) {
                            Image(systemName: "cpu")
                                .font(.system(size: 8))
                            Text("\(cpu)°C")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(tempColor(cpu))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Capsule())
                    }

                    if let gpu = entry.gpuTemperature {
                        HStack(spacing: 3) {
                            Image(systemName: "display")
                                .font(.system(size: 8))
                            Text("\(gpu)°C")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundStyle(tempColor(gpu))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.secondary.opacity(0.12))
                        .clipShape(Capsule())
                    }
                }
            }

            Divider()

            // Disks List
            VStack(spacing: 9) {
                ForEach(entry.volumes.prefix(4)) { volume in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: volume.volumeType.sfSymbolName)
                                .font(.system(size: 12))
                                .foregroundStyle(Color.accentColor)

                            Text(volume.name)
                                .font(.system(size: 12, weight: .semibold))

                            if volume.isRootVolume {
                                Text("Системный")
                                    .font(.system(size: 8, weight: .bold))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Color.accentColor.opacity(0.15))
                                    .foregroundStyle(Color.accentColor)
                                    .clipShape(RoundedRectangle(cornerRadius: 3))
                            }

                            Spacer()

                            Text(formatter.string(fromByteCount: volume.capacity.effectiveAvailableBytes))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary)
                        }

                        // Storage Bar
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2.5)
                                    .fill(Color.secondary.opacity(0.2))
                                    .frame(height: 5)

                                RoundedRectangle(cornerRadius: 2.5)
                                    .fill(Color.accentColor)
                                    .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(volume.capacity.usedPercentage))), height: 5)
                            }
                        }
                        .frame(height: 5)

                        HStack {
                            Text("\(volume.fileSystemType) • \(formatter.string(fromByteCount: volume.capacity.totalBytes)) всего")
                                .font(.system(size: 9))
                                .foregroundStyle(.tertiary)

                            Spacer()

                            Text(formatter.formatPercentage(volume.capacity.availablePercentage))
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if volume.id != entry.volumes.prefix(4).last?.id {
                        Divider().opacity(0.3)
                    }
                }
            }

            Spacer()
        }
        .padding(4)
    }

    private func tempColor(_ temp: Int) -> Color {
        if temp >= 82 { return .red }
        if temp >= 65 { return .orange }
        return .green
    }
}
