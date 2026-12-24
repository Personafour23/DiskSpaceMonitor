import Foundation

/// Current state of the user's macOS Trash bin.
public enum TrashStatus: Sendable, Equatable {
    case unknown
    case empty
    case occupied(bytes: Int64)

    public var isEmpty: Bool {
        if case .empty = self { return true }
        return false
    }

    public var bytes: Int64? {
        if case let .occupied(bytes) = self { return bytes }
        return nil
    }
}

/// Computes the size of the user's Trash folder safely without blocking the main thread.
public final class TrashSizeService: Sendable {
    public static let shared = TrashSizeService()

    public init() {}

    /// Measures `~/.Trash` allocated size asynchronously.
    /// Returns `.unknown` if macOS privacy permissions (TCC) prevent reading the directory.
    public func fetchStatus() async -> TrashStatus {
        await Task.detached(priority: .utility) {
            let fileManager = FileManager.default
            let trashURL = fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)

            do {
                let topLevel = try fileManager.contentsOfDirectory(
                    at: trashURL,
                    includingPropertiesForKeys: nil,
                    options: []
                )
                if topLevel.isEmpty {
                    return .empty
                }
            } catch {
                // Likely EPERM / TCC Full Disk Access restriction; keep Empty Trash action enabled.
                return .unknown
            }

            let keys: Set<URLResourceKey> = [
                .isRegularFileKey,
                .totalFileAllocatedSizeKey,
                .fileAllocatedSizeKey,
                .fileSizeKey
            ]

            guard let enumerator = fileManager.enumerator(
                at: trashURL,
                includingPropertiesForKeys: Array(keys),
                options: [],
                errorHandler: { _, _ in true }
            ) else {
                return .unknown
            }

            var totalBytes: Int64 = 0
            var foundAnyItem = false

            while let itemURL = enumerator.nextObject() as? URL {
                foundAnyItem = true
                guard let values = try? itemURL.resourceValues(forKeys: keys) else { continue }
                guard values.isRegularFile == true else { continue }
                let size = values.totalFileAllocatedSize
                    ?? values.fileAllocatedSize
                    ?? values.fileSize
                    ?? 0
                totalBytes += Int64(max(0, size))
            }

            if !foundAnyItem {
                return .empty
            }
            return totalBytes > 0 ? .occupied(bytes: totalBytes) : .occupied(bytes: 0)
        }.value
    }
}
