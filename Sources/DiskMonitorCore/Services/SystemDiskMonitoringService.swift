import Foundation
import AppKit

/// Production implementation of DiskMonitoringServiceProtocol using macOS system APIs.
@MainActor
public final class SystemDiskMonitoringService: DiskMonitoringServiceProtocol {
    public static let shared = SystemDiskMonitoringService()

    private let pollingInterval: TimeInterval
    private var continuations: [UUID: AsyncStream<[DiskVolume]>.Continuation] = [:]
    private var notificationObservers: [NSObjectProtocol] = []
    private var pollingTask: Task<Void, Never>?
    private var isMonitoringActive = false

    /// Keys queried for each mounted volume.
    private static let requestedResourceKeys: [URLResourceKey] = [
        .volumeNameKey,
        .volumeTotalCapacityKey,
        .volumeAvailableCapacityKey,
        .volumeAvailableCapacityForImportantUsageKey,
        .volumeIsRemovableKey,
        .volumeIsInternalKey,
        .volumeIsEjectableKey,
        .volumeIsReadOnlyKey,
        .volumeLocalizedFormatDescriptionKey,
        .volumeUUIDStringKey
    ]

    public init(pollingInterval: TimeInterval = 10.0) {
        self.pollingInterval = pollingInterval
    }

    deinit {
        // Notification observers and polling tasks are cleaned up when monitoring is stopped
    }

    // MARK: - DiskMonitoringServiceProtocol

    public func fetchVolumes() async throws -> [DiskVolume] {
        let fileManager = FileManager.default
        let options: FileManager.VolumeEnumerationOptions = [.skipHiddenVolumes]

        guard let mountedURLs = fileManager.mountedVolumeURLs(
            includingResourceValuesForKeys: Self.requestedResourceKeys,
            options: options
        ) else {
            return []
        }

        var results: [DiskVolume] = []

        for url in mountedURLs {
            guard let values = try? url.resourceValues(forKeys: Set(Self.requestedResourceKeys)) else {
                continue
            }

            let total = Int64(values.volumeTotalCapacity ?? 0)
            // Ignore zero-sized synthetic volumes
            guard total > 0 else { continue }

            let name = values.volumeName ?? url.lastPathComponent
            let available = Int64(values.volumeAvailableCapacity ?? 0)
            let importantUsage = Int64(values.volumeAvailableCapacityForImportantUsage ?? 0)

            let isInternal = values.volumeIsInternal ?? false
            let isRemovable = values.volumeIsRemovable ?? false
            let isEjectable = values.volumeIsEjectable ?? false
            let isReadOnly = values.volumeIsReadOnly ?? false
            let format = values.volumeLocalizedFormatDescription ?? "Unknown"
            let uuid = values.volumeUUIDString ?? url.path

            let type = resolveVolumeType(
                url: url,
                isInternal: isInternal,
                isRemovable: isRemovable,
                isReadOnly: isReadOnly,
                format: format
            )

            let capacity = VolumeCapacity(
                totalBytes: total,
                availableBytes: available,
                importantUsageAvailableBytes: importantUsage
            )

            let volume = DiskVolume(
                id: uuid,
                name: name,
                mountURL: url,
                fileSystemType: format,
                volumeType: type,
                isInternal: isInternal,
                isRemovable: isRemovable,
                isEjectable: isEjectable,
                isReadOnly: isReadOnly,
                capacity: capacity
            )

            results.append(volume)
        }

        return sortVolumes(results)
    }

    public var volumeUpdates: AsyncStream<[DiskVolume]> {
        AsyncStream { [weak self] continuation in
            guard let self = self else {
                continuation.finish()
                return
            }

            let id = UUID()
            self.continuations[id] = continuation
            let shouldStart = !self.isMonitoringActive

            continuation.onTermination = { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.continuations.removeValue(forKey: id)
                }
            }

            if shouldStart {
                self.startMonitoring()
            }

            // Yield initial snapshot immediately
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if let initial = try? await self.fetchVolumes() {
                    continuation.yield(initial)
                }
            }
        }
    }

    public func startMonitoring() {
        guard !isMonitoringActive else { return }
        isMonitoringActive = true

        setupWorkspaceNotifications()
        startPollingTask()
    }

    public func stopMonitoring() {
        guard isMonitoringActive else { return }
        isMonitoringActive = false

        for observer in notificationObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        notificationObservers.removeAll()

        pollingTask?.cancel()
        pollingTask = nil
    }

    public func ejectVolume(at url: URL) throws {
        try NSWorkspace.shared.unmountAndEjectDevice(at: url)
        Task { @MainActor [weak self] in
            await self?.broadcastCurrentVolumes()
        }
    }

    // MARK: - Private Helpers

    private func setupWorkspaceNotifications() {
        let center = NSWorkspace.shared.notificationCenter

        let mountObserver = center.addObserver(
            forName: NSWorkspace.didMountNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.broadcastCurrentVolumes()
            }
        }

        let unmountObserver = center.addObserver(
            forName: NSWorkspace.didUnmountNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.broadcastCurrentVolumes()
            }
        }

        let renameObserver = center.addObserver(
            forName: NSWorkspace.didRenameVolumeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.broadcastCurrentVolumes()
            }
        }

        notificationObservers = [mountObserver, unmountObserver, renameObserver]
    }

    private func startPollingTask() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self, pollingInterval] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(pollingInterval * 1_000_000_000))
                if Task.isCancelled { break }
                await self?.broadcastCurrentVolumes()
            }
        }
    }

    private func broadcastCurrentVolumes() async {
        guard let volumes = try? await fetchVolumes() else { return }
        for continuation in continuations.values {
            continuation.yield(volumes)
        }
    }

    private func resolveVolumeType(
        url: URL,
        isInternal: Bool,
        isRemovable: Bool,
        isReadOnly: Bool,
        format: String
    ) -> VolumeType {
        if url.path == "/" {
            return .internalSystem
        }
        if url.path.hasPrefix("/Volumes/") && isReadOnly && format.contains("Disk Image") {
            return .diskImage
        }
        if isRemovable {
            return .removableDisk
        }
        if !isInternal {
            return .externalDrive
        }
        return .internalData
    }

    private func sortVolumes(_ volumes: [DiskVolume]) -> [DiskVolume] {
        volumes.sorted { a, b in
            // Boot volume always comes first
            if a.isRootVolume != b.isRootVolume {
                return a.isRootVolume
            }
            // Internal drives come before external
            if a.isInternal != b.isInternal {
                return a.isInternal
            }
            // Removable drives come after standard external drives
            if a.isRemovable != b.isRemovable {
                return !a.isRemovable
            }
            // Alphabetical by name
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }
}
