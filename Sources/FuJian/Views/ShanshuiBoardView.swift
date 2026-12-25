import FuJianCore
import SwiftUI

struct BoardActions {
    var openNote: (UUID) -> Void = { _ in }
    var toggleComplete: (UUID) -> Void = { _ in }
    var togglePin: (UUID) -> Void = { _ in }
    var assignGroup: (UUID, String) -> Void = { _, _ in }
    var assignColor: (UUID, NoteColor) -> Void = { _, _ in }
    var setDueDate: (UUID, Date?) -> Void = { _, _ in }
    var deleteNote: (UUID) -> Void = { _ in }
    var newNoteInGroup: (String?) -> Void = { _ in }
    var openSettings: () -> Void = {}
    var closeBoard: () -> Void = {}
    var clearCompleted: () -> Void = {}
    var cardDragBegan: (UUID) -> Void = { _ in }
    var cardDragMoved: (UUID, CGPoint) -> CardDropTarget = { _, _ in .none }
    var cardDragEnded: (UUID, CGPoint, Bool) -> Void = { _, _, _ in }
    var registerGroupTabFrames: ([String: CGRect]) -> Void = { _ in }
}

private struct GroupTabFramePreferenceKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

@MainActor
final class BoardViewState: ObservableObject {
    @Published var selectedFilterID: String = TagGroup.allFilterID
    @Published var page: Int = 0
}

struct ShanshuiBoardView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    @ObservedObject var viewState: BoardViewState
    let screenSize: CGSize
    let actions: BoardActions

    @State private var hoveredNoteID: UUID?
    @State private var showNewGroupPopover = false
    @State private var newGroupName = ""
    @State private var newGroupSeal = ""
    @State private var newGroupColor: NoteColor = .yuanshan

    private var palette: ShanshuiPalette {
        ShanshuiPalette.current(for: preferences)
    }
    private var fontMode: TypographyMode { preferences.typographyMode }
    private var fontSize: NoteFontSize { preferences.noteFontSize }

    private var filteredNotes: [StickyNote] {
        store.notes(
            matchingFilter: viewState.selectedFilterID,
            hideCompletedInAll: preferences.hideCompletedOnBoard
        )
    }

    private var sizing: ShanshuiBoardSizing {
        ShanshuiBoardSizing.calculate(
            noteCount: filteredNotes.count,
            screenSize: screenSize,
            edge: preferences.anchor.edge
        )
    }

    private var clampedPage: Int {
        min(max(0, viewState.page), max(0, sizing.pageCount - 1))
    }

    private var pageNotes: [StickyNote] {
        let start = clampedPage * sizing.cardsPerPage
        guard start < filteredNotes.count else { return [] }
        let end = min(filteredNotes.count, start + sizing.cardsPerPage)
        return Array(filteredNotes[start..<end])
    }

    var body: some View {
        ShanshuiFrostedContainer(
            palette: palette,
            density: preferences.mountainDensity,
            cornerRadius: 14,
            showCorners: true
        ) {
            VStack(alignment: .leading, spacing: 10) {
                headerBar
                categoryTabsBar
                cardsSection
                if sizing.pageCount > 1 {
                    pagerBar
                }
            }
            .padding(BoardMetrics.outerPadding)
        }
        .frame(width: sizing.boardSize.width, height: sizing.boardSize.height)
        .coordinateSpace(name: "boardRoot")
        .onPreferenceChange(GroupTabFramePreferenceKey.self) { frames in
            actions.registerGroupTabFrames(frames)
        }
        .onChange(of: sizing.pageCount) { _, newCount in
            if viewState.page >= newCount {
                viewState.page = max(0, newCount - 1)
            }
        }
    }

    // MARK: - Top Header Bar

    private var headerBar: some View {
        let btnCorner: CGFloat = palette.isKawaii ? 9 : 6
        let btnHeight: CGFloat = 30
        let btnBorderWidth: CGFloat = palette.isManga ? 1.5 : 0.85

        return HStack(spacing: 8) {
            XilingSealStamp(
                text: palette.copy.brandBadge,
                variant: .whiteCut,
                fontSize: 11.5,
                sealColor: palette.sealRed,
                palette: palette
            )

            Text(palette.copy.boardTitle)
                .font(FuJianTypography.titleFont(15.5, mode: fontMode))
                .foregroundStyle(palette.inkJiao)

            Text(preferences.toggleBoardHotKey.label)
                .font(FuJianTypography.monoFont(10))
                .foregroundStyle(palette.inkDan)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(palette.inkWash)
                )

            Spacer(minLength: 8)

            if viewState.selectedFilterID == TagGroup.completedFilterID {
                if !store.completedNotes.isEmpty {
                    Button(action: actions.clearCompleted) {
                        Text("\(palette.copy.clearCompletedPrefix) (\(store.completedNotes.count))")
                            .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                            .foregroundStyle(palette.sealRed)
                            .padding(.horizontal, 11)
                            .frame(height: btnHeight)
                            .background(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .fill(palette.sealRedWash)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .strokeBorder(palette.sealRed.opacity(0.55), lineWidth: btnBorderWidth)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            } else {
                Button {
                    preferences.hideCompletedOnBoard.toggle()
                } label: {
                    Text(preferences.hideCompletedOnBoard ? palette.copy.hiddenCompletedLabel : palette.copy.hideCompletedLabel)
                        .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                        .foregroundStyle(preferences.hideCompletedOnBoard ? palette.sealRed : palette.inkNong)
                        .padding(.horizontal, 11)
                        .frame(height: btnHeight)
                        .background(
                            RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                .fill(preferences.hideCompletedOnBoard ? palette.sealRedWash : palette.seamBg.opacity(0.75))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                .strokeBorder(
                                    preferences.hideCompletedOnBoard ? palette.sealRed.opacity(0.6) : palette.boardBorder,
                                    lineWidth: btnBorderWidth
                                )
                        )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            Button {
                let targetGroup: String? = (viewState.selectedFilterID == TagGroup.allFilterID
                    || viewState.selectedFilterID == TagGroup.completedFilterID)
                    ? nil
                    : viewState.selectedFilterID
                actions.newNoteInGroup(targetGroup)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 10.2, weight: .bold))
                    Text(palette.copy.newNoteShort)
                        .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                }
                .foregroundStyle(palette.pillActiveText)
                .padding(.horizontal, 12)
                .frame(height: btnHeight)
                .background(
                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                        .fill(palette.pillActiveBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                        .strokeBorder(
                            palette.isManga ? Color(hex: 0x111111) : palette.pillActiveBg,
                            lineWidth: palette.isManga ? 1.6 : 0.85
                        )
                )
            }
            .buttonStyle(.plain)
            .pointingHandCursor()

            Button(action: actions.openSettings) {
                HStack(spacing: 4) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 10.5, weight: .medium))
                    Text(palette.copy.settingsShort)
                        .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                }
                .foregroundStyle(palette.inkNong)
                .padding(.horizontal, 11)
                .frame(height: btnHeight)
                .background(
                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                        .fill(palette.seamBg.opacity(0.75))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: btnBorderWidth)
                )
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("打开\(palette.copy.settingsTitle)")

            Button(action: actions.closeBoard) {
                HStack(spacing: 4) {
                    Text(palette.copy.closeShort)
                        .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                    Image(systemName: "xmark")
                        .font(.system(size: 9.8, weight: .bold))
                }
                .foregroundStyle(palette.inkNong)
                .padding(.horizontal, 11)
                .frame(height: btnHeight)
                .background(
                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                        .fill(palette.inkWash)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: btnBorderWidth)
                )
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("收起（Esc）")
        }
        .frame(height: BoardMetrics.headerHeight - 6)
        .background(NativeWindowDragArea())
    }

    // MARK: - Explicit Category Scroll Tabs (需求 4)

    private var categoryTabsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                filterTabPill(
                    id: TagGroup.allFilterID,
                    seal: palette.isKawaii ? "✿" : (palette.isManga ? "★" : "卷"),
                    title: palette.copy.allGroupsTab,
                    count: preferences.hideCompletedOnBoard ? store.activeNotes.count : store.notes.count,
                    isDropTargetGroup: false
                )

                ForEach(store.resolvedGroups(includeEmpty: true, hideCompleted: false)) { resolved in
                    filterTabPill(
                        id: resolved.group.id,
                        seal: palette.groupSeal(resolved.group),
                        title: palette.groupName(resolved.group),
                        count: resolved.activeCount,
                        isDropTargetGroup: true
                    )
                }

                filterTabPill(
                    id: TagGroup.completedFilterID,
                    seal: palette.isKawaii ? "✓" : (palette.isManga ? "!" : "印"),
                    title: palette.copy.completedTab,
                    count: store.completedNotes.count,
                    isDropTargetGroup: false
                )

                Button {
                    newGroupName = ""
                    newGroupSeal = ""
                    newGroupColor = .yuanshan
                    showNewGroupPopover = true
                } label: {
                    Text(palette.copy.newGroupButton)
                        .font(FuJianTypography.bodyFont(11.2, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 6, style: .continuous)
                                .strokeBorder(palette.boardBorder, style: StrokeStyle(lineWidth: palette.isManga ? 1.3 : 0.85, dash: [3, 3]))
                        )
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showNewGroupPopover, arrowEdge: .bottom) {
                    newGroupPopoverView
                }
            }
            .padding(.vertical, 2)
        }
        .frame(height: BoardMetrics.tabsHeight - 4)
    }

    private func filterTabPill(
        id: String,
        seal: String,
        title: String,
        count: Int,
        isDropTargetGroup: Bool
    ) -> some View {
        let isActive = viewState.selectedFilterID == id
        let tabCorner: CGFloat = palette.isKawaii ? 10 : 6
        let tabStrokeWidth: CGFloat = palette.isManga ? 1.5 : 0.85
        return Button {
            withAnimation(Theme.quickSpring) {
                viewState.selectedFilterID = id
                viewState.page = 0
            }
        } label: {
            HStack(spacing: 5) {
                Text(seal)
                    .font(FuJianTypography.sealFont(11, style: palette.visualStyle))
                    .opacity(0.92)
                Text(title)
                    .font(FuJianTypography.bodyFont(12, mode: fontMode, weight: isActive ? .semibold : .regular))
                Text("\(count)")
                    .font(FuJianTypography.monoFont(10, weight: .semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(isActive ? Color.gray.opacity(0.26) : palette.inkWash)
                    )
            }
            .foregroundStyle(isActive ? palette.pillActiveText : palette.inkJiao)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: tabCorner, style: .continuous)
                    .fill(isActive ? palette.pillActiveBg : palette.pillBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: tabCorner, style: .continuous)
                    .strokeBorder(
                        isActive ? (palette.isManga ? Color(hex: 0x111111) : palette.pillActiveBg) : palette.boardBorder,
                        lineWidth: tabStrokeWidth
                    )
            )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: GroupTabFramePreferenceKey.self,
                    value: isDropTargetGroup ? [id: proxy.frame(in: .named("boardRoot"))] : [:]
                )
            }
        )
    }

    private var newGroupPopoverView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(palette.isAnime ? (palette.isManga ? "新建分镜分类" : "新建手账分类") : "新立分类卷宗")
                .font(FuJianTypography.titleFont(14, mode: fontMode))
            HStack(spacing: 8) {
                TextField(palette.isAnime ? "分类名（如：追番）" : "卷名（如：读书）", text: $newGroupName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 140)
                TextField(palette.isAnime ? "徽字" : "印字", text: $newGroupSeal)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 56)
            }
            HStack(spacing: 6) {
                Text(palette.isAnime ? "默认配色：" : "默认墨色：")
                    .font(.system(size: 11.5))
                ForEach(NoteColor.allCases, id: \.self) { col in
                    let wash = palette.cardStyle(for: col)
                    Button {
                        newGroupColor = col
                    } label: {
                        Circle()
                            .fill(wash.brushStart)
                            .frame(width: 16, height: 16)
                            .overlay(
                                Circle()
                                    .strokeBorder(newGroupColor == col ? palette.sealRed : Color.clear, lineWidth: 2)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Spacer()
                Button("取消") { showNewGroupPopover = false }
                Button(palette.isAnime ? "创建" : "创立") {
                    let created = store.addGroup(
                        name: newGroupName,
                        sealCharacter: newGroupSeal,
                        defaultColor: newGroupColor
                    )
                    viewState.selectedFilterID = created.id
                    viewState.page = 0
                    showNewGroupPopover = false
                }
                .disabled(newGroupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
        .frame(width: 248)
    }

    // MARK: - Cards Grid

    @ViewBuilder
    private var cardsSection: some View {
        if pageNotes.isEmpty {
            emptyBoardView
        } else {
            let gridColumns = Array(
                repeating: GridItem(.fixed(BoardMetrics.cardWidth), spacing: BoardMetrics.cardGap),
                count: sizing.columns
            )
            LazyVGrid(columns: gridColumns, alignment: .leading, spacing: BoardMetrics.cardGap) {
                ForEach(pageNotes) { note in
                    let group = store.resolvedGroup(for: note)
                    NoteCardView(
                        note: note,
                        group: group,
                        allGroups: store.orderedGroups,
                        palette: palette,
                        fontMode: fontMode,
                        fontSize: fontSize,
                        isHovered: hoveredNoteID == note.id,
                        onHover: { inside in
                            withAnimation(Theme.quickSpring) {
                                hoveredNoteID = inside ? note.id : (hoveredNoteID == note.id ? nil : hoveredNoteID)
                            }
                        },
                        onOpen: { actions.openNote(note.id) },
                        onToggleComplete: { actions.toggleComplete(note.id) },
                        onTogglePin: { actions.togglePin(note.id) },
                        onSelectGroup: { gid in actions.assignGroup(note.id, gid) },
                        onSelectColor: { col in actions.assignColor(note.id, col) },
                        onSetDue: { due in actions.setDueDate(note.id, due) },
                        onDelete: { actions.deleteNote(note.id) },
                        onDragBegan: { actions.cardDragBegan(note.id) },
                        onDragMoved: { pt in actions.cardDragMoved(note.id, pt) },
                        onDragEnded: { pt, cancelled in actions.cardDragEnded(note.id, pt, cancelled) }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var emptyBoardView: some View {
        VStack(spacing: 8) {
            Text(viewState.selectedFilterID == TagGroup.completedFilterID ? palette.copy.emptyBoardCompleted : palette.copy.emptyBoardActive)
                .font(FuJianTypography.titleFont(15.5, mode: fontMode))
                .foregroundStyle(palette.inkNong)
            if viewState.selectedFilterID != TagGroup.completedFilterID {
                Button {
                    let gid = viewState.selectedFilterID == TagGroup.allFilterID ? nil : viewState.selectedFilterID
                    actions.newNoteInGroup(gid)
                } label: {
                    Text("\(palette.copy.newNoteButton)（\(preferences.newNoteHotKey.label)）")
                        .font(FuJianTypography.bodyFont(12, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 6, style: .continuous)
                                .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.9)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Pager

    private var pagerBar: some View {
        HStack(spacing: 10) {
            Button {
                viewState.page = max(0, clampedPage - 1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(clampedPage > 0 ? palette.inkNong : palette.inkQing.opacity(0.4))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .disabled(clampedPage == 0)

            Text("第 \(clampedPage + 1) / \(sizing.pageCount) 页")
                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            Button {
                viewState.page = min(sizing.pageCount - 1, clampedPage + 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(clampedPage < sizing.pageCount - 1 ? palette.inkNong : palette.inkQing.opacity(0.4))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .disabled(clampedPage >= sizing.pageCount - 1)
        }
        .frame(maxWidth: .infinity)
        .frame(height: BoardMetrics.pagerHeight)
    }
}
