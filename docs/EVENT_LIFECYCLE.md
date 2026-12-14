# Event lifecycle

Every operation begins with a live administrator session, a valid native row, and fresh server state. Mutation additionally requires the manual lifecycle switch, an explicitly allowed reviewed identity, effective native enablement, phase zero, no native hardcoded or registered C++ event handler, and the operation-specific capability. The original core `game_event` data remains authoritative. See [the safety matrix](EVENT_SAFETY_MATRIX.md) for audited candidates and exclusions.

| Operation | Native effect | Confirmation |
| --- | --- | --- |
| Start | `StartEvent(id, false, false)` | The event was initially inactive and is active after the call. |
| Stop | `StopEvent(id, false)` | The event was initially active and is inactive after the call. |
| Restart | For stock Children's Week only, stop, confirm inactive, recheck restart eligibility, then call start. | Both transitions must be observed. If the second step fails, the response exposes the current inactive state. |

Calls are serialized on the world thread. Per-account rate limits and recent request IDs suppress accidental repeat effects. A distinct request observes fresh state before deciding whether work is needed. The core applies spawns, quest-availability changes, announcements if configured, and the ordinary `game_event_status` character database marker. The module has no SQL writes of its own.

The native scheduler can stop an out-of-window start or restart an in-window stop at its next check. The module leaves `overwrite=false` on both calls. The built-in `.event` commands retain their existing calendar and enablement semantics. `GameEventMgr::Initialize` reloads the schedule on server restart and uses the active marker from the character database for its ordinary mail-resume behavior. Module history, rate state, and replay IDs are process-local.

## Operations deliberately unavailable

- Hardcoded controllers drive persisted or staged state and do not have a uniform safe lifecycle. Progression and internal rows are visible for inspection. This includes all AQ war stages and the Scourge and Elemental invasion groups.
- Temporary enablement cannot restore all native side effects. `EnableEvent` can call a hardcoded controller's `Disable` or invoke `StopEvent(id, true)` for a regular event. Leaving `updateDB=false` does not prevent those side effects or guarantee schedule restoration.
- Management-layer scheduling is unavailable. Holding future operations against the native calendar would require either repeatedly applying state or changing a loaded schedule. Calendar-compatible requests would ordinarily be performed by the native scheduler already. The module preserves original scheduling, exposes its loaded fields, and permits immediate reviewed operations only.
- A confirmed flag is an immediate observation. Live spawn propagation, related loot conditions, and external custom Eluna or DB behavior need disposable-realm checks.
