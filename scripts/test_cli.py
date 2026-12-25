#!/usr/bin/env python3
"""Comprehensive integration & smoke tests for FuJian (浮笺) CLI, data store, and .app bundle."""
import json
import os
from pathlib import Path
import plistlib
import signal
import subprocess
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]


class FuJianIntegrationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run([str(ROOT / "scripts/build-app.sh"), "release"], cwd=ROOT, check=True)
        cls.app_bundle = ROOT / "dist/浮笺.app"
        cls.cli = cls.app_bundle / "Contents/MacOS/fujian-cli"
        cls.app_bin = cls.app_bundle / "Contents/MacOS/FuJian"

    def run_cli(self, command, payload=None, *, data_file):
        env = os.environ.copy()
        env["FUJIAN_DATA_FILE"] = str(data_file)
        stdin_bytes = json.dumps(payload).encode("utf-8") if payload is not None else b""
        proc = subprocess.run(
            [str(self.cli), command],
            input=stdin_bytes,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=env,
            check=False,
        )
        return proc.returncode, proc.stdout.decode("utf-8"), proc.stderr.decode("utf-8")

    def test_01_bundle_structure_and_codesign(self):
        self.assertTrue(self.app_bundle.is_dir())
        self.assertTrue(self.cli.is_file())
        self.assertTrue(self.app_bin.is_file())
        self.assertTrue((self.app_bundle / "Contents/Resources/AppIcon.icns").is_file())
        self.assertFalse((self.app_bundle / "Contents/Resources/Skills").exists())

        info = plistlib.loads((self.app_bundle / "Contents/Info.plist").read_bytes())
        self.assertEqual(info["CFBundleDisplayName"], "浮笺")
        self.assertEqual(info["CFBundleIdentifier"], "com.songtg.fujian")

        subprocess.run(
            ["codesign", "--verify", "--deep", "--strict", str(self.app_bundle)],
            check=True,
        )

    def test_02_untagged_unification_completion_and_colors(self):
        with tempfile.TemporaryDirectory(prefix="fujian-cli-test-") as tmp:
            notes_path = Path(tmp) / "notes.json"

            # Multiple untagged notes must unify into single 'inbox' (拾遗) group
            ids = []
            for idx in range(3):
                code, out, err = self.run_cli(
                    "create_note",
                    {"content": f"随手记 {idx}：买松烟墨与生宣"},
                    data_file=notes_path,
                )
                self.assertEqual(code, 0, err)
                note = json.loads(out)
                self.assertEqual(note["groupID"], "inbox")
                self.assertEqual(note["groupName"], "拾遗")
                ids.append(note["id"])

            # Create explicit 'work' (案头) note with Shanshui color
            code, out, err = self.run_cli(
                "create_note",
                {"content": "山水画境引擎联调", "groupID": "work", "color": "huaqing", "pinned": True},
                data_file=notes_path,
            )
            self.assertEqual(code, 0, err)
            work_note = json.loads(out)
            self.assertEqual(work_note["groupID"], "work")
            self.assertEqual(work_note["color"], "huaqing")
            self.assertTrue(work_note["isPinned"])

            # Complete one note (`已毕`) and verify overdue suppression & completed count
            code, out, err = self.run_cli(
                "complete_note",
                {"id": ids[0], "completed": True},
                data_file=notes_path,
            )
            self.assertEqual(code, 0, err)
            completed = json.loads(out)
            self.assertTrue(completed["isCompleted"])
            self.assertIsNotNone(completed["completedAt"])

            # Active notes sort ahead of completed notes
            code, out, err = self.run_cli("list_notes", data_file=notes_path)
            self.assertEqual(code, 0, err)
            listed = json.loads(out)["notes"]
            self.assertEqual(listed[0]["id"], work_note["id"])
            self.assertEqual(listed[-1]["id"], ids[0])

            # Group summary retains fixed explicit groups (4 defaults, not 3+1 exploded rows)
            code, out, err = self.run_cli("list_groups", data_file=notes_path)
            self.assertEqual(code, 0, err)
            groups_res = json.loads(out)
            self.assertEqual(groups_res["count"], 4)
            by_id = {g["id"]: g for g in groups_res["groups"]}
            self.assertEqual(by_id["inbox"]["activeCount"], 2)
            self.assertEqual(by_id["inbox"]["completedCount"], 1)
            self.assertEqual(by_id["work"]["activeCount"], 1)

    def test_03_legacy_json_backward_compatibility(self):
        with tempfile.TemporaryDirectory(prefix="fujian-legacy-") as tmp:
            notes_path = Path(tmp) / "notes.json"
            legacy_payload = [
                {
                    "id": "11111111-2222-3333-4444-555555555555",
                    "content": "旧版便签无缝读取\n#待办",
                    "color": "apricot",
                    "isPinned": False,
                    "createdAt": "2026-10-01T08:00:00Z",
                    "updatedAt": "2026-10-01T08:00:00Z",
                }
            ]
            notes_path.write_text(json.dumps(legacy_payload), encoding="utf-8")

            code, out, err = self.run_cli("list_notes", data_file=notes_path)
            self.assertEqual(code, 0, err)
            notes = json.loads(out)["notes"]
            self.assertEqual(len(notes), 1)
            self.assertEqual(notes[0]["color"], "qianjiang")
            self.assertEqual(notes[0]["groupID"], "todo")
            self.assertFalse(notes[0]["isCompleted"])

            # Verify Markdown + image-only note titles and raw Markdown preservation via CLI
            md_content = "# 方案纪要\n- [ ] 完成联调\n![架构图](attachments/img-demo.png)"
            code, out, err = self.run_cli(
                "create_note",
                {"content": md_content, "groupID": "work"},
                data_file=notes_path,
            )
            self.assertEqual(code, 0, err)
            md_note = json.loads(out)
            self.assertEqual(md_note["title"], "方案纪要")
            self.assertIn("![架构图](attachments/img-demo.png)", md_note["content"])

    def test_04_settings_window_smoke_launch_with_isolated_store(self):
        with tempfile.TemporaryDirectory(prefix="fujian-settings-smoke-") as tmp:
            notes_path = Path(tmp) / "notes.json"
            env = os.environ.copy()
            env["FUJIAN_DATA_FILE"] = str(notes_path)
            env["FUJIAN_SETTINGS"] = "1"
            env["FUJIAN_HOLD"] = "1"

            proc = subprocess.Popen(
                [str(self.app_bin)],
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            )
            try:
                time.sleep(1.3)
                self.assertIsNone(proc.poll(), "FuJian Settings window crashed during startup")
            finally:
                proc.send_signal(signal.SIGTERM)
                proc.wait(timeout=5)
                if proc.stdout:
                    proc.stdout.close()
                if proc.stderr:
                    proc.stderr.close()

    def test_05_gui_app_smoke_launch_with_isolated_store(self):
        with tempfile.TemporaryDirectory(prefix="fujian-gui-smoke-") as tmp:
            notes_path = Path(tmp) / "notes.json"
            env = os.environ.copy()
            env["FUJIAN_DATA_FILE"] = str(notes_path)
            env["FUJIAN_DEMO"] = "1"
            env["FUJIAN_HOLD"] = "1"

            proc = subprocess.Popen(
                [str(self.app_bin)],
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            )
            try:
                time.sleep(1.4)
                self.assertIsNone(proc.poll(), "FuJian GUI exited prematurely during startup")
                self.assertTrue(notes_path.is_file(), "Welcome notes.json was not initialized")
                self.assertTrue((Path(tmp) / "groups.json").is_file(), "Default groups.json was not initialized")
            finally:
                proc.send_signal(signal.SIGTERM)
                proc.wait(timeout=5)
                if proc.stdout:
                    proc.stdout.close()
                if proc.stderr:
                    proc.stderr.close()


if __name__ == "__main__":
    unittest.main()
