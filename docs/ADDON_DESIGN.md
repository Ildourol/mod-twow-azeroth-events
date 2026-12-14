# AzerothEvents addon design

AzerothEvents targets the Turtle WoW 1.18.1 client. It opens through `/azerothevents` or the minimap button. The interface uses stock frame textures, a fixed list-row pool, a details panel, and the client's native confirmation dialog. [Addon user guide](ADDON_USER_GUIDE.md)

## Client architecture

- `Protocol.lua` validates private system-chat responses against the version, request ID, operation, field ranges, page order, and completion record. A successful mutation also requires the expected operation-specific result code and confirmed active flag. The handshake requires v2. A v1-only server may time out because it lacks the v2 command.
- `Core.lua` manages one outstanding request and a job that sequences its pages at least 350 ms apart. Catalogue and active views apply a complete server snapshot only at the end of pagination. Detail and mutation frames update confirmed state only after the terminal record. A timeout disables mutations until the catalogue or active view is refreshed. The client never retries a mutation automatically.
- `UI.lua` renders the scrollable list, details, controls, confirmation dialogs, and preferences. Search, filters, and stable sorting run on the loaded snapshot. Search matches event name, numeric ID, category, and safety text. Type and origin filters read explicit server fields. Timestamp formatting uses the client's `date` function when available and falls back to the server's Unix-seconds value.
- `Localization.lua` holds interface text. SavedVariables retains preferences, favorite IDs, the window location, and the request sequence. Responses, snapshots, and history stay in memory. An unavailable favorite remains a saved preference and does not create an event row.

Visible views refresh on demand and optionally on an interval, using the realm's handshake value as a minimum. Server value zero disables periodic refresh. Hidden windows send no scheduled requests. A mutation that was already sent can still complete when the window is hidden. Reopening while it is in flight waits for the response or timeout and then renegotiates before restoring controls. Native scheduler transitions and changes by other operators become visible as the next completed active or catalogue snapshot arrives. All control availability and confirmations are advisory in the addon. The server independently checks every operation.

The client uses interface marker `11200`, classic `CreateFrame` templates, and callback globals `this`, `event` and `arg1`. Local sibling addons supply examples of self-whisper commands, `CHAT_MSG_SYSTEM`, minimap frames, draggable windows, mouse wheel integration, and built-in confirmation. The AzerothEvents implementation uses independent module source. [Turtle Collections](../../mod-twow-collections/addon/Turtle_Collections/Turtle_Collections.lua), [Azeroth Friend UI](../../mod-twow-azeroth-friend/addon/AzerothFriendUI/AzerothFriendUI.lua)

## Validation and release checks

The interpreted Lua 5.1 harness exercises v2 negotiation, request-framing bounds, ordered and conflicting pages, guarded mutations, confirmation and cancellation, authoritative results, dispatch errors, stale-state recovery, reopen during a mutation, hidden-window polling, favorites, active view, and history. The tests mock Vanilla frame APIs. Layout, TOC loading, system-message delivery, focus, minimap placement, and confirmations still require a real Turtle WoW 1.18.1 client and disposable realm.

```powershell
python -c "from lupa.lua51 import LuaRuntime; r=LuaRuntime(); r.execute('dofile([[tests/addon_foundation.lua]])')"
```

[Protocol contract](ADDON_PROTOCOL.md)
