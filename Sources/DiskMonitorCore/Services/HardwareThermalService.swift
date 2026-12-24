import Foundation
import IOKit

/// Service reading live CPU and GPU hardware thermal sensor metrics via AppleSMC.
public final class HardwareThermalService: @unchecked Sendable {
    public static let shared = HardwareThermalService()

    private struct SMCParamStruct {
        struct SMCVersion { var major: UInt8 = 0; var minor: UInt8 = 0; var build: UInt8 = 0; var reserved: UInt8 = 0; var release: UInt16 = 0 }
        struct SMCPLimitData { var version: UInt16 = 0; var length: UInt16 = 0; var cpuPLimit: UInt32 = 0; var gpuPLimit: UInt32 = 0; var memPLimit: UInt32 = 0 }
        struct SMCKeyInfoData { var dataSize: UInt32 = 0; var dataType: UInt32 = 0; var dataAttributes: UInt8 = 0 }

        var key: UInt32 = 0
        var vers = SMCVersion()
        var pLimitData = SMCPLimitData()
        var keyInfo = SMCKeyInfoData()
        var padding: UInt16 = 0
        var result: UInt8 = 0
        var status: UInt8 = 0
        var data8: UInt8 = 0
        var data32: UInt32 = 0
        var bytes: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8) = (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0)
    }

    private let cpuKeys = [
        // Apple Silicon (P-cores, E-cores, SoC)
        "Tp00", "Tp04", "Tp08", "Tp0C", "Tp0g", "Tp0j", "Tp0m", "Tp0p", "Tp0u", "Tp0y", "Tp1E", "Tp1I", "Tp1Q", "Tp1U", "Tp1g",
        // Intel Macs fallback
        "TC0P", "TC0D", "TC0E", "TC0F", "TC1C", "TC2C", "TC3C"
    ]

    private let gpuKeys = [
        // Apple Silicon GPU clusters
        "Tg08", "Tg0C", "Tg0O", "Tg0R", "Tg0U", "Tg0X", "Tg0a", "Tg0d", "Tg0g", "Tg0j", "Tg12", "Tg16", "Tg1I", "Tg1M", "Tg1Q", "Tg1U",
        // Intel Macs fallback
        "TG0P", "TG0D", "TG1D"
    ]

    private let cacheURL = URL(fileURLWithPath: "/tmp/com.rafael.DiskSpaceMonitor_thermal.json")

    private struct CachePayload: Codable {
        let cpu: Int?
        let gpu: Int?
        let timestamp: TimeInterval
    }

    private init() {}

    /// Reads the latest CPU and GPU temperatures in whole degrees Celsius.
    public func fetchMetrics() -> HardwareThermalMetrics {
        var conn: io_connect_t = 0
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        if service == 0 {
            return readCache() ?? .unavailable
        }
        let openRes = IOServiceOpen(service, mach_task_self_, 0, &conn)
        IOObjectRelease(service)
        if openRes != kIOReturnSuccess {
            return readCache() ?? .unavailable
        }
        defer { IOServiceClose(conn) }

        var cpuReadings: [Double] = []
        for key in cpuKeys {
            if let temp = readTemperature(key: key, conn: conn), temp >= 15.0 && temp <= 115.0 {
                cpuReadings.append(temp)
            }
        }

        var gpuReadings: [Double] = []
        for key in gpuKeys {
            if let temp = readTemperature(key: key, conn: conn), temp >= 15.0 && temp <= 115.0 {
                gpuReadings.append(temp)
            }
        }

        let cpuTemp: Int? = {
            guard !cpuReadings.isEmpty else { return nil }
            let avg = cpuReadings.reduce(0, +) / Double(cpuReadings.count)
            return Int(round(avg))
        }()

        let gpuTemp: Int? = {
            guard !gpuReadings.isEmpty else { return nil }
            let avg = gpuReadings.reduce(0, +) / Double(gpuReadings.count)
            return Int(round(avg))
        }()

        let metrics = HardwareThermalMetrics(cpuTemperature: cpuTemp, gpuTemperature: gpuTemp)
        if metrics.cpuTemperature != nil || metrics.gpuTemperature != nil {
            writeCache(metrics: metrics)
        } else if let cached = readCache() {
            return cached
        }

        return metrics
    }

    private func writeCache(metrics: HardwareThermalMetrics) {
        guard metrics.cpuTemperature != nil || metrics.gpuTemperature != nil else { return }
        let payload = CachePayload(
            cpu: metrics.cpuTemperature,
            gpu: metrics.gpuTemperature,
            timestamp: Date().timeIntervalSince1970
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }

    private func readCache() -> HardwareThermalMetrics? {
        guard let data = try? Data(contentsOf: cacheURL),
              let payload = try? JSONDecoder().decode(CachePayload.self, from: data) else {
            return nil
        }
        // Cache is valid for up to 10 minutes
        guard Date().timeIntervalSince1970 - payload.timestamp < 600 else { return nil }
        return HardwareThermalMetrics(cpuTemperature: payload.cpu, gpuTemperature: payload.gpu)
    }

    private func readTemperature(key: String, conn: io_connect_t) -> Double? {
        var inData = SMCParamStruct()
        var outData = SMCParamStruct()
        inData.key = stringToFourCharCode(key)
        inData.data8 = 9 // kSMCGetKeyInfo

        let infoRes = callSMC(conn: conn, input: &inData, output: &outData)
        guard infoRes == kIOReturnSuccess && outData.result == 0 else { return nil }

        let dataType = fourCharCodeToString(outData.keyInfo.dataType)
        let size = outData.keyInfo.dataSize
        guard size > 0 else { return nil }

        inData.keyInfo.dataSize = size
        inData.data8 = 5 // kSMCReadKey

        let readRes = callSMC(conn: conn, input: &inData, output: &outData)
        guard readRes == kIOReturnSuccess && outData.result == 0 else { return nil }

        let b = outData.bytes

        if dataType == "flt " && size == 4 {
            var f: Float = 0
            var byteArr = [b.0, b.1, b.2, b.3]
            memcpy(&f, &byteArr, 4)
            return Double(f)
        } else if dataType == "sp78" && size == 2 {
            let raw = Int16(Int16(b.0) << 8 | Int16(b.1))
            return Double(raw) / 256.0
        } else if dataType == "fpe2" && size == 2 {
            let raw = (UInt16(b.0) << 8) | UInt16(b.1)
            return Double(raw) / 4.0
        }

        return nil
    }

    private func callSMC(conn: io_connect_t, input: inout SMCParamStruct, output: inout SMCParamStruct) -> kern_return_t {
        let inputSize = MemoryLayout<SMCParamStruct>.stride
        var outputSize = MemoryLayout<SMCParamStruct>.stride
        return IOConnectCallStructMethod(conn, 2, &input, inputSize, &output, &outputSize)
    }

    private func stringToFourCharCode(_ str: String) -> UInt32 {
        return str.utf8.reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private func fourCharCodeToString(_ code: UInt32) -> String {
        let bytes: [UInt8] = [
            UInt8((code >> 24) & 0xff),
            UInt8((code >> 16) & 0xff),
            UInt8((code >> 8) & 0xff),
            UInt8(code & 0xff)
        ]
        return String(bytes: bytes, encoding: .ascii) ?? "????"
    }
}
