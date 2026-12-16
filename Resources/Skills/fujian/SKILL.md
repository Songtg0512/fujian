---
name: fujian
description: Read, search, create, complete, categorize, and update local sticky notes in FuJian (浮笺) on macOS through its bundled fujian-cli.
---

# 浮笺 (FuJian) Local Notes Skill

Use `./scripts/fujian` (installed next to this `SKILL.md`) to manage the user's local sticky notes in **浮笺 (FuJian)**. All commands read and write the shared local JSON store (`~/Library/Application Support/FuJian/notes.json` and `groups.json`) with file locking; the running app automatically hot-reloads external changes.

## Commands

Run one command per invocation. `list_notes` and `list_groups` take no stdin; all other commands read a single JSON object from `stdin` and output one JSON line on `stdout`.

| Command | Stdin JSON | Description |
| --- | --- | --- |
| `list_notes` | *(none)* | List all notes sorted by pinned & creation date |
| `list_groups` | *(none)* | List explicit tag groups (`案头`, `待办`, `灵感`, `拾遗`, custom groups) and note counts |
| `get_note` | `{"id": "<UUID>"}` | Read a single note by UUID |
| `search_notes` | `{"query": "keyword"}` | Search notes by content, title, group, or `#tag` |
| `create_note` | `{"content": "...", "groupID"?: "work", "color"?: "yuanshan", "pinned"?: false, "dueAt"?: "ISO-8601"}` | Create a new note |
| `update_note` | `{"id": "<UUID>", "content"?: "...", "groupID"?: "...", "color"?: "...", "pinned"?: true, "completed"?: true, "dueAt"?: "ISO-8601 or null"}` | Update fields of an existing note |
| `complete_note` | `{"id": "<UUID>", "completed"?: true}` | Mark a note completed (`已毕`, defaults to `true`) or uncompleted |
| `delete_note` | `{"id": "<UUID>"}` | Delete a note immediately |

Valid Shanshui colors: `nongmo` (松烟纯墨), `yuanshan` (远山青黛), `huaqing` (寒林花青), `shilv` (烟竹石绿), `qianjiang` (富春浅绛), `sumo` (宿墨云灰).
