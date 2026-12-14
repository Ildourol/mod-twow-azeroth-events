import json
import re
import subprocess
import sys
import tempfile
import unittest
from collections import Counter
from pathlib import Path

from scripts.audit_events import parse_tuples


ROOT = Path(__file__).resolve().parents[1]


class CatalogueAuditTest(unittest.TestCase):
    def test_mysql_strings_and_statements(self):
        rows = parse_tuples(r"""
            INSERT INTO `events` VALUES (11,'A; (Festival), today'),
                (20,'Azeroth\'s Fall'), (21,'Winter''s Eve');
            INSERT INTO `events` VALUES (30,'Midsummer');
        """)
        self.assertEqual(rows, [
            ["11", "A; (Festival), today"], ["20", "Azeroth's Fall"],
            ["21", "Winter's Eve"], ["30", "Midsummer"],
        ])

    def test_stock_catalogue_matches_both_documents(self):
        data = json.loads((ROOT / "docs/event_catalogue_data.json").read_text(encoding="utf-8"))
        events = {entry["entry"]: entry for entry in data["events"]}
        self.assertEqual(data["game_event_count"], 97)
        self.assertEqual(len(events), 97)
        self.assertEqual((events[13]["disabled_base"], events[13]["disabled_effective"]), (0, 1))
        harvest = events[11]
        self.assertEqual(
            (harvest["description"], harvest["holiday"], harvest["hardcoded"], harvest["required_phase"],
             harvest["creature_add_count"], harvest["gameobject_add_count"], harvest["mail_count"]),
            ("Harvest Festival", 321, 0, 0, 26, 157, 0),
        )

        for doc in ("EVENT_CATALOGUE.md", "EVENT_SAFETY_MATRIX.md"):
            content = (ROOT / "docs" / doc).read_text(encoding="utf-8")
            entries = [int(value) for value in re.findall(r"^\|\s*(\d+)\s*\|", content, re.M)]
            self.assertEqual(Counter(entries), Counter(events.keys()), doc)

    def test_regeneration_matches_stock_snapshot(self):
        core = ROOT.parent / "tortoise-wow"
        if not (core / "sql/base/tw_world_game_event.sql").is_file():
            self.skipTest("Stock Tortoise source is not available")
        with tempfile.TemporaryDirectory() as path:
            output = Path(path) / "catalogue.json"
            subprocess.run(
                [sys.executable, str(ROOT / "scripts/audit_events.py"), "--core", str(core), "--output", str(output)],
                check=True, stdout=subprocess.DEVNULL,
            )
            self.assertEqual(
                output.read_bytes(), (ROOT / "docs/event_catalogue_data.json").read_bytes(),
            )


if __name__ == "__main__":
    unittest.main()
