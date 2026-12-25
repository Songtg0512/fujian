import AppKit
import FuJianCore
import SwiftUI

@MainActor
final class StatusPopoverController: NSObject {
    private var panel: NSPanel?
    private var host: NSHostingView<StatusPopoverView>?
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var localKeyMonitor: Any?
    private weak var statusButton: NSStatusBarButton?

    var isShown: Bool {
        panel?.isVisible == true
    }

    func toggle(
        relativeTo button: NSStatusBarButton,
        store: NoteStore,
        preferences: AppPreferences,
        seamState: SeamState,
        updateManager: UpdateManager,
        onNewNote: @escaping () -> Void,
        onToggleBoard: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onRevealStorage: @escaping () -> Void,
        onResetPosition: @escaping () -> Void,
        onPreviewPeekStyle: @escaping () -> Void = {},
        onPreviewDueAlert: @escaping () -> Void = {},
        onCheckUpdates: @escaping () -> Void = {},
        onOpenUpdateAlert: @escaping () -> Void = {},
        onShowAbout: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        if isShown {
            close(animated: true)
            return
        }

        statusButton = button
        button.highlight(true)

        let root = StatusPopoverView(
            store: store,
            preferences: preferences,
            seamState: seamState,
            updateManager: updateManager,
            onNewNote: { [weak self] in
                self?.close(animated: false)
                onNewNote()
            },
            onToggleBoard: { [weak self] in
                self?.close(animated: false)
                onToggleBoard()
            },
            onOpenSettings: { [weak self] in
                self?.close(animated: false)
                onOpenSettings()
            },
            onRevealStorage: { [weak self] in
                self?.close(animated: false)
                onRevealStorage()
            },
            onResetPosition: {
                onResetPosition()
            },
            onPreviewPeekStyle: {
                onPreviewPeekStyle()
            },
            onPreviewDueAlert: {
                onPreviewDueAlert()
            },
            onCheckUpdates: { [weak self] in
                self?.close(animated: false)
                onCheckUpdates()
            },
            onOpenUpdateAlert: { [weak self] in
                self?.close(animated: false)
                onOpenUpdateAlert()
            },
            onShowAbout: { [weak self] in
                self?.close(animated: false)
                onShowAbout()
            },
            onQuit: { [weak self] in
                self?.close(animated: false)
                onQuit()
            }
        )

        let hosting = FirstMouseHostingView(rootView: root)
        let fitting = hosting.fittingSize
        let size = CGSize(
            width: Layout.statusPopoverSize.width,
            height: max(360, fitting.height > 20 ? fitting.height : Layout.statusPopoverSize.height)
        )
        let destination = anchorFrame(for: size, relativeTo: button)
        var start = destination
        start.origin.y += 8

        let popPanel = PanelFactory.make(frame: start, keyable: true)
        popPanel.level = .popUpMenu
        popPanel.hasShadow = true
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        popPanel.contentView = hosting
        popPanel.alphaValue = 0
        popPanel.orderFrontRegardless()

        self.panel = popPanel
        self.host = hosting
        installDismissMonitors()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
            popPanel.animator().setFrame(destination, display: true)
            popPanel.animator().alphaValue = 1
        }
    }

    func close(animated: Bool) {
        removeDismissMonitors()
        statusButton?.highlight(false)
        guard let popPanel = panel else { return }
        panel = nil
        host = nil
        popPanel.ignoresMouseEvents = true

        if animated {
            var target = popPanel.frame
            target.origin.y += 6
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                popPanel.animator().setFrame(target, display: true)
                popPanel.animator().alphaValue = 0
            } completionHandler: {
                popPanel.orderOut(nil)
                popPanel.alphaValue = 1
            }
        } else {
            popPanel.orderOut(nil)
        }
    }

    private func anchorFrame(for size: CGSize, relativeTo button: NSStatusBarButton) -> CGRect {
        let buttonWindowFrame = button.window?.frame ?? NSRect(x: 900, y: 800, width: 25, height: 24)
        let screen = button.window?.screen ?? NSScreen.main ?? NSScreen.screens[0]
        let usable = screen.visibleFrame
        var x = buttonWindowFrame.midX - size.width * 0.5
        let y = buttonWindowFrame.minY - size.height - 6
        x = EdgeGeometry.clamp(x, lower: usable.minX + 8, upper: usable.maxX - size.width - 8)
        return CGRect(x: x, y: max(usable.minY + 8, y), width: size.width, height: size.height).integral
    }

    private func installDismissMonitors() {
        removeDismissMonitors()

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.dismissIfMouseOutside()
            }
        }

        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            if let btnWin = self.statusButton?.window, event.window === btnWin {
                return event
            }
            if let popPanel = self.panel, event.window !== popPanel {
                self.close(animated: true)
            }
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53, self.isShown {
                self.close(animated: true)
                return nil
            }
            return event
        }
    }

    private func dismissIfMouseOutside() {
        guard let popPanel = panel else { return }
        let mouse = NSEvent.mouseLocation
        if let btnFrame = statusButton?.window?.frame, btnFrame.insetBy(dx: -2, dy: -2).contains(mouse) {
            return
        }
        if !popPanel.frame.insetBy(dx: -2, dy: -2).contains(mouse) {
            close(animated: true)
        }
    }

    private func removeDismissMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }
}
