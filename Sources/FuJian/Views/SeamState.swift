import FuJianCore
import SwiftUI

@MainActor
final class SeamState: ObservableObject {
    @Published var edge: EdgeSide = .left
    @Published var displayMode: SeamDisplayMode = .capsuleToTabs
    @Published var themePalette: ShanshuiPalette = .xishan
    @Published var typographyMode: TypographyMode = .songTitlePingBody
    @Published var isPositionLocked: Bool = false
    @Published var isHovered = false
    @Published var isExpandedOnEdge = false
    @Published var hoveredTabIndex: Int? = nil
    @Published var isDragging = false
    @Published var isSnapping = false
    @Published var hasDueNote = false
    @Published var activeNoteCount = 0
    @Published var overflowCount = 0
    @Published var capsules: [EdgeCapsuleDot] = []
    @Published var slips: [EdgeSlipItem] = []
    @Published var badges: [EdgeBadgeItem] = []
    @Published var isBoardOpen = false
}
