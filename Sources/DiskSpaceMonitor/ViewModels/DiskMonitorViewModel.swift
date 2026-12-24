import Foundation
import SwiftUI
import Combine
import AppKit
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Display style options for the macOS Menu Bar Extra icon and text.
public enum MenuBarDisplayMode: String, CaseIterable, Identifiable, Codable {
    case iconOnly = "Только иконка"
    case freeSpaceGB = "Свободно (ГБ)"
    case percentage = "В процентах (%)"

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .iconOnly: return "Без всего"
        case .freeSpaceGB: return "В ГБ"
        case .percentage: return "В %"
        }
    }

    public var iconName: String? {
        switch self {
        case .iconOnly: return "circle.slash"
        case .freeSpaceGB: return "internaldrive"
        case .percentage: return nil
        }
    }

    public var helpText: String {
        switch self {
        case .iconOnly: return "Показывать только иконку в строке меню"
        case .freeSpaceGB: return "Показывать свободное место в ГБ (напр. 465 ГБ)"
        case .percentage: return "Показывать свободное место в процентах (напр. 47%)"
        }
    }
}

/// Display style options for hardware thermal metrics (CPU and GPU) in the macOS Menu Bar.
public enum MenuBarThermalMode: String, CaseIterable, Identifiable, Codable {
    case off = "Выкл"
    case cpu = "CPU"
    case gpu = "GPU"
    case cpuAndGpu = "CPU + GPU"

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .off: return "Выкл"
        case .cpu: return "CPU"
        case .gpu: return "GPU"
        case .cpuAndGpu: return "CPU+GPU"
        }
    }

    public var iconName: String? {
        switch self {
        case .off: return "circle.slash"
        case .cpu: return "cpu"
        case .gpu: return "display"
        case .cpuAndGpu: return "flame"
        }
    }

    public var helpText: String {
        switch self {
        case .off: return "Не отображать температуру в строке меню"
        case .cpu: return "Показывать температуру процессора (CPU) в строке меню"
        case .gpu: return "Показывать температуру видеочипа (GPU) в строке меню"
        case .cpuAndGpu: return "Показывать температуру CPU и GPU в строке меню"
        }
    }
}

/// View model orchestrating disk monitoring data, thermal sensors, and system actions for the UI.
@MainActor
public final class DiskMonitorViewModel: ObservableObject {
    private static let displayModeKey = "menuBarDisplayMode"
    private static let thermalModeKey = "menuBarThermalMode"
    private static let notificationsEnabledKey = "notificationsEnabled"
    private static let showDesktopWidgetKey = "isDesktopWidgetVisible"
    private static let widgetAlwaysOnTopKey = "isWidgetAlwaysOnTop"

    @Published public private(set) var volumes: [DiskVolume] = []
    @Published public private(set) var thermalMetrics: HardwareThermalMetrics = .unavailable
    @Published public private(set) var trashStatus: TrashStatus = .unknown
    @Published public private(set) var isLoading: Bool = false
    @Published public private(set) var lastUpdated: Date?
    @Published public var isSettingsVisible: Bool = false
    @Published public var errorMessage: String?
    @Published public var statusNotice: String?

    /// Whether macOS banner notifications for low space and overheating are enabled.
    @Published public var notificationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: Self.notificationsEnabledKey)
        }
    }

    /// Mode controlling what is displayed next to the disk icon in the menu bar.
    @Published public var menuBarDisplayMode: MenuBarDisplayMode {
        didSet {
            UserDefaults.standard.set(menuBarDisplayMode.rawValue, forKey: Self.displayModeKey)
        }
    }

    /// Mode controlling whether CPU / GPU temperatures are displayed in the menu bar.
    @Published public var menuBarThermalMode: MenuBarThermalMode {
        didSet {
            UserDefaults.standard.set(menuBarThermalMode.rawValue, forKey: Self.thermalModeKey)
        }
    }

    /// Whether the desktop widget window is visible.
    @Published public var isDesktopWidgetVisible: Bool {
        didSet {
            UserDefaults.standard.set(isDesktopWidgetVisible, forKey: Self.showDesktopWidgetKey)
        }
    }

    /// Whether the desktop widget floats on top of other windows.
    @Published public var isWidgetAlwaysOnTop: Bool {
        didSet {
            UserDefaults.standard.set(isWidgetAlwaysOnTop, forKey: Self.widgetAlwaysOnTopKey)
        }
    }

    /// Whether the app is registered to launch at user login.
    @Published public var isLaunchAtLogin: Bool = false

    private let service: DiskMonitoringServiceProtocol
    private let thermalService: HardwareThermalService
    private let trashService: TrashSizeService
    private let notificationManager: SystemNotificationManager
    private let launchAtLoginManager: LaunchAtLoginManager
    private var updatesTask: Task<Void, Never>?
    private var thermalTask: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    public init(
        service: DiskMonitoringServiceProtocol? = nil,
        thermalService: HardwareThermalService = .shared,
        trashService: TrashSizeService = .shared,
        notificationManager: SystemNotificationManager = .shared,
        launchAtLoginManager: LaunchAtLoginManager = .shared
    ) {
        self.service = service ?? SystemDiskMonitoringService.shared
        self.thermalService = thermalService
        self.trashService = trashService
        self.notificationManager = notificationManager
        self.launchAtLoginManager = launchAtLoginManager

        // Read persisted preferences
        if let savedMode = UserDefaults.standard.string(forKey: Self.displayModeKey),
           let mode = MenuBarDisplayMode(rawValue: savedMode) {
            self.menuBarDisplayMode = mode
        } else {
            self.menuBarDisplayMode = .freeSpaceGB
        }

        if let savedThermal = UserDefaults.standard.string(forKey: Self.thermalModeKey),
           let thermalMode = MenuBarThermalMode(rawValue: savedThermal) {
            self.menuBarThermalMode = thermalMode
        } else {
            self.menuBarThermalMode = .off
        }

        self.notificationsEnabled = UserDefaults.standard.bool(forKey: Self.notificationsEnabledKey)
        self.isDesktopWidgetVisible = UserDefaults.standard.bool(forKey: Self.showDesktopWidgetKey)
        self.isWidgetAlwaysOnTop = UserDefaults.standard.bool(forKey: Self.widgetAlwaysOnTopKey)
        self.isLaunchAtLogin = launchAtLoginManager.isEnabled

        // Start background tasks and observation immediately
        startObserving()
    }

    deinit {
        updatesTask?.cancel()
        thermalTask?.cancel()
        if let wakeObserver = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
    }

    // MARK: - Computed Properties

    /// The boot / primary macOS root volume.
    public var primaryVolume: DiskVolume? {
        volumes.first { $0.isRootVolume } ?? volumes.first
    }

    /// Volumes located on internal storage.
    public var internalVolumes: [DiskVolume] {
        volumes.filter { $0.isInternal }
    }

    /// Volumes on external or removable drives / disk images.
    public var externalVolumes: [DiskVolume] {
        volumes.filter { !$0.isInternal }
    }

    /// External or removable non-root volumes that can be safely ejected.
    public var ejectableExternalVolumes: [DiskVolume] {
        externalVolumes.filter { ($0.isEjectable || $0.isRemovable) && !$0.isRootVolume }
    }

    /// Whether the Trash bin is verified to be empty.
    public var isTrashEmpty: Bool {
        trashStatus.isEmpty
    }

    /// Label for the Empty Trash button in the menu bar popover.
    public var trashButtonTitle: String {
        switch trashStatus {
        case .empty:
            return "Корзина пуста"
        case .occupied(let bytes) where bytes > 0:
            return "Корзина • \(DiskSpaceFormatter.shared.string(fromByteCount: bytes))"
        default:
            return "Очистить корзину"
        }
    }

    /// Compact label for the Empty Trash button in the floating desktop widget.
    public var compactTrashButtonTitle: String {
        switch trashStatus {
        case .empty:
            return "Пусто"
        case .occupied(let bytes) where bytes > 0:
            return "Корзина • \(DiskSpaceFormatter.shared.string(fromByteCount: bytes))"
        default:
            return "Корзина"
        }
    }

    /// Tooltip explaining the Trash button status.
    public var trashHelpText: String {
        switch trashStatus {
        case .empty:
            return "Корзина macOS уже пуста"
        case .occupied(let bytes) where bytes > 0:
            return "Очистить корзину (освободится ~\(DiskSpaceFormatter.shared.string(fromByteCount: bytes)))"
        case .occupied:
            return "В корзине есть пустые папки — нажмите для очистки"
        case .unknown:
            return "Очистить корзину macOS (размер недоступен без доступа к диску)"
        }
    }

    /// Total storage capacity across all mounted volumes.
    public var totalCapacityBytes: Int64 {
        volumes.reduce(0) { $0 + $1.capacity.totalBytes }
    }

    /// Total free storage across all mounted volumes.
    public var totalAvailableBytes: Int64 {
        volumes.reduce(0) { $0 + $1.capacity.effectiveAvailableBytes }
    }

    /// Formatted status bar text according to the selected display mode and thermal mode.
    public var menuBarTitleText: String? {
        let formatter = DiskSpaceFormatter.shared

        let diskText: String? = {
            switch menuBarDisplayMode {
            case .iconOnly:
                return nil
            case .freeSpaceGB:
                guard let primary = primaryVolume else {
                    return totalCapacityBytes > 0 ? formatter.string(fromByteCount: totalAvailableBytes) : nil
                }
                return formatter.string(fromByteCount: primary.capacity.effectiveAvailableBytes)
            case .percentage:
                guard let primary = primaryVolume else {
                    guard totalCapacityBytes > 0 else { return nil }
                    let pct = (Double(totalAvailableBytes) / Double(totalCapacityBytes)) * 100.0
                    return "\(Int(round(pct)))%"
                }
                let pct = primary.capacity.availablePercentage * 100.0
                return "\(Int(round(pct)))%"
            }
        }()

        let thermalText: String? = {
            switch menuBarThermalMode {
            case .off:
                return nil
            case .cpu:
                if let cpu = thermalMetrics.cpuTemperature {
                    return "CPU \(cpu)°C"
                } else {
                    return "CPU —"
                }
            case .gpu:
                if let gpu = thermalMetrics.gpuTemperature {
                    return "GPU \(gpu)°C"
                } else {
                    return "GPU —"
                }
            case .cpuAndGpu:
                let cpuStr = thermalMetrics.cpuTemperature.map { "\($0)°" } ?? "—"
                let gpuStr = thermalMetrics.gpuTemperature.map { "\($0)°" } ?? "—"
                return "C:\(cpuStr) G:\(gpuStr)"
            }
        }()

        switch (diskText, thermalText) {
        case (nil, nil):
            return nil
        case let (disk?, nil):
            return disk
        case let (nil, thermal?):
            return thermal
        case let (disk?, thermal?):
            return "\(disk)  \(thermal)"
        }
    }

    // MARK: - Intent Methods

    /// Cycles through menu bar display modes or sets one directly.
    public func setMenuBarDisplayMode(_ mode: MenuBarDisplayMode) {
        withAnimation(.easeInOut(duration: 0.2)) {
            menuBarDisplayMode = mode
        }
    }

    /// Sets the menu bar temperature display mode.
    public func setMenuBarThermalMode(_ mode: MenuBarThermalMode) {
        withAnimation(.easeInOut(duration: 0.2)) {
            menuBarThermalMode = mode
        }
    }

    /// Toggles the visibility of the desktop widget.
    public func toggleDesktopWidgetVisibility() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            isDesktopWidgetVisible.toggle()
        }
    }

    /// Toggles whether the desktop widget floats above all windows.
    public func toggleWidgetAlwaysOnTop() {
        isWidgetAlwaysOnTop.toggle()
    }

    /// Toggles launch at login item registration.
    public func toggleLaunchAtLogin() {
        launchAtLoginManager.toggle()
        isLaunchAtLogin = launchAtLoginManager.isEnabled
    }

    /// Enables or disables system notifications for low disk space and overheating.
    public func toggleNotifications() {
        if notificationsEnabled {
            notificationsEnabled = false
            notificationManager.resetState()
            statusNotice = "Уведомления отключены"
            return
        }

        Task { [weak self] in
            guard let self = self else { return }
            let granted = await self.notificationManager.requestAuthorization()
            if granted {
                self.notificationsEnabled = true
                self.errorMessage = nil
                self.statusNotice = "Уведомления включены (≤15%, ≤5%, ≥82°C)"
                self.notificationManager.resetState()
                self.notificationManager.checkVolumes(self.volumes)
                self.notificationManager.checkThermal(self.thermalMetrics)
            } else {
                self.notificationsEnabled = false
                self.errorMessage = "Нет разрешения на уведомления. Включите их в «Системные настройки → Уведомления»."
            }
        }
    }

    /// Starts observing live volume updates and periodic thermal sensors.
    public func startObserving() {
        launchAtLoginManager.checkStatus()
        isLaunchAtLogin = launchAtLoginManager.isEnabled

        // Initial snapshot fetch so values are ready immediately
        Task { [weak self] in
            await self?.refresh()
        }

        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                guard let self = self else { return }
                for await newVolumes in self.service.volumeUpdates {
                    guard !Task.isCancelled else { break }
                    self.volumes = newVolumes
                    self.lastUpdated = Date()
                    self.isLoading = false
                    if self.notificationsEnabled {
                        self.notificationManager.checkVolumes(newVolumes)
                    }
                    await self.refreshTrashStatus()
                }
            }
        }

        if thermalTask == nil {
            thermalTask = Task { [weak self] in
                while !Task.isCancelled {
                    guard let self = self else { break }
                    let metrics = self.thermalService.fetchMetrics()
                    self.thermalMetrics = metrics
                    if self.notificationsEnabled {
                        self.notificationManager.checkThermal(metrics)
                    }
                    try? await Task.sleep(nanoseconds: 3_000_000_000) // 3 seconds
                }
            }
        }

        if wakeObserver == nil {
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.refresh()
                }
            }
        }
    }

    /// Stops observing updates.
    public func stopObserving() {
        updatesTask?.cancel()
        updatesTask = nil
        thermalTask?.cancel()
        thermalTask = nil
        if let wakeObserver = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
    }

    /// Forces a manual snapshot reload of volumes, trash size, and thermal readings.
    public func refresh() async {
        isLoading = true
        errorMessage = nil
        statusNotice = nil
        do {
            let fetched = try await service.fetchVolumes()
            self.volumes = fetched
            self.thermalMetrics = self.thermalService.fetchMetrics()
            self.lastUpdated = Date()
            await refreshTrashStatus()
            if notificationsEnabled {
                notificationManager.checkVolumes(fetched)
                notificationManager.checkThermal(thermalMetrics)
            }
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        } catch {
            self.errorMessage = "Не удалось обновить: \(error.localizedDescription)"
        }
        isLoading = false
    }

    /// Recomputes Trash bin size off the main thread.
    public func refreshTrashStatus() async {
        let status = await trashService.fetchStatus()
        self.trashStatus = status
    }

    /// Opens the given volume's mount point in Finder.
    public func open(volume: DiskVolume) {
        NSWorkspace.shared.open(volume.mountURL)
    }

    /// Safely unmounts and ejects an external volume.
    public func eject(volume: DiskVolume) {
        guard volume.isEjectable || volume.isRemovable else { return }
        do {
            try service.ejectVolume(at: volume.mountURL)
            withAnimation {
                volumes.removeAll { $0.id == volume.id }
            }
            statusNotice = "Том «\(volume.name)» успешно извлечен"
        } catch {
            errorMessage = "Не удалось извлечь «\(volume.name)»: \(error.localizedDescription)"
        }
    }

    /// Safely unmounts and ejects all ejectable external volumes.
    public func ejectAllExternalVolumes() {
        let targets = ejectableExternalVolumes
        guard !targets.isEmpty else { return }

        var ejectedIds: Set<String> = []
        var failedNames: [String] = []

        for volume in targets {
            do {
                try service.ejectVolume(at: volume.mountURL)
                ejectedIds.insert(volume.id)
            } catch {
                failedNames.append(volume.name)
            }
        }

        if !ejectedIds.isEmpty {
            withAnimation {
                volumes.removeAll { ejectedIds.contains($0.id) }
            }
        }

        if failedNames.isEmpty {
            statusNotice = "Извлечено дисков: \(ejectedIds.count)"
        } else {
            let joined = failedNames.joined(separator: ", ")
            if !ejectedIds.isEmpty {
                statusNotice = "Извлечено дисков: \(ejectedIds.count)"
            }
            errorMessage = "Не удалось извлечь: \(joined)"
        }
    }

    /// Quick Action: Empties macOS Trash bin.
    public func emptyTrash() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let script = NSAppleScript(source: "tell application \"Finder\" to empty trash")
            var errorInfo: NSDictionary?
            script?.executeAndReturnError(&errorInfo)

            Task { @MainActor [weak self] in
                if let errorInfo = errorInfo {
                    self?.errorMessage = "Не удалось очистить Корзину: \(errorInfo[NSAppleScript.errorMessage] ?? "")"
                } else {
                    self?.statusNotice = "Корзина очищена"
                    await self?.refresh()
                }
            }
        }
    }

    /// Quick Action: Opens macOS System Settings -> Storage.
    public func openStorageSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.Storage") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Quick Action: Opens Finder at Macintosh HD or root volume.
    public func openFinderAtRoot() {
        if let root = primaryVolume {
            NSWorkspace.shared.open(root.mountURL)
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/"))
        }
    }

    /// Quick Action: Opens Disk Utility app.
    public func openDiskUtility() {
        let path = "/System/Applications/Utilities/Disk Utility.app"
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }
}
