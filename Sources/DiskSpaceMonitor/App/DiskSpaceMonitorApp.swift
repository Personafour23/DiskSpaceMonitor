import SwiftUI
import AppKit
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif
import WidgetKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onCycleDisplayModeRequested: (() -> Void)?
    var onLaunch: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Runs as a menu bar accessory (no Dock icon clutter)
        NSApp.setActivationPolicy(.accessory)

        // Allow notification banners while the menu bar app is active
        SystemNotificationManager.shared.configureDelegate()

        // Request WidgetKit system daemon to index and refresh widgets
        WidgetCenter.shared.reloadAllTimelines()

        onLaunch?()

        // Option-Click (⌥) on the status bar item cycles through display modes
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            if event.modifierFlags.contains(.option) {
                self?.onCycleDisplayModeRequested?()
            }
            return event
        }
    }
}

@main
struct DiskSpaceMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel: DiskMonitorViewModel

    init() {
        let vm = DiskMonitorViewModel()
        _viewModel = StateObject(wrappedValue: vm)
        DispatchQueue.main.async {
            DesktopWidgetWindowController.shared.configure(with: vm)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopupView(viewModel: viewModel)
                .onAppear {
                    setupWindowController()
                    viewModel.startObserving()
                }
                .onChange(of: viewModel.isDesktopWidgetVisible) { _, isVisible in
                    DesktopWidgetWindowController.shared.updateVisibility(isVisible)
                }
                .onChange(of: viewModel.isWidgetAlwaysOnTop) { _, isAlwaysOnTop in
                    DesktopWidgetWindowController.shared.updateWindowLevel(alwaysOnTop: isAlwaysOnTop)
                }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: menuBarIcon)

                if let titleText = viewModel.menuBarTitleText {
                    Text(titleText)
                        .font(.system(size: 12, weight: .medium))
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    private func setupWindowController() {
        DesktopWidgetWindowController.shared.configure(with: viewModel)
        appDelegate.onCycleDisplayModeRequested = {
            let all = MenuBarDisplayMode.allCases
            if let idx = all.firstIndex(of: viewModel.menuBarDisplayMode) {
                let nextIdx = (idx + 1) % all.count
                viewModel.setMenuBarDisplayMode(all[nextIdx])
            }
        }
    }

    private var menuBarIcon: String {
        guard let primary = viewModel.primaryVolume else {
            return "internaldrive"
        }

        switch primary.warningLevel {
        case .critical:
            return "exclamationmark.triangle.fill"
        case .warning:
            return "internaldrive.fill"
        case .normal:
            return "internaldrive"
        }
    }
}
