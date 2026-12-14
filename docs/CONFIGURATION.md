# Configuration and troubleshooting

| Setting | Default | Effect |
| --- | --- | --- |
| `AzerothEvents.Enable` | `0` | Enables administrator event requests. Help and diagnostics remain available to administrators. |
| `AzerothEvents.AllowManualLifecycle` | `0` | Enables supported start/stop after all server-side policy checks. |
| `AzerothEvents.ManualEventIds` | `11` | Comma-separated list of up to 32 distinct decimal event IDs. The configured list intersects with the reviewed native identity set. An empty value permits no manual operations. |
| `AzerothEvents.AllowRestart` | `0` | Enables restart when manual lifecycle is enabled and an allowlisted event passes the restart policy. |
| `AzerothEvents.RefreshSeconds` | `30` | Addon refresh hint in seconds. Use `0` to disable periodic polling. Active values range from `5` to `300`. |

The core loads `modules/*.conf` beside the active server config. Keep the `[ModuleConf]` header and UTF-8 without BOM. The switches accept `0`, `1`, `false`, or `true`. A module settings validation failure disables all event operations and logs the invalid setting. An existing administrator can reload module values with `.reload config` and verify the applied result with `.azerothevents diagnostics`. Reopen the addon to refresh the handshake hint.

**Command unknown.** Confirm the executable includes this module and the account has administrator access. The core filters commands by security before calling handlers.

**Addon unavailable or request times out.** Check `.azerothevents v2 hello 1` as an administrator. A compatible response contains `HELLO` and `END`. Check the addon is enabled, the server configuration exists, and the realm chat checks accept administrator self-whispers.

**Start, stop, or restart unavailable.** Refresh the event and examine its restriction, the allowlist, and the applicable switches. A protected event can be active when its native controller started it.

**State changes after an operation.** Refresh after a native calendar check. Immediate manual calls preserve native timestamps.
