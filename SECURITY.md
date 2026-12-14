# Security

Lifecycle authorization belongs to the server handler. Report issues privately to the realm or module maintainer through an established private channel. Include module/core revisions, the applicable configuration, expected behavior, and a minimal sanitized reproduction. Keep account identifiers, credentials, and production database contents out of public reports.

Every command requires an administrator session after the core command table. Versioned requests validate sizes and numeric bounds, and lifecycle commands are independently rate-limited with recent request IDs remembered per account. The module applies its reviewed event policy after the permission check. Recent module history sent to the addon contains event IDs and result codes. Account identifiers appear only in server logs.

| Threat | Control and verification boundary |
| --- | --- |
| Ordinary player, altered addon or SavedVariables | The handler checks native session security before it accesses module state. Client text, version, preferences and capability flags confer no permission. The native chat entry point and altered core command-table cases still need live testing. |
| Forged or replayed response | Private system messages use a request ID, exact record grammar and an end marker. The addon requires matching event and operation results before confirming a mutation. Live client delivery remains unverified. |
| Duplicate or competing administrator calls | World-thread dispatch serializes commands. Each call checks fresh state, recent admitted mutation IDs and rate limits. Account request entries expire on later request processing; server restart clears replay state. Existing native command handlers retain their independent behavior. |
| Protected event with misleading configuration | The configuration allowlist intersects with the audited identity guard. Hardcoded, disabled, progression, dependent and unreviewed rows cannot acquire a mutation capability through the allowlist. External realm Lua and database overrides require independent review. |

If the module behaves unexpectedly on a realm, set `AzerothEvents.AllowManualLifecycle = 0` and reload the core configuration. Set `AzerothEvents.Enable = 0` to disable discovery and status as well. Existing core command access is administered separately by the realm operator.
