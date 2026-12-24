import Foundation
import DiskMonitorCore

@MainActor
public final class MockDiskMonitoringService: DiskMonitoringServiceProtocol {
    public var mockVolumes: [DiskVolume] = []
    public var shouldFailFetch = false
    public var shouldFailEject = false
    public var ejectedUrls: [URL] = []

    private var continuation: AsyncStream<[DiskVolume]>.Continuation?

    public init(volumes: [DiskVolume] = []) {
        self.mockVolumes = volumes
    }

    public func fetchVolumes() async throws -> [DiskVolume] {
        if shouldFailFetch {
            throw NSError(domain: "MockError", code: 1, userInfo: [NSLocalizedDescriptionKey: "Simulated fetch failure"])
        }
        return mockVolumes
    }

    public var volumeUpdates: AsyncStream<[DiskVolume]> {
        AsyncStream { continuation in
            self.continuation = continuation
            continuation.yield(self.mockVolumes)
        }
    }

    public func startMonitoring() {}
    public func stopMonitoring() {
        continuation?.finish()
    }

    public func ejectVolume(at url: URL) throws {
        if shouldFailEject {
            throw NSError(domain: "MockError", code: 2, userInfo: [NSLocalizedDescriptionKey: "Simulated eject failure"])
        }
        ejectedUrls.append(url)
        mockVolumes.removeAll { $0.mountURL == url }
        continuation?.yield(mockVolumes)
    }

    public func simulateUpdate(volumes: [DiskVolume]) {
        self.mockVolumes = volumes
        continuation?.yield(volumes)
    }
}
