#!/usr/bin/env python3
"""
Audit game_event and related tables from tortoise-wow SQL dumps.
Read-only against tortoise-wow; outputs summary and JSON data artifact.
"""
import argparse
import json
import pathlib
import re
from collections import defaultdict

PROJECT_ROOT = pathlib.Path(__file__).resolve().parents[1]


def parse_tuples(sql_text: str) -> list[list[str]]:
    rows = []
    statement = r"INSERT INTO `[^`]+` VALUES\s*((?:'(?:\\.|''|[^'\\])*'|[^';])*)\s*;"
    for m in re.finditer(statement, sql_text):
        s = m.group(1).strip()
        i = 0
        n = len(s)
        while i < n:
            if s[i] == "(":
                i += 1
                fields = []
                while i < n:
                    while i < n and s[i] in " \t\r\n":
                        i += 1
                    if i < n and s[i] == "'":
                        i += 1
                        val = []
                        while i < n:
                            if s[i] == "\\" and i + 1 < n:
                                val.append(s[i + 1])
                                i += 2
                            elif s[i] == "'":
                                i += 1
                                if i < n and s[i] == "'":
                                    val.append("'")
                                    i += 1
                                else:
                                    break
                            else:
                                val.append(s[i])
                                i += 1
                        fields.append("".join(val))
                    else:
                        start = i
                        while i < n and s[i] not in ",)":
                            i += 1
                        fields.append(s[start:i].strip())
                    while i < n and s[i] in " \t\r\n":
                        i += 1
                    if i < n and s[i] == ",":
                        i += 1
                    elif i < n and s[i] == ")":
                        i += 1
                        break
                rows.append(fields)
            else:
                i += 1
    return rows


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--core", type=pathlib.Path, default=PROJECT_ROOT.parent / "tortoise-wow")
    parser.add_argument("--output", type=pathlib.Path, default=PROJECT_ROOT / "docs" / "event_catalogue_data.json")
    args = parser.parse_args()
    sql = args.core / "sql"
    base = sql / "base"
    ge_rows = parse_tuples((base / "tw_world_game_event.sql").read_text(encoding="utf-8"))
    gec_rows = parse_tuples((base / "tw_world_game_event_creature.sql").read_text(encoding="utf-8"))
    gecd_rows = parse_tuples((base / "tw_world_game_event_creature_data.sql").read_text(encoding="utf-8"))
    geg_rows = parse_tuples((base / "tw_world_game_event_gameobject.sql").read_text(encoding="utf-8"))
    gem_rows = parse_tuples((base / "tw_world_game_event_mail.sql").read_text(encoding="utf-8"))
    geq_rows = parse_tuples((base / "tw_world_game_event_quest.sql").read_text(encoding="utf-8"))

    cre_pos = defaultdict(int)
    cre_neg = defaultdict(int)
    for guid, ev in gec_rows:
        e = int(ev)
        if e >= 0:
            cre_pos[e] += 1
        else:
            cre_neg[-e] += 1

    cd_cnt = defaultdict(int)
    for r in gecd_rows:
        cd_cnt[int(r[6])] += 1

    go_pos = defaultdict(int)
    go_neg = defaultdict(int)
    for guid, ev in geg_rows:
        e = int(ev)
        if e >= 0:
            go_pos[e] += 1
        else:
            go_neg[-e] += 1

    mail_cnt = defaultdict(int)
    for r in gem_rows:
        mail_cnt[abs(int(r[0]))] += 1

    quest_cnt = defaultdict(int)
    for q, ev in geq_rows:
        quest_cnt[int(ev)] += 1

    # This is the single game_event update in the audited world migration set.
    # Read its assigned values so other revisions do not inherit an assumed flag.
    migration = sql / "database_updates" / "world" / "20260905183441_world.sql"
    updated_disabled = {}
    if migration.exists():
        disable_update = re.search(r"UPDATE\s+`game_event`\s+SET\s+`disabled`\s*=\s*([01])\s+WHERE\s+`entry`\s*=\s*(\d+)\s*;",
                                   migration.read_text(encoding="utf-8"), re.IGNORECASE)
        if not disable_update:
            parser.error(f"Unexpected game_event update in {migration}")
        updated_disabled[int(disable_update[2])] = int(disable_update[1])

    events = []
    for r in sorted(ge_rows, key=lambda x: int(x[0])):
        eid = int(r[0])
        disabled_base = int(r[8])
        disabled_effective = updated_disabled.get(eid, disabled_base)
        events.append({
            "entry": eid,
            "start_time": r[1],
            "end_time": r[2],
            "occurence": int(r[3]),
            "length": int(r[4]),
            "holiday": int(r[5]),
            "description": r[6],
            "hardcoded": int(r[7]),
            "disabled_base": disabled_base,
            "disabled_effective": disabled_effective,
            "required_phase": int(r[9]),
            "creature_add_count": cre_pos[eid],
            "creature_remove_count": cre_neg[eid],
            "creature_data_count": cd_cnt[eid],
            "gameobject_add_count": go_pos[eid],
            "gameobject_remove_count": go_neg[eid],
            "mail_count": mail_cnt[eid],
            "quest_count": quest_cnt[eid],
        })

    summary = {
        "game_event_count": len(events),
        "game_event_creature_count": len(gec_rows),
        "game_event_creature_data_count": len(gecd_rows),
        "game_event_gameobject_count": len(geg_rows),
        "game_event_mail_count": len(gem_rows),
        "game_event_quest_count": len(geq_rows),
        "events": events,
    }

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")

    print(f"game_event rows: {len(events)}")
    print(f"game_event_creature rows: {len(gec_rows)}")
    print(f"game_event_creature_data rows: {len(gecd_rows)}")
    print(f"game_event_gameobject rows: {len(geg_rows)}")
    print(f"game_event_mail rows: {len(gem_rows)}")
    print(f"game_event_quest rows: {len(geq_rows)}")
    print("---")
    for ev in events:
        print(
            f"{ev['entry']:3d} | {ev['description']:55s} | hc={ev['hardcoded']} dis={ev['disabled_base']}->{ev['disabled_effective']} ph={ev['required_phase']} hol={ev['holiday']:3d} occ={ev['occurence']:7d} len={ev['length']:10d} | cre=+{ev['creature_add_count']}/-{ev['creature_remove_count']} cd={ev['creature_data_count']} go=+{ev['gameobject_add_count']}/-{ev['gameobject_remove_count']} q={ev['quest_count']}"
        )


if __name__ == "__main__":
    main()
