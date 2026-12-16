import FuJianCore
import SwiftUI

enum CardDropTarget: Equatable {
    case none
    case delete
    case group(id: String, name: String)

    var title: String {
        switch self {
        case .none: return ""
        case .delete: return "松手即删（可撤回）"
        case .group(_, let name): return "松手归入「\(name)」卷"
        }
    }

    var systemImage: String {
        switch self {
        case .none, .delete: return "trash"
        case .group: return "folder"
        }
    }
}

enum CardDropHintLayout {
    static let gap: CGFloat = 8
    static let screenMargin: CGFloat = 8

    static func placement(
        cardFrame: CGRect,
        hintSize: CGSize,
        screenFrame: CGRect
    ) -> CGRect {
        let fitsBelow = cardFrame.minY - hintSize.height - gap >= screenFrame.minY + screenMargin
        let preferredY = fitsBelow
            ? cardFrame.minY - hintSize.height - gap
            : cardFrame.maxY + gap
        let y = EdgeGeometry.clamp(
            preferredY,
            lower: screenFrame.minY + screenMargin,
            upper: screenFrame.maxY - hintSize.height - screenMargin
        )
        let x = EdgeGeometry.clamp(
            cardFrame.midX - hintSize.width / 2,
            lower: screenFrame.minX + screenMargin,
            upper: screenFrame.maxX - hintSize.width - screenMargin
        )
        return CGRect(
            x: x.rounded(),
            y: y.rounded(),
            width: hintSize.width,
            height: hintSize.height
        )
    }
}

struct CardDropHint: View {
    let target: CardDropTarget
    var palette: ShanshuiPalette = .xishan
    var fontMode: TypographyMode = .songTitlePingBody

    private var isDelete: Bool { target == .delete }

    var body: some View {
        let tint = isDelete ? palette.sealRed : palette.inkJiao
        HStack(spacing: 7) {
            Image(systemName: target.systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
            Text(target.title)
                .font(FuJianTypography.titleFont(12.5, mode: fontMode))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(palette.seamBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(isDelete ? palette.sealRed.opacity(0.65) : palette.boardBorder, lineWidth: 1)
        )
        .accessibilityLabel(target.title)
    }
}
