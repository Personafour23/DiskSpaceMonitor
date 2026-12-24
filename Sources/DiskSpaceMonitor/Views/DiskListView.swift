import SwiftUI
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// View rendering grouped lists of internal and external volumes.
public struct DiskListView: View {
    @ObservedObject public var viewModel: DiskMonitorViewModel

    public init(viewModel: DiskMonitorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let error = viewModel.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(Color.red)
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(.primary)
                }
                .padding(8)
                .background(Color.red.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            if viewModel.isLoading && viewModel.volumes.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Чтение данных о дисках...")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.vertical, 20)
            } else if viewModel.volumes.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "internaldrive")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                    Text("Диски не обнаружены")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } else {
                // Internal Volumes Section
                if !viewModel.internalVolumes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Внутренние диски", count: viewModel.internalVolumes.count)

                        ForEach(viewModel.internalVolumes) { volume in
                            VolumeRowView(
                                volume: volume,
                                onOpen: {
                                    viewModel.open(volume: volume)
                                }
                            )
                            if volume.id != viewModel.internalVolumes.last?.id {
                                Divider()
                            }
                        }
                    }
                }

                // External Volumes Section
                if !viewModel.externalVolumes.isEmpty {
                    if !viewModel.internalVolumes.isEmpty {
                        Divider()
                            .padding(.vertical, 2)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            SectionHeader(title: "Внешние и подключенные диски", count: viewModel.externalVolumes.count)

                            if viewModel.ejectableExternalVolumes.count >= 2 {
                                Button {
                                    viewModel.ejectAllExternalVolumes()
                                } label: {
                                    HStack(spacing: 3) {
                                        Image(systemName: "eject.fill")
                                            .font(.system(size: 8.5, weight: .semibold))
                                        Text("Извлечь все")
                                            .font(.system(size: 10, weight: .medium))
                                    }
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(Color.secondary.opacity(0.12))
                                    .foregroundStyle(.secondary)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .help("Безопасно извлечь все подключенные внешние диски")
                            }
                        }

                        ForEach(viewModel.externalVolumes) { volume in
                            VolumeRowView(
                                volume: volume,
                                onEject: {
                                    viewModel.eject(volume: volume)
                                },
                                onOpen: {
                                    viewModel.open(volume: volume)
                                }
                            )
                            if volume.id != viewModel.externalVolumes.last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct SectionHeader: View {
    let title: String
    let count: Int

    var body: some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(count)")
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Color.secondary.opacity(0.12))
                .clipShape(Capsule())
                .foregroundStyle(.secondary)
        }
    }
}
