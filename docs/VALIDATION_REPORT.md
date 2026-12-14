# Final validation report

## Source baseline

`1181dev` is `a4972d9a8e4e6a6233cf7292becb6997e3335aa5`. `origin/main` is `48cb227f2cb698920dc2f60eeadd6546243eb75e`. The TortoiseBots reference is `d12b858ff53da1b70a39b487738b78227255d4a1`. The module checkout started with an unborn `main` and untracked Prompt 1 and 2 work. Both reference working trees were clean. Comparison covered module registration, chat dispatch, native lifecycle, event data and configuration. [Core API audit](CORE_API_AUDIT.md)

## Executed and blocked checks

| ID | Check | Status | Evidence |
| --- | --- | --- | --- |
| SRC-01 | Stock catalogue and policy review | PASS | 97 stock registrations, two inventories, safety class counts and runtime identities checked by the Python suite. This is source evidence. |
| SRC-02 | Workspace module port audit | PASS | `python ../tools/audit_module_port.py <module>` reported zero errors and one generic warning about an optional CMake hook. The target core discovers modules from `src/`. |
| UI-01 | Vanilla protocol and mocked client | PASS | Lua 5.1 suite tests reading, confirmation, request ordering, stale responses, invalid input, refresh and persisted settings. |
| RT-01 | Clean realm startup and config reload | BLOCKED | No disposable realm with isolated auth, character and world databases was supplied. Follow the [test plan](TEST_PLAN.md) with an approved realm. |
| RT-02 | Native start/stop, restart and original content fidelity | BLOCKED | Requires the disposable realm and administrator character. Record native state, stock objects/quests and database baseline before and after each supported operation. |
| RT-03 | Progression, permissions and transport abuse | BLOCKED | Requires scoped administrator and non-administrator accounts on the disposable realm. Exercise direct commands, addon traffic and core command-table rejection. |
| RT-04 | Turtle WoW 1.18.1 client UI and transport | BLOCKED | No authorized test client was supplied. Test the extracted addon on 1.18.1 against the isolated realm. |
| RT-05 | Runtime with TortoiseBots present | BLOCKED | No authorized realm with the supplied bot engine was available. Source review confirms no module dependency. |
| RT-06 | Scheduling and native database migrations | NOT APPLICABLE | The module has no delayed requests, persistence, or migrations. |
| PKG-01 | Archive extraction and SHA-256 verification | PASS | The packaging script verified both archives against every source file and generated the manifest and checksums. |

## Defect register

| ID | Severity | Finding and handling |
| --- | --- | --- |
| D-01 | High | Prompt 1 called protected `ChatHandler::GetAccountId`. Prompt 2 switched to the public `WorldSession::GetAccountId`. Verify against the final native build matrix. |
| D-02 | Medium | Reopening the window during an in-flight mutation could leave controls usable without a fresh handshake. Prompt 3 queues the reconnect and holds controls until state is refreshed. Lua regression passed. |
| D-03 | Medium | Mutation success previously accepted a mismatched success code. Prompt 3 validates the code against the operation. Lua regression passed. |
| D-04 | Low | A transport send error could be overwritten by a cooldown message; the name cache retained older snapshot entries. Prompt 3 preserves the send result and bounds names to the latest snapshot. Lua regression passed. |
| D-05 | High | The initial core config callback precedes module script registration. Prompt 3 loads settings in `OnStartup` before enabling requests and uses the config hook for reloads. The source regression passed. A disposable realm startup remains unverified. |

## Reproduction

```powershell
python -m unittest discover -s tests -p 'test_*.py' -v
python -c "from lupa.lua51 import LuaRuntime; LuaRuntime().execute('dofile([[tests/addon_foundation.lua]])')"
python scripts/package_release.py
```

The package script reads the addon version and its file order from the TOC, extracts both ZIPs to a temporary directory, compares each extracted file against the source, and writes a version manifest and SHA-256 digests. Native compiler evidence and final release gates are recorded separately from these interpreted checks.

## Native build matrix

The delegated Windows x64 Ninja Release matrix targets the static module on both pinned branches, with Eluna and TortoiseBots absent. It uses the existing MSVC Build Tools and vcpkg-provided ACE. Build evidence must match the final `src/` snapshot, including the startup settings fix. The historical Prompt 1 object result predates this snapshot. Final native build evidence is pending.

| Target | Status |
| --- | --- |
| `1181dev` static module and `mangosd` | BLOCKED pending results from the delegated build. |
| `origin/main` static module and `mangosd` | BLOCKED pending results from the delegated build. |

## Release gates

| Gate | Result |
| --- | --- |
| Original-event fidelity and native schedule preservation | PASS at source level. Calls use native lifecycle without overwrite. Observable spawn and schedule regression tests require RT-02. |
| Core and bot independence | PASS at source level. Reference worktrees were clean and the module has no bot dependencies. |
| Catalogue and conservative capabilities | PASS at source and interpreted test level. The stock matrix records 5 A, 33 B, 26 C, 29 D, and 4 E rows. Start and stop are each available for 4 source-reviewed candidates, restart for 1, and delayed scheduling for 0. |
| On-demand management, progression and security under live traffic | BLOCKED by RT-02 and RT-03. No live result is claimed from the source audit or mock tests. |
| Client compatibility | Lua 5.1 mocked suite PASS. Actual client BLOCKED by RT-04. |
| First installation, removal, and rollback | Source instructions and package layout PASS. Live test BLOCKED by RT-01. |
| Documentation and distribution | PASS. Local licensed source/addon ZIPs were extracted and verified with generated SHA-256 digests. |

**Readiness:** release candidate, validation incomplete. Use the local archives for validation. No target is certified for live deployment.
