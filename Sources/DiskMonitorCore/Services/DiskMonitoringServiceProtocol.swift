import Foundation

/// Protocol defining the contract for retrieving and monitoring mounted disk volumes.
@MainActor
public protocol DiskMonitoringServiceProtocol: AnyObject, Sendable {
    /// Asynchronously fetches the current snapshot of mounted volumes.
    func fetchVolumes() async throws -> [DiskVolume]

    /// An asynchronous stream emitting updated lists of mounted volumes.
    var volumeUpdates: AsyncStream<[DiskVolume]> { get }

    /// Starts observing system volume events and periodic usage changes.
    func startMonitoring()

    /// Stops observing.
    func stopMonitoring()

    /// Attempts to safely unmount and eject a removable volume.
    func ejectVolume(at url: URL) throws
}
