import SwiftUI
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// Reusable bar visualization displaying used, purgeable, and available storage proportions.
public struct StorageBarView: View {
    public let capacity: VolumeCapacity
    public let warningLevel: DiskWarningLevel
    public var height: CGFloat = 8

    public init(capacity: VolumeCapacity, warningLevel: DiskWarningLevel, height: CGFloat = 8) {
        self.capacity = capacity
        self.warningLevel = warningLevel
        self.height = height
    }

    private var usedColor: Color {
        switch warningLevel {
        case .normal:
            return Color.accentColor
        case .warning:
            return Color.orange
        case .critical:
            return Color.red
        }
    }

    private var purgeableColor: Color {
        Color.accentColor.opacity(0.35)
    }

    private var trackColor: Color {
        Color(nsColor: .separatorColor).opacity(0.3)
    }

    public var body: some View {
        GeometryReader { geometry in
            let totalWidth = geometry.size.width
            let usedWidth = totalWidth * CGFloat(capacity.usedPercentage)
            let purgeableWidth = totalWidth * CGFloat(capacity.purgeablePercentage)

            ZStack(alignment: .leading) {
                // Background track (Free space)
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(trackColor)
                    .frame(width: totalWidth, height: height)

                // Purgeable space (stacked after used)
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(purgeableColor)
                    .frame(width: min(totalWidth, usedWidth + purgeableWidth), height: height)

                // Used space
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(usedColor)
                    .frame(width: min(totalWidth, usedWidth), height: height)
            }
        }
        .frame(height: height)
    }
}
