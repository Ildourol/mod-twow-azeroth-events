# Project roles

Use the development environment's existing delegate facility. Assign only the needed roles, with an explicit reference SHA, editable file scope, command limits, and expected evidence. Two workers can cover several specializations without introducing extra master threads.

| Role | Ownership and acceptance evidence |
| --- | --- |
| Lead architect | Coordinates scopes, approves integration, reconciles source evidence, owns requirements, decisions, and handoff. |
| Core compatibility | Verifies public APIs, command and script registration, processing threads, and branch differences. Records exact paths, signatures, and Git revisions. |
| Event lifecycle | Traces every allowed event through native schedule evaluation, mutation and cleanup. Inspects parent and child relationships, phase and persistence, and native side effects. |
| C++ module | Owns module registration, config, catalogue, command protocol, lifecycle binding, auditing and the normal CMake entry point. |
| Vanilla addon | Owns the TOC, event callbacks, supported Lua/frame APIs, private transport, UI and state validation. Verifies against local Vanilla examples. |
| Database and persistence | Audits `game_event`, native associations, status, and saved variables using read-only sources. Produces reproducible counts and validates mutating assumptions with realm overrides. |
| Security and permissions | Reviews authorization on server, threat paths from forged/stale addon input, protected events, request limits, and auditing. |
| QA and regression | Validates exact source snapshots, build outcomes, protocol errors, scheduler behavior, fresh install and two-branch compatibility. Uses disposable realm state for mutations. |
| Documentation and release | Owns user install/removal docs, scope and changes, licensing, development status, and handoff. Reports limits from actual evidence. |

During Prompt 2, the Codex lead owned server integration and final verification, the Codex addon agent owned the Vanilla client, and the Antigravity agent owned catalogue and lifecycle research. A separate ChatGPT delegation provider was unavailable. Consult [AGENTS.md](../AGENTS.md) for shared project restrictions.
