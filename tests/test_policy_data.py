import json
import re
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

RECORD_RE = re.compile(
    r'\{\s*(\d+),\s*\'([A-E])\',\s*(true|false),\s*"([^"]+)",\s*"([^"]+)",\s*(\d+),\s*"([^"]*)"\s*\}'
)


class PolicyDataTest(unittest.TestCase):
    def test_module_loads_settings_before_becoming_ready(self):
        source = (ROOT / "src/AzerothEvents.cpp").read_text(encoding="utf-8")
        startup = re.search(r"void OnStartup\(\) override\s*\{(.*?)\n        \}", source, re.S)[1]
        self.assertIn("LoadSettings();", startup)
        self.assertLess(startup.index("LoadSettings();"), startup.index("ready = true;"))
        reload_hook = re.search(r"void OnAfterConfigLoad\(bool reload\) override\s*\{(.*?)\n        \}", source, re.S)[1]
        self.assertRegex(reload_hook, r"if \(reload\)\s+LoadSettings\(\);")

    def test_cpp_catalogue_matches_json_and_constraints(self):
        data = json.loads((ROOT / "docs/event_catalogue_data.json").read_text(encoding="utf-8"))
        json_events = {entry["entry"]: entry for entry in data["events"]}

        cpp_text = (ROOT / "src/EventCatalogue.cpp").read_text(encoding="utf-8")
        records = {}
        for m in RECORD_RE.finditer(cpp_text):
            eid = int(m.group(1))
            records[eid] = {
                "category": m.group(2),
                "allowRestart": m.group(3) == "true",
                "group": m.group(4),
                "origin": m.group(5),
                "parent": int(m.group(6)),
                "children": m.group(7),
            }

        self.assertEqual(set(records.keys()), set(json_events.keys()))
        self.assertEqual(len(records), 97)

        cat_counts = Counter(r["category"] for r in records.values())
        self.assertEqual(cat_counts, {"A": 5, "B": 33, "C": 26, "D": 29, "E": 4})

        manageable = [
            eid for eid, r in records.items()
            if r["category"] == "A"
            and json_events[eid]["disabled_effective"] == 0
            and json_events[eid]["hardcoded"] == 0
            and json_events[eid]["required_phase"] == 0
        ]
        self.assertEqual(sorted(manageable), [1, 10, 11, 12])

        restartable = [eid for eid in manageable if records[eid]["allowRestart"]]
        self.assertEqual(restartable, [10])
        for eid in manageable:
            self.assertEqual(records[eid]["parent"], 0)
            self.assertEqual(records[eid]["children"], "")
            self.assertEqual(json_events[eid]["mail_count"], 0)

        identity_rows = re.findall(r'\{\s*(\d+),\s*"([^"]+)",\s*(\d+),\s*(\d+),\s*(\d+)\s*\}', cpp_text)
        self.assertEqual([int(row[0]) for row in identity_rows], sorted(manageable))
        for eid, description, holiday, occurrence, duration in identity_rows:
            row = json_events[int(eid)]
            self.assertEqual((description, int(holiday), int(occurrence), int(duration)),
                             (row["description"], row["holiday"], row["occurence"], row["length"]))

        self.assertEqual(list(records), sorted(records), "Binary search requires sorted stock IDs")

        catalogue = (ROOT / "docs/EVENT_CATALOGUE.md").read_text(encoding="utf-8")
        matrix = (ROOT / "docs/EVENT_SAFETY_MATRIX.md").read_text(encoding="utf-8")
        for doc, category_column in ((catalogue, 15), (matrix, 3)):
            for line in doc.splitlines():
                row = line.split("|")
                if len(row) <= category_column or not row[1].strip().isdigit():
                    continue
                eid = int(row[1])
                self.assertEqual(row[category_column].strip()[0], records[eid]["category"], eid)

        for eid, r in records.items():
            self.assertRegex(r["group"], r"^[a-z0-9_]{1,20}$", f"Invalid group for {eid}")
            self.assertIn(r["origin"], ("unknown", "vanilla", "turtle"), f"Invalid origin for {eid}")
            if r["parent"] != 0:
                self.assertIn(r["parent"], records, f"Unknown parent {r['parent']} for {eid}")
            if r["children"]:
                child_ids = [int(c) for c in r["children"].split(",")]
                self.assertEqual(len(child_ids), len(set(child_ids)), f"Duplicate child for {eid}")
                for cid in child_ids:
                    self.assertIn(cid, records, f"Unknown child {cid} for {eid}")

    def test_protocol_records_fit_client_line_budget(self):
        source = (ROOT / "src/AzerothEvents.cpp").read_text(encoding="utf-8")
        description_limit = int(re.search(r"MaxDescriptionBytes = (\d+)", source)[1])
        prefix = "AZEROTHEVENTS|2|2147483647|"
        widest_row = f"{prefix}INFO|65535|1|1|A|7|{'x' * 20}|1|unknown|{'x' * description_limit}"
        self.assertLessEqual(len(widest_row.encode("utf-8")), 255)

        policy = (ROOT / "src/EventCatalogue.cpp").read_text(encoding="utf-8")
        for match in RECORD_RE.finditer(policy):
            origin, children = match[5], match[7]
            fields = f"1|255|9223372036854775807|9223372036854775807|4294967295|4294967295|{origin}|65535|{children}|"
            self.assertLess(len(fields), 220, match[1])
            self.assertLessEqual(len(f"{prefix}DETAIL|" + fields.ljust(220)), 255)


if __name__ == "__main__":
    unittest.main()
