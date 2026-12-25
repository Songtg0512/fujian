import Foundation
import XCTest
@testable import FuJianCore

@MainActor
final class FuJianCoreTests: XCTestCase {
    private func makeIsolatedNoteURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("FuJianCoreTests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("notes.json")
    }

    func testCompletionSinksNoteClearsOverdueAndPersists() throws {
        let url = makeIsolatedNoteURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = NoteStore(fileURL: url, seedIfMissing: false)
        let first = store.addNote(content: "接口联调\n确认分页参数", groupID: "work", color: .yuanshan)
        let second = store.addNote(content: "撰写周报", groupID: "todo", color: .qianjiang)
        store.setDueDate(id: first.id, dueAt: Date().addingTimeInterval(-120))

        XCTAssertTrue(store.note(with: first.id)?.isOverdue == true)
        XCTAssertTrue(store.note(with: first.id)?.needsDueAlert == true)
        XCTAssertEqual(store.unacknowledgedOverdueNotes.map(\.id), [first.id])
        XCTAssertTrue(store.hasOverdueNotes)

        // Acknowledging due silences repeat popup without marking the note completed
        store.acknowledgeDue(id: first.id)
        XCTAssertTrue(store.note(with: first.id)?.isOverdue == true)
        XCTAssertFalse(store.note(with: first.id)?.needsDueAlert == true)
        XCTAssertTrue(store.unacknowledgedOverdueNotes.isEmpty)

        // Rescheduling dueAt re-arms needsDueAlert
        store.setDueDate(id: first.id, dueAt: Date().addingTimeInterval(-30))
        XCTAssertTrue(store.note(with: first.id)?.needsDueAlert == true)

        // Complete the overdue note (`已毕`)
        store.toggleComplete(id: first.id)
        store.saveNow()

        let completed = try XCTUnwrap(store.note(with: first.id))
        XCTAssertTrue(completed.isCompleted)
        XCTAssertNotNil(completed.completedAt)
        XCTAssertFalse(completed.isOverdue, "Completed notes should no longer trigger overdue alerts")
        XCTAssertFalse(store.hasOverdueNotes)

        // Active note precedes completed note in sorted order
        XCTAssertEqual(store.sortedNotes.map(\.id), [second.id, first.id])

        // Reload from disk preserves completion state
        let reloaded = NoteStore(fileURL: url, seedIfMissing: false)
        XCTAssertEqual(reloaded.completedNotes.map(\.id), [first.id])
        XCTAssertEqual(reloaded.activeNotes.map(\.id), [second.id])

        // Clearing completed leaves active notes intact
        let cleared = reloaded.clearCompleted()
        XCTAssertEqual(cleared.map(\.id), [first.id])
        XCTAssertEqual(reloaded.notes.map(\.id), [second.id])
    }

    func testUntaggedNotesUnifyIntoInboxInsteadOfExplodingRows() {
        let url = makeIsolatedNoteURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = NoteStore(fileURL: url, seedIfMissing: false)
        let u1 = store.addNote(content: "随手记一：买岩茶")
        let u2 = store.addNote(content: "随手记二：修镇尺")
        let u3 = store.addNote(content: "随手记三：读山水画谱")
        let tagged = store.addNote(content: "评审架构方案\n#案头")

        XCTAssertEqual(store.resolvedGroup(for: u1).id, TagGroup.inboxID)
        XCTAssertEqual(store.resolvedGroup(for: u2).id, TagGroup.inboxID)
        XCTAssertEqual(store.resolvedGroup(for: u3).id, TagGroup.inboxID)
        XCTAssertEqual(store.resolvedGroup(for: tagged).id, "work")

        let groups = store.resolvedGroups(includeEmpty: false, hideCompleted: false)
        XCTAssertEqual(groups.count, 2, "3 untagged notes must unify into 1 '拾遗' group, not 3 separate groups")
        let inbox = groups.first { $0.group.id == TagGroup.inboxID }
        XCTAssertEqual(inbox?.notes.count, 3)
    }

    func testCustomTagGroupLifecycleReassignsDeletedGroupNotesToInbox() {
        let url = makeIsolatedNoteURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = NoteStore(fileURL: url, seedIfMissing: false)
        let reading = store.addGroup(name: "读书", sealCharacter: "书", defaultColor: .huaqing)
        let note = store.addNote(content: "林泉高致札记", groupID: reading.id)
        XCTAssertEqual(store.resolvedGroup(for: note).name, "读书")

        store.deleteGroup(id: reading.id)
        let updated = store.note(with: note.id)!
        XCTAssertEqual(store.resolvedGroup(for: updated).id, TagGroup.inboxID)

        // System inbox cannot be deleted
        store.deleteGroup(id: TagGroup.inboxID)
        XCTAssertNotNil(store.group(withID: TagGroup.inboxID))
    }

    func testEdgeSlipNotesPrioritizesOverdueAndPinnedActiveItems() {
        let url = makeIsolatedNoteURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = NoteStore(fileURL: url, seedIfMissing: false)
        let normal = store.addNote(content: "普通待办")
        let pinned = store.addNote(content: "置顶事项")
        store.togglePin(id: pinned.id)
        let overdue = store.addNote(content: "紧急逾时事项")
        store.setDueDate(id: overdue.id, dueAt: Date().addingTimeInterval(-60))
        let done = store.addNote(content: "已完成事项")
        store.setCompleted(id: done.id, completed: true)

        let slips = store.edgeSlipNotes(limit: 2)
        XCTAssertEqual(slips.map(\.id), [overdue.id, pinned.id])
        XCTAssertFalse(slips.contains(where: { $0.id == done.id || $0.id == normal.id }))
    }

    func testLegacyJSONWithoutCompletedOrGroupDecodesCleanly() throws {
        let legacyJSON = """
        [
          {
            "id": "11111111-2222-3333-4444-555555555555",
            "content": "旧版便签迁移测试\\n正文第二行",
            "color": "sky",
            "isPinned": true,
            "createdAt": "2026-10-01T08:00:00Z",
            "updatedAt": "2026-10-01T08:00:00Z"
          }
        ]
        """.data(using: .utf8)!

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let notes = try decoder.decode([StickyNote].self, from: legacyJSON)
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes[0].color, .huaqing)
        XCTAssertFalse(notes[0].isCompleted)
        XCTAssertNil(notes[0].groupID)
        XCTAssertEqual(notes[0].displayTitle, "旧版便签迁移测试")
        XCTAssertEqual(notes[0].cardBodyText, "正文第二行")
    }

    func testAppPreferencesClampsAndPersistsAllSettings() {
        let suiteName = "FuJianPrefsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: defaults)
        prefs.setEdgeSide(.right)
        prefs.setEdgeFraction(0.99)
        prefs.isPositionLocked = true
        prefs.screenStrategy = .followMouse
        prefs.seamDisplayMode = .plumBranch
        prefs.hoverOpenDelayMs = 1200
        prefs.themeMode = .xiaoxiang
        prefs.mountainDensity = .mist
        prefs.typographyMode = .kaiTi
        prefs.dueAlertStyle = .sundialGnomon

        XCTAssertEqual(prefs.anchor.edge, .right)
        XCTAssertEqual(prefs.anchor.fraction, 0.92, accuracy: 0.001)
        XCTAssertEqual(prefs.hoverOpenDelayMs, 800)
        XCTAssertEqual(SeamDisplayMode.allCases.count, 6)
        XCTAssertEqual(SeamDisplayMode.migrate("bookmarkTabs"), .plumBranch)

        let reloaded = AppPreferences(defaults: defaults)
        XCTAssertEqual(reloaded.anchor.edge, .right)
        XCTAssertTrue(reloaded.isPositionLocked)
        XCTAssertEqual(reloaded.screenStrategy, .followMouse)
        XCTAssertEqual(reloaded.seamDisplayMode, .plumBranch)
        XCTAssertEqual(reloaded.themeMode, .xiaoxiang)
        XCTAssertEqual(reloaded.mountainDensity, .mist)
        XCTAssertEqual(reloaded.typographyMode, .kaiTi)
        XCTAssertEqual(reloaded.dueAlertStyle, .sundialGnomon)
        XCTAssertEqual(DueAlertStyle.allCases.count, 5)

        // Verify dual visual style switching (Song Shanshui <-> Cartoon/Anime Kawaii & Manga)
        reloaded.selectVisualStyle(.anime)
        XCTAssertEqual(reloaded.visualStyle, .anime)
        reloaded.selectAnimeTheme(.manga)
        XCTAssertEqual(reloaded.animeThemeMode, .manga)
        XCTAssertEqual(reloaded.animeEdgeMode, .mangaSlash)
        XCTAssertEqual(reloaded.animePeekStyle, .mangaSpeech)
        XCTAssertEqual(reloaded.animeAlertStyle, .mangaAction)

        reloaded.selectAnimeTheme(.kawaii)
        XCTAssertEqual(reloaded.animeThemeMode, .kawaii)
        XCTAssertEqual(reloaded.animeEdgeMode, .catEars)
        XCTAssertEqual(reloaded.animePeekStyle, .washiSticker)
        XCTAssertEqual(reloaded.animeAlertStyle, .kawaiiBell)

        let persistedAnime = AppPreferences(defaults: defaults)
        XCTAssertEqual(persistedAnime.visualStyle, .anime)
        XCTAssertEqual(persistedAnime.animeThemeMode, .kawaii)
        XCTAssertEqual(NoteColor.qianjiang.displayName(for: .anime, animeMode: .kawaii), "草莓奶昔")
        XCTAssertEqual(NoteColor.qianjiang.displayName(for: .anime, animeMode: .manga), "热血绯红")
        XCTAssertEqual(NoteColor.qianjiang.displayName(for: .shanshui), "富春浅绛")
    }

    func testMarkdownImagesCheckboxesAndAttachmentsPersistCleanly() throws {
        let url = makeIsolatedNoteURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let store = NoteStore(fileURL: url, seedIfMissing: false)
        let savedRel = try XCTUnwrap(store.saveImageAttachment(Data([0x89, 0x50, 0x4E, 0x47]), fileExtension: "png"))
        XCTAssertTrue(savedRel.hasPrefix("attachments/img-"))
        let resolvedURL = try XCTUnwrap(store.resolveAttachmentURL(for: savedRel))
        XCTAssertTrue(FileManager.default.fileExists(atPath: resolvedURL.path))

        let md = """
        # 发布清单
        - [ ] 核验 Intel 架构
        - [x] 更新快捷面板
        ![架构截图](\(savedRel))
        """
        let note = store.addNote(content: md, groupID: "work")
        XCTAssertEqual(note.displayTitle, "发布清单")
        XCTAssertTrue(note.hasImages)
        XCTAssertEqual(note.imageReferences.count, 1)
        XCTAssertEqual(note.imageReferences[0].path, savedRel)

        let toggled = NoteText.toggleCheckbox(in: md, atLineIndex: 1)
        XCTAssertTrue(toggled.contains("- [x] 核验 Intel 架构"))

        let imageOnly = StickyNote(content: "![图片](\(savedRel))")
        XCTAssertEqual(imageOnly.displayTitle, "图片便笺")

        let defaults = TagGroup.defaultGroups()
        XCTAssertEqual(defaults.map { $0.displayName(for: .shanshui) }, ["案头", "待办", "灵感", "拾遗"])
        XCTAssertEqual(defaults.map { $0.displayName(for: .anime, animeMode: .kawaii) }, ["日常", "打卡", "脑洞", "随手贴"])
        XCTAssertEqual(defaults.map { $0.displayName(for: .anime, animeMode: .manga) }, ["主线", "任务", "脑洞", "速记"])

        let animeTagged = store.addNote(content: "新番分镜构思 #脑洞")
        XCTAssertEqual(store.resolvedGroup(for: animeTagged).id, "idea")
    }

    func testSemanticVersionAndGitHubReleaseChecksumParsing() throws {
        let v130 = try XCTUnwrap(SemanticVersion(parsing: "v1.3.0"))
        let v140 = try XCTUnwrap(SemanticVersion(parsing: "1.4.0"))
        let v1100 = try XCTUnwrap(SemanticVersion(parsing: "v1.10.0"))
        XCTAssertLessThan(v130, v140)
        XCTAssertLessThan(v140, v1100)
        XCTAssertEqual(v140.normalizedTag, "v1.4.0")

        let sums = """
        01d12d5819435463376a7b2fd535a476167f39d861e0ee046685d82e338cbf52  FuJian-v1.4.0-macOS-universal.dmg
        2bc21035fc77c0dad170f094b91b76d26b8c8e2e16e5c61888381008c67476d7  FuJian-v1.4.0-macOS-universal.zip
        """
        let zipHash = GitHubReleaseManifest.parseSHA256Checksum(
            from: sums,
            forAssetName: "FuJian-v1.4.0-macOS-universal.zip"
        )
        XCTAssertEqual(zipHash, "2bc21035fc77c0dad170f094b91b76d26b8c8e2e16e5c61888381008c67476d7")
    }
}
