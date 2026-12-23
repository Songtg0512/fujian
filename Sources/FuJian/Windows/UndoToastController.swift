import AppKit
import FuJianCore
import SwiftUI

@MainActor
final class UndoToastController {
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?
    private var note: StickyNote?
    private var undoHandler: ((StickyNote) -> Void)?

    func delete(
        _ note: StickyNote,
        from store: NoteStore,
        palette: ShanshuiPalette = .xishan,
        fontMode: TypographyMode = .songTitlePingBody,
        on screen: NSScreen?
    ) {
        store.delete(id: note.id)
        store.saveNow()
        guard let screen else { return }
        show(
            headline: palette.copy.toastDeletedHeadline,
            note: note,
            palette: palette,
            fontMode: fontMode,
            on: screen
        ) { [weak store] restored in
            store?.restore(restored)
            store?.saveNow()
        }
    }

    func complete(
        _ note: StickyNote,
        in store: NoteStore,
        palette: ShanshuiPalette = .xishan,
        fontMode: TypographyMode = .songTitlePingBody,
        on screen: NSScreen?
    ) {
        let targetCompleted = !note.isCompleted
        store.setCompleted(id: note.id, completed: targetCompleted)
        store.saveNow()
        guard targetCompleted, let screen else { return }
        show(
            headline: palette.copy.toastCompletedHeadline,
            note: note,
            palette: palette,
            fontMode: fontMode,
            duration: 4.5,
            on: screen
        ) { [weak store] original in
            store?.setCompleted(id: original.id, completed: false)
            store?.saveNow()
        }
    }

    func show(
        headline: String = "已移除一页宣笺",
        note: StickyNote,
        palette: ShanshuiPalette,
        fontMode: TypographyMode,
        duration: TimeInterval = 6.0,
        on screen: NSScreen,
        undo: @escaping (StickyNote) -> Void
    ) {
        hide(immediately: true)
        self.note = note
        self.undoHandler = undo

        let size = CGSize(width: 348, height: 74)
        let visible = screen.visibleFrame
        let frame = CGRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.minY + 28).rounded(),
            width: size.width,
            height: size.height
        )

        let panel = PanelFactory.make(frame: frame, keyable: false)
        panel.hasShadow = false
        panel.level = .screenSaver
        panel.ignoresMouseEvents = false
        panel.alphaValue = 0

        let view = UndoToastView(
            headline: headline,
            note: note,
            palette: palette,
            fontMode: fontMode,
            onUndo: { [weak self] in self?.performUndo() },
            onDismiss: { [weak self] in self?.hide() }
        )
        let host = FirstMouseHostingView(rootView: view)
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.orderFrontRegardless()

        self.panel = panel
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        let work = DispatchWorkItem { [weak self] in
            self?.hide()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
    }

    func hide(immediately: Bool = false) {
        hideWork?.cancel()
        hideWork = nil
        undoHandler = nil
        note = nil

        guard let panel else { return }
        self.panel = nil

        if immediately {
            panel.orderOut(nil)
            return
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        } completionHandler: {
            panel.orderOut(nil)
            panel.alphaValue = 1
        }
    }

    private func performUndo() {
        guard let note, let undoHandler else { return }
        undoHandler(note)
        hide()
    }
}

struct UndoToastView: View {
    var headline: String = "已移除一页宣笺"
    let note: StickyNote
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(palette.sealRed)
                .frame(width: 3, height: 28)
                .clipShape(Capsule())

            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(FuJianTypography.titleFont(12, mode: fontMode))
                    .foregroundStyle(palette.inkJiao)
                Text(note.displayTitle)
                    .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button(action: onUndo) {
                Text("撤回")
                    .font(FuJianTypography.titleFont(11, mode: fontMode))
                    .foregroundStyle(palette.sealRed)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(palette.sealRedWash)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(palette.sealRed.opacity(0.55), lineWidth: 0.8)
                            )
                    )
            }
            .buttonStyle(.plain)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(palette.inkQing)
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .frame(width: 334, height: 58)
        .background(
            RoundedRectangle(cornerRadius: palette.isKawaii ? 16 : 8, style: .continuous)
                .fill(palette.seamBg)
                .overlay(
                    RoundedRectangle(cornerRadius: palette.isKawaii ? 16 : 8, style: .continuous)
                        .strokeBorder(
                            palette.isManga ? Color(hex: 0x111111) : palette.boardBorder,
                            lineWidth: palette.isManga ? 2.1 : 1.2
                        )
                )
        )
        .background {
            if palette.isManga {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(hex: 0x111111))
                    .offset(x: 4, y: 4)
            }
        }
        .shadow(color: palette.isManga ? .clear : palette.shadow.opacity(0.20), radius: 14, y: 6)
        .frame(width: 348, height: 74)
    }
}
