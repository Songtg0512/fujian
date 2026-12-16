import AppKit
import FuJianCore
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    var isOpen: Bool { window?.isVisible == true }

    func show(
        store: NoteStore,
        preferences: AppPreferences,
        onResetPosition: @escaping () -> Void,
        onRevealStorage: @escaping () -> Void,
        onShowSkillPrompt: @escaping () -> Void
    ) {
        if let existing = window {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let size = Layout.settingsSize
        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let rect = NSRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.midY - size.height / 2).rounded(),
            width: size.width,
            height: size.height
        )

        let win = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "浮笺 · 偏好规制"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.isOpaque = false
        win.backgroundColor = .clear
        win.isReleasedWhenClosed = false
        win.delegate = self

        let view = SettingsView(
            store: store,
            preferences: preferences,
            onResetPosition: onResetPosition,
            onRevealStorage: onRevealStorage,
            onShowSkillPrompt: onShowSkillPrompt
        )
        win.contentView = NSHostingView(rootView: view)
        self.window = win

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }
}
