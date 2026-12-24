import AppKit
import SwiftUI
#if canImport(DiskMonitorCore)
import DiskMonitorCore
#endif

/// Custom NSPanel allowing key window interaction for embedded SwiftUI controls.
final class DesktopWidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Manages the desktop widget panel window on macOS.
@MainActor
public final class DesktopWidgetWindowController: NSObject, NSWindowDelegate {
    public static let shared = DesktopWidgetWindowController()

    private var panel: DesktopWidgetPanel?
    private weak var viewModel: DiskMonitorViewModel?

    private static let frameAutosaveName = "DiskSpaceMonitorDesktopWidgetFrame"

    public func configure(with viewModel: DiskMonitorViewModel) {
        self.viewModel = viewModel
        if viewModel.isDesktopWidgetVisible {
            showWidget()
        }
    }

    public func updateVisibility(_ isVisible: Bool) {
        if isVisible {
            showWidget()
        } else {
            hideWidget()
        }
    }

    public func updateWindowLevel(alwaysOnTop: Bool) {
        panel?.level = alwaysOnTop ? .floating : .normal
    }

    public func showWidget() {
        if panel == nil {
            createPanel()
        }
        guard let panel = panel else { return }

        panel.alphaValue = 0.0
        panel.orderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panel.animator().alphaValue = 1.0
        }
    }

    public func hideWidget() {
        guard let panel = panel else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                panel.orderOut(nil)
                self?.panel = nil
            }
        })
    }

    private func createPanel() {
        guard let viewModel = viewModel else { return }

        let widgetView = DesktopWidgetView(
            viewModel: viewModel,
            onClose: { [weak viewModel, weak self] in
                viewModel?.isDesktopWidgetVisible = false
                self?.hideWidget()
            },
            onTogglePin: { [weak viewModel, weak self] in
                viewModel?.toggleWidgetAlwaysOnTop()
                if let alwaysOnTop = viewModel?.isWidgetAlwaysOnTop {
                    self?.updateWindowLevel(alwaysOnTop: alwaysOnTop)
                }
            }
        )

        let hostingView = NSHostingView(rootView: widgetView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false

        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let defaultOrigin = NSPoint(
            x: screenFrame.maxX - 310,
            y: screenFrame.maxY - 250
        )

        let panel = DesktopWidgetPanel(
            contentRect: NSRect(origin: defaultOrigin, size: CGSize(width: 280, height: 220)),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.contentView = hostingView
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.level = viewModel.isWidgetAlwaysOnTop ? .floating : .normal
        panel.delegate = self

        // Position autosaving
        panel.setFrameAutosaveName(Self.frameAutosaveName)

        self.panel = panel
    }

    public func windowDidMove(_ notification: Notification) {
        panel?.saveFrame(usingName: Self.frameAutosaveName)
    }
}
