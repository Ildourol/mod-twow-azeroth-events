# Test plan

## Offline checks

- Run `python scripts/audit_events.py` and `python -m unittest discover -s tests -p 'test_*.py'`. Check stock row alignment and policy identities. Review the Children's Week quest-only tuple and associations, the Harvest Festival spawn evidence, and the Elemental Invasion disabled migration.
- Run `lua5.1 tests/addon_foundation.lua` from the module root, or `python -c "from lupa.lua51 import LuaRuntime; LuaRuntime().execute('dofile([[tests/addon_foundation.lua]])')"`. The harness exercises v2 protocol records and client controls using mocked Vanilla APIs. A client smoke test remains necessary.
- Compile the module through the host target. Record core commit, compiler, static loader, object results and complete link separately. Repeat on the tested `origin/main` revision before claiming binary support.
- Check Git status on `tortoise-wow` and `TortoiseBots`, including untracked files. Confirm the module contains all changes and uses no world SQL or client patches.

## Disposable realm and Turtle WoW 1.18.1

| Scenario | Expected observation |
| --- | --- |
| Startup and config reload | Core loads the defaults, reports valid event count, and applies the complete settings set. Invalid booleans, refresh intervals and duplicate allowlist values disable event operations. Check good reload after the invalid one. |
| Module off | Valid protocol requests return disabled status with a terminal record. No event state change. |
| Read-only mode | Administrator can page and inspect. Start and stop return an error. Disabled, protected and unsupported rows show no eligible operations. |
| Authorization | Player and moderator fail list, info, start and stop. Try direct chat, self-whisper, and a disposable DB command-table security override to exercise the handler check. Test server without addon. |
| Bounds and malformed traffic | Try unknown IDs, zero, signed or oversized integers, unknown operations, unsupported protocol versions, extra tokens, duplicate mutation IDs, and fast repeats. Native state is unchanged on rejection. No public chat from the addon. |
| Native event `11` | Verify allowlisted start and stop through commands and addon. Check already-active/inactive feedback, state confirmation, original spawn/despawn, native scheduler re-assertion, and restart denial. |
| Native event `10` | Opt into `10` and restart. Test active-state requirement, quest availability, preserved quest completion and rewards, both observed transitions, duplicate rejection, and disabled restart setting. |
| External changes and history | Change native state with existing core commands on the disposable realm. Verify the addon observes it on refresh and module history remains limited to its own actions, capped at 64 entries. |
| Protected, hardcoded, phase-gated and internal rows | Query status and attempt only blocked calls on the disposable realm. Verify before/after state and the rejection without advancing progression. |
| Addon without server | Opening the window and refreshing time out with a status message. Test older v1 module, v2 handshake, reload, refresh, malformed records, incomplete pages, late responses, and the absence of optimistic state changes. |
| Runtime compatibility | Repeat both branches with the 1.18.1 client. Include sessions with and without TortoiseBots or Eluna when those configurations are supported. |

Never point activation tests at a production realm. Save sanitized counts, observed flags, and logs with each test run.
