import FuJianCore
import SwiftUI

@MainActor
final class SeamState: ObservableObject {
    @Published var edge: EdgeSide = .left
    @Published var displayMode: SeamDisplayMode = .titleSlips
    @Published var themePalette: ShanshuiPalette = .xishan
    @Published var typographyMode: TypographyMode = .songTitlePingBody
    @Published var width: Double = SeamSizing.defaultWidth
    @Published var countSize: Double = SeamSizing.defaultCountSize
    @Published var animation: SeamAnimation = .flow
    @Published var isPositionLocked: Bool = false
    @Published var isHovered = false
    @Published var isExpandedOnEdge = false
    @Published var isDragging = false
    @Published var isSnapping = false
    @Published var hasDueNote = false
    @Published var activeNoteCount = 0
    @Published var slips: [EdgeSlipItem] = []
    @Published var badges: [EdgeBadgeItem] = []
    @Published var isBoardOpen = false
}
