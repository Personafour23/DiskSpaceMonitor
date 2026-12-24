import SwiftUI
import AppKit
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// Popover view shown when the user clicks the menu bar status icon.
public struct MenuBarPopupView: View {
    @ObservedObject public var viewModel: DiskMonitorViewModel
    private let formatter = DiskSpaceFormatter.shared

    public init(viewModel: DiskMonitorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header with Title & Thermal Glass Badges
            VStack(spacing: 8) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Дисковое пространство")
                            .font(.system(size: 14, weight: .bold))

                        if viewModel.totalCapacityBytes > 0 {
                            Text("\(formatter.string(fromByteCount: viewModel.totalAvailableBytes)) свободно суммарно")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    // Quick Settings toggle
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.isSettingsVisible.toggle()
                        }
                    } label: {
                        Image(systemName: viewModel.isSettingsVisible ? "gearshape.fill" : "gearshape")
                            .font(.system(size: 12))
                            .foregroundStyle(viewModel.isSettingsVisible ? Color.accentColor : Color.secondary)
                            .padding(5)
                            .background(Color.secondary.opacity(0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Настройки отображения и автозапуска")

                    // Refresh button
                    Button {
                        Task {
                            await viewModel.refresh()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12))
                            .padding(5)
                            .background(Color.secondary.opacity(0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Обновить данные дисков и датчиков")
                    .disabled(viewModel.isLoading)
                }

                // Thermal Glass Badges (CPU & GPU)
                HStack(spacing: 8) {
                    // CPU Temperature Glass Pill
                    HStack(spacing: 5) {
                        Image(systemName: "cpu")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(cpuColor)

                        Text("CPU:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        if let temp = viewModel.thermalMetrics.cpuTemperature {
                            Text("\(temp)°C")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(cpuColor)
                        } else {
                            Text("—")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.secondary.opacity(0.1))
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                    )
                    .help("Температура центрального процессора")

                    // GPU Temperature Glass Pill
                    HStack(spacing: 5) {
                        Image(systemName: "display")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(gpuColor)

                        Text("GPU:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        if let temp = viewModel.thermalMetrics.gpuTemperature {
                            Text("\(temp)°C")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(gpuColor)
                        } else {
                            Text("—")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.secondary.opacity(0.1))
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                    )
                    .help("Температура графического процессора")

                    Spacer()

                    // Thermal level description badge
                    Text(viewModel.thermalMetrics.level.localizedTitle)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(overallThermalColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(overallThermalColor.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            // Status notification banner if present
            if let notice = viewModel.statusNotice {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                        .font(.system(size: 11))
                    Text(notice)
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Button {
                        viewModel.statusNotice = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.green.opacity(0.12))
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            // Quick Actions Bar
            HStack(spacing: 8) {
                // Empty Trash Button
                Button {
                    viewModel.emptyTrash()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.isTrashEmpty ? "trash" : "trash.fill")
                            .font(.system(size: 10, weight: .semibold))
                        Text(viewModel.trashButtonTitle)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(Color.secondary.opacity(viewModel.isTrashEmpty ? 0.05 : 0.1))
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
                    HStack(spacing: 5) {
                        Image(systemName: "externaldrive.badge.person.crop")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Хранилище")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(Color.secondary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help("Открыть системный раздел «Управление хранилищем»")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)

            // Settings Collapsible Panel
            if viewModel.isSettingsVisible {
                VStack(alignment: .leading, spacing: 10) {
                    // Menu Bar Display Mode (Disk Space)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Память в строке меню:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 3) {
                            ForEach(MenuBarDisplayMode.allCases) { mode in
                                let isSelected = viewModel.menuBarDisplayMode == mode
                                Button {
                                    withAnimation(.easeInOut(duration: 0.15)) {
                                        viewModel.setMenuBarDisplayMode(mode)
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        if let iconName = mode.iconName {
                                            Image(systemName: iconName)
                                                .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                                        }
                                        Text(mode.shortTitle)
                                            .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.06))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(isSelected ? Color.accentColor.opacity(0.4) : Color.white.opacity(0.06), lineWidth: 0.8)
                                    )
                                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                                }
                                .buttonStyle(.plain)
                                .help(mode.helpText)
                            }
                        }
                        .padding(3)
                        .background(Color.secondary.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    // Menu Bar Temperature Mode
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Температура в строке меню:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 3) {
                            ForEach(MenuBarThermalMode.allCases) { mode in
                                let isSelected = viewModel.menuBarThermalMode == mode
                                Button {
                                    withAnimation(.easeInOut(duration: 0.15)) {
                                        viewModel.setMenuBarThermalMode(mode)
                                    }
                                } label: {
                                    HStack(spacing: 3) {
                                        if let iconName = mode.iconName {
                                            Image(systemName: iconName)
                                                .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
                                        }
                                        Text(mode.shortTitle)
                                            .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.06))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(isSelected ? Color.accentColor.opacity(0.4) : Color.white.opacity(0.06), lineWidth: 0.8)
                                    )
                                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                                }
                                .buttonStyle(.plain)
                                .help(mode.helpText)
                            }
                        }
                        .padding(3)
                        .background(Color.secondary.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    // Notifications toggle
                    HStack {
                        Image(systemName: viewModel.notificationsEnabled ? "bell.badge" : "bell")
                            .font(.system(size: 11))
                            .foregroundStyle(viewModel.notificationsEnabled ? Color.accentColor : Color.secondary)

                        Text("Уведомления о месте и нагреве")
                            .font(.system(size: 11, weight: .medium))

                        Spacer()

                        Toggle("", isOn: Binding(
                            get: { viewModel.notificationsEnabled },
                            set: { _ in viewModel.toggleNotifications() }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                    }
                    .help("Уведомлять при свободном месте ≤15%/≤5% или температуре ≥82°C")

                    // Launch at login toggle
                    HStack {
                        Image(systemName: "power")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)

                        Text("Запускать при старте системы")
                            .font(.system(size: 11, weight: .medium))

                        Spacer()

                        Toggle("", isOn: Binding(
                            get: { viewModel.isLaunchAtLogin },
                            set: { _ in viewModel.toggleLaunchAtLogin() }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                    }

                    // Floating widget toggle
                    HStack {
                        Image(systemName: "macwindow.on.rectangle")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)

                        Text("Виджет на рабочем столе")
                            .font(.system(size: 11, weight: .medium))

                        Spacer()

                        Toggle("", isOn: Binding(
                            get: { viewModel.isDesktopWidgetVisible },
                            set: { _ in viewModel.toggleDesktopWidgetVisibility() }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                    }
                }
                .padding(12)
                .background(Color.secondary.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Divider()

            // Main Content: Scrollable Disk List
            ScrollView(.vertical, showsIndicators: true) {
                DiskListView(viewModel: viewModel)
                    .padding(14)
            }
            .frame(maxHeight: 380)

            Divider()

            // Footer
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    if let updated = viewModel.lastUpdated {
                        Text("Обновлено: \(updated.formatted(date: .omitted, time: .standard))")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }

                    Text("⌥ + клик по значку: переключение вида меню")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                Button("Завершить") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .frame(width: 340)
        .onAppear {
            viewModel.startObserving()
        }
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

    private var overallThermalColor: Color {
        switch viewModel.thermalMetrics.level {
        case .normal: return .green
        case .warm: return .orange
        case .hot: return .red
        }
    }
}
