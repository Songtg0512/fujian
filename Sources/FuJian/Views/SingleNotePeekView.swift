import FuJianCore
import SwiftUI

/// Scheme C「留白折枝诗笺」:
/// Pure raw-Xuan blank-space poem slip floating 8pt inward from the hovered calligraphic brush stroke
/// (100% zero overlap!), featuring a tapered top broken-ink wash, boxless Songti category rubric,
/// tilted Xiling carved Cinnabar completion seal, and distant misty mountains with a solitary skiff.
struct SingleNotePeekView: View {
    let note: StickyNote
    let group: TagGroup
    let edge: EdgeSide
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    let mountainDensity: ShanshuiMountainDensity
    let onHover: (Bool) -> Void
    let onOpenEditor: () -> Void
    let onToggleComplete: () -> Void

    var body: some View {
        let wash = palette.cardStyle(for: note.color)
        let pigment = note.isOverdue ? palette.sealRed : wash.capsuleColor
        let bodyCopy = note.cardBodyText
        let paperBg = palette.isDark ? Color(hex: 0x181E21) : Color(hex: 0xFCFBF8)
        let cardShape = RoundedRectangle(cornerRadius: 11, style: .continuous)

        ZStack(alignment: .topLeading) {
            paperBg

            // Bottom distant two-layer misty mountains + solitary skiff (远山寒江扁舟留白水墨底)
            if mountainDensity != .plain {
                poemSlipShanshuiFooter(pigment: pigment)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }

            VStack(alignment: .leading, spacing: 0) {
                // Top tapered broken-ink brushstroke (顶部一抹破墨渐变)
                LinearGradient(
                    stops: [
                        .init(color: pigment, location: 0.0),
                        .init(color: pigment.opacity(0.42), location: 0.52),
                        .init(color: pigment.opacity(0.0), location: 0.90)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 3.4)

                VStack(alignment: .leading, spacing: 6) {
                    // Header: Boxless Songti rubric + Title on left, Tilted Xiling Carved Cinnabar Seal on right
                    HStack(alignment: .top, spacing: 8) {
                        Button(action: onOpenEditor) {
                            VStack(alignment: .leading, spacing: 2.5) {
                                HStack(spacing: 5) {
                                    Text("\(group.sealCharacter)·\(group.name)")
                                        .font(FuJianTypography.titleFont(11.0, mode: fontMode, weight: .semibold))
                                        .foregroundStyle(pigment)

                                    if note.isPinned {
                                        Text("· 镇纸")
                                            .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                                            .foregroundStyle(palette.inkDan)
                                    }

                                    if let dueAt = note.dueAt {
                                        Text("· \(DateText.dueShort(dueAt, isCompleted: note.isCompleted))")
                                            .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: note.isOverdue ? .semibold : .regular))
                                            .foregroundStyle(note.isOverdue ? palette.sealRed : palette.inkDan)
                                    }
                                }

                                Text(note.displayTitle)
                                    .font(FuJianTypography.titleFont(fontSize.cardTitleSize + 1.0, mode: fontMode, weight: .bold))
                                    .foregroundStyle(palette.inkJiao)
                                    .strikethrough(note.isCompleted, color: palette.inkDan)
                                    .opacity(note.isCompleted ? 0.55 : 1.0)
                                    .lineLimit(bodyCopy.isEmpty ? 2 : 1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        // Tilted -5° Xiling Cinnabar Completion Seal (斜盖朱砂篆刻完结章)
                        Button(action: onToggleComplete) {
                            Text(note.isCompleted ? "已毕" : "完结")
                                .font(FuJianTypography.sealFont(10.8))
                                .tracking(1.2)
                                .foregroundStyle(note.isCompleted ? Color(hex: 0xFAF8F2) : palette.sealRed)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                                        .fill(note.isCompleted ? palette.sealRed : palette.sealRed.opacity(0.07))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                                        .strokeBorder(palette.sealRed.opacity(0.88), lineWidth: 1.25)
                                )
                                .rotationEffect(.degrees(-5))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 2)
                    }

                    // Poem Slip Body Copy (大片宣纸留白，点击即研墨编辑)
                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 0) {
                            if !bodyCopy.isEmpty {
                                Text(bodyCopy)
                                    .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
                                    .foregroundStyle(palette.inkNong)
                                    .lineSpacing(2.2)
                                    .lineLimit(2)
                                    .opacity(note.isCompleted ? 0.55 : 1.0)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 15)
                .padding(.top, 10)
                .padding(.bottom, 11)
            }
        }
        .frame(width: SeamMetrics.singlePeekSize.width, height: SeamMetrics.singlePeekSize.height)
        .clipShape(cardShape)
        .overlay(
            cardShape
                .strokeBorder(
                    note.isOverdue ? palette.sealRed.opacity(0.55) : palette.boardBorder,
                    lineWidth: 0.95
                )
        )
        .onHover(perform: onHover)
    }

    private func poemSlipShanshuiFooter(pigment: Color) -> some View {
        let mult: Double = mountainDensity == .layered ? 1.35 : 1.0
        return Canvas { context, size in
            let w = size.width
            let h = size.height

            var far = Path()
            far.move(to: CGPoint(x: 0, y: h))
            far.addLine(to: CGPoint(x: 0, y: h * 0.56))
            far.addQuadCurve(
                to: CGPoint(x: w * 0.48, y: h * 0.52),
                control: CGPoint(x: w * 0.23, y: h * 0.18)
            )
            far.addQuadCurve(
                to: CGPoint(x: w, y: h * 0.30),
                control: CGPoint(x: w * 0.74, y: h * 0.84)
            )
            far.addLine(to: CGPoint(x: w, y: h))
            far.closeSubpath()
            context.fill(far, with: .color(pigment.opacity(0.085 * mult)))

            var near = Path()
            near.move(to: CGPoint(x: 0, y: h))
            near.addLine(to: CGPoint(x: 0, y: h * 0.74))
            near.addQuadCurve(
                to: CGPoint(x: w * 0.66, y: h * 0.72),
                control: CGPoint(x: w * 0.34, y: h * 0.44)
            )
            near.addQuadCurve(
                to: CGPoint(x: w, y: h * 0.56),
                control: CGPoint(x: w * 0.84, y: h * 0.90)
            )
            near.addLine(to: CGPoint(x: w, y: h))
            near.closeSubpath()
            context.fill(near, with: .color(pigment.opacity(0.145 * mult)))

            // Solitary skiff gliding in the lower-right river mist (寒江孤舟)
            let bx = w * 0.74
            let by = h * 0.76
            var boat = Path()
            boat.move(to: CGPoint(x: bx - 11, y: by))
            boat.addQuadCurve(
                to: CGPoint(x: bx + 11, y: by),
                control: CGPoint(x: bx, y: by + 3.8)
            )
            context.stroke(boat, with: .color(pigment.opacity(0.42)), style: StrokeStyle(lineWidth: 1.35, lineCap: .round))

            let canopy = CGRect(x: bx - 3, y: by - 2.8, width: 6.2, height: 2.8)
            context.fill(Path(roundedRect: canopy, cornerSize: CGSize(width: 1.2, height: 1.2)), with: .color(pigment.opacity(0.38)))
        }
        .frame(height: 46)
        .allowsHitTesting(false)
    }
}
