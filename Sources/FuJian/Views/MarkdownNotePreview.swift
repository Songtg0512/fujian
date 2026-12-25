import AppKit
import FuJianCore
import SwiftUI

/// Native multi-world Markdown + Image preview surface for `EditorView`.
/// Supports headings, interactive `- [ ]` checkboxes, lists, blockquotes, fenced code blocks,
/// inline Markdown (`**bold**`, `*italic*`, `` `code` ``, `~~strike~~`, links), and local/pasted images.
struct MarkdownNotePreview: View {
    let content: String
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let baseFontSize: CGFloat
    let resolveImageURL: (String) -> URL?
    let onToggleCheckbox: (Int) -> Void

    @State private var copiedBlockIndex: Int?
    @State private var copiedImagePath: String?

    private struct PreviewBlock: Identifiable {
        enum Kind {
            case title(String)
            case heading(level: Int, text: String)
            case paragraph(String)
            case checkbox(lineIndex: Int, checked: Bool, text: String)
            case bullet(String)
            case numbered(prefix: String, text: String)
            case quote(String)
            case codeBlock(String)
            case image(alt: String, path: String)
            case divider
        }

        let id: Int
        let kind: Kind
    }

    private var blocks: [PreviewBlock] {
        let rawLines = content
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        var output: [PreviewBlock] = []
        var codeBuffer: [String] = []
        var inCode = false
        var codeStartLine = 0
        var hasEmittedTitle = false

        func flushCode() {
            guard !codeBuffer.isEmpty else { return }
            output.append(PreviewBlock(id: 10_000 + codeStartLine, kind: .codeBlock(codeBuffer.joined(separator: "\n"))))
            codeBuffer.removeAll()
        }

        for (idx, raw) in rawLines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if inCode {
                    flushCode()
                    inCode = false
                } else {
                    inCode = true
                    codeStartLine = idx
                }
                continue
            }
            if inCode {
                codeBuffer.append(raw)
                continue
            }
            if trimmed.isEmpty {
                continue
            }
            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                output.append(PreviewBlock(id: idx, kind: .divider))
                continue
            }
            if let img = parseStandaloneImage(trimmed) {
                output.append(PreviewBlock(id: idx, kind: .image(alt: img.alt, path: img.path)))
                continue
            }
            if let heading = parseHeading(trimmed) {
                hasEmittedTitle = true
                output.append(PreviewBlock(id: idx, kind: .heading(level: heading.level, text: heading.text)))
                continue
            }
            if let cb = parseCheckbox(trimmed) {
                hasEmittedTitle = true
                output.append(PreviewBlock(id: idx, kind: .checkbox(lineIndex: idx, checked: cb.checked, text: cb.text)))
                continue
            }
            if let num = parseNumbered(trimmed) {
                hasEmittedTitle = true
                output.append(PreviewBlock(id: idx, kind: .numbered(prefix: num.prefix, text: num.text)))
                continue
            }
            if let bul = parseBullet(trimmed) {
                hasEmittedTitle = true
                output.append(PreviewBlock(id: idx, kind: .bullet(bul)))
                continue
            }
            if trimmed.hasPrefix(">") {
                hasEmittedTitle = true
                let q = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                output.append(PreviewBlock(id: idx, kind: .quote(q)))
                continue
            }

            if !hasEmittedTitle && !NoteText.isOnlyTags(trimmed) {
                hasEmittedTitle = true
                output.append(PreviewBlock(id: idx, kind: .title(trimmed)))
            } else {
                output.append(PreviewBlock(id: idx, kind: .paragraph(trimmed)))
            }
        }
        if inCode {
            flushCode()
        }
        return output
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            if blocks.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(palette.copy.emptyCardPrompt)
                        .font(FuJianTypography.bodyFont(baseFontSize, mode: fontMode))
                        .foregroundStyle(palette.inkQing)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(blocks) { block in
                        blockView(for: block)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.vertical, 14)
            }
        }
    }

    @ViewBuilder
    private func blockView(for block: PreviewBlock) -> some View {
        switch block.kind {
        case .title(let text):
            inlineMarkdownText(text, font: FuJianTypography.titleFont(baseFontSize + 3.0, mode: fontMode, weight: .bold), color: palette.inkJiao)
                .textSelection(.enabled)
                .padding(.bottom, 2)

        case .heading(let level, let text):
            let extra: CGFloat = level == 1 ? 3.2 : (level == 2 ? 1.8 : 0.8)
            VStack(alignment: .leading, spacing: 4) {
                inlineMarkdownText(text, font: FuJianTypography.titleFont(baseFontSize + extra, mode: fontMode, weight: .bold), color: palette.inkJiao)
                    .textSelection(.enabled)
                if level == 1 {
                    Rectangle()
                        .fill(palette.wusilanLine)
                        .frame(height: 0.9)
                }
            }
            .padding(.top, 3)

        case .paragraph(let text):
            inlineMarkdownText(text, font: FuJianTypography.bodyFont(baseFontSize, mode: fontMode), color: palette.inkNong)
                .lineSpacing(4)
                .textSelection(.enabled)

        case .checkbox(let lineIndex, let checked, let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button {
                    onToggleCheckbox(lineIndex)
                } label: {
                    Image(systemName: checked ? "checkmark.square.fill" : "square")
                        .font(.system(size: baseFontSize - 1, weight: .semibold))
                        .foregroundStyle(checked ? palette.sealRed : palette.inkDan)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                inlineMarkdownText(text, font: FuJianTypography.bodyFont(baseFontSize, mode: fontMode), color: checked ? palette.inkDan : palette.inkNong)
                    .strikethrough(checked, color: palette.inkDan)
                    .textSelection(.enabled)
            }

        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Circle()
                    .fill(palette.sealRed.opacity(0.8))
                    .frame(width: 5, height: 5)
                    .offset(y: -2)
                inlineMarkdownText(text, font: FuJianTypography.bodyFont(baseFontSize, mode: fontMode), color: palette.inkNong)
                    .lineSpacing(3.5)
                    .textSelection(.enabled)
            }

        case .numbered(let prefix, let text):
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(prefix)
                    .font(FuJianTypography.monoFont(baseFontSize - 1.5, weight: .bold))
                    .foregroundStyle(palette.sealRed)
                inlineMarkdownText(text, font: FuJianTypography.bodyFont(baseFontSize, mode: fontMode), color: palette.inkNong)
                    .lineSpacing(3.5)
                    .textSelection(.enabled)
            }

        case .quote(let text):
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(palette.sealRed.opacity(0.75))
                    .frame(width: 3)
                inlineMarkdownText(text, font: FuJianTypography.bodyFont(baseFontSize - 0.5, mode: fontMode), color: palette.inkDan)
                    .lineSpacing(3.5)
                    .textSelection(.enabled)
                    .padding(.vertical, 3)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 5, style: .continuous)
                    .fill(palette.inkWash.opacity(0.55))
            )

        case .codeBlock(let code):
            let corner: CGFloat = palette.isKawaii ? 10 : 6
            let isCopied = copiedBlockIndex == block.id
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("CODE")
                        .font(FuJianTypography.monoFont(9.5, weight: .bold))
                        .foregroundStyle(palette.inkQing)
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(code, forType: .string)
                        copiedBlockIndex = block.id
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            if copiedBlockIndex == block.id { copiedBlockIndex = nil }
                        }
                    } label: {
                        Text(isCopied ? "✓ 已复制" : "复制代码")
                            .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: .medium))
                            .foregroundStyle(isCopied ? palette.sealRed : palette.inkDan)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                Text(code)
                    .font(FuJianTypography.monoFont(max(12, baseFontSize - 2.5)))
                    .foregroundStyle(palette.inkJiao)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(palette.seamBg.opacity(0.92))
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.5 : 0.85)
            )

        case .image(let alt, let path):
            imageBlockView(alt: alt, path: path)

        case .divider:
            WusilanRule(palette: palette, verticalPadding: 3)
        }
    }

    @ViewBuilder
    private func imageBlockView(alt: String, path: String) -> some View {
        let corner: CGFloat = palette.isKawaii ? 12 : 7
        if let url = resolveImageURL(path), let nsImg = NSImage(contentsOf: url) {
            let isCopied = copiedImagePath == path
            ZStack(alignment: .topTrailing) {
                Image(nsImage: nsImg)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 240)
                    .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.8 : 0.9)
                    )

                HStack(spacing: 5) {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.writeObjects([nsImg])
                        copiedImagePath = path
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            if copiedImagePath == path { copiedImagePath = nil }
                        }
                    } label: {
                        Text(isCopied ? "✓ 已复制图片" : "复制图片")
                            .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: .semibold))
                            .foregroundStyle(isCopied ? palette.sealRed : palette.inkJiao)
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 3.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(palette.seamBg.opacity(0.92))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        NSWorkspace.shared.open(url)
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(palette.inkJiao)
                            .frame(width: 22, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(palette.seamBg.opacity(0.92))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("使用系统预览打开原图")
                }
                .padding(7)
            }
        } else {
            HStack(spacing: 6) {
                Image(systemName: "photo")
                    .foregroundStyle(palette.inkQing)
                Text(alt.isEmpty ? path : "\(alt) (\(path))")
                    .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                    .foregroundStyle(palette.inkQing)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(palette.inkWash)
            )
        }
    }

    private func inlineMarkdownText(_ raw: String, font: Font, color: Color) -> Text {
        if let attributed = try? AttributedString(
            markdown: raw,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attributed)
                .font(font)
                .foregroundColor(color)
        }
        return Text(raw)
            .font(font)
            .foregroundColor(color)
    }

    // MARK: - Block Line Parsers

    private func parseStandaloneImage(_ trimmed: String) -> (alt: String, path: String)? {
        let refs = NoteText.imageReferences(in: trimmed)
        guard refs.count == 1, refs[0].markdownToken == trimmed else { return nil }
        return (refs[0].alt, refs[0].path)
    }

    private func parseHeading(_ line: String) -> (level: Int, text: String)? {
        var level = 0
        for ch in line {
            if ch == "#" { level += 1 } else { break }
        }
        guard level >= 1, level <= 6 else { return nil }
        let rest = line.dropFirst(level)
        guard rest.hasPrefix(" ") else { return nil }
        return (level, String(rest).trimmingCharacters(in: .whitespaces))
    }

    private func parseCheckbox(_ line: String) -> (checked: Bool, text: String)? {
        for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
            let rest = Array(line.dropFirst(marker.count))
            guard rest.count >= 4, rest[0] == "[", rest[2] == "]", rest[3] == " " else { continue }
            let s = rest[1]
            guard s == " " || s == "x" || s == "X" else { continue }
            return (s != " ", String(rest.dropFirst(4)).trimmingCharacters(in: .whitespaces))
        }
        return nil
    }

    private func parseNumbered(_ line: String) -> (prefix: String, text: String)? {
        guard let r = line.range(of: #"^\d{1,3}\.\s+"#, options: .regularExpression) else { return nil }
        return (
            String(line[..<r.upperBound]).trimmingCharacters(in: .whitespaces),
            String(line[r.upperBound...]).trimmingCharacters(in: .whitespaces)
        )
    }

    private func parseBullet(_ line: String) -> String? {
        for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
            return String(line.dropFirst(marker.count)).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }
}
