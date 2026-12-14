# Azeroth Events command protocol v2

The addon uses `SendChatMessage(command, "WHISPER", nil, UnitName("player"))`. Tortoise parses the command before ordinary whisper routing and sends replies as session-local `CHAT_MSG_SYSTEM` messages. Commands require an in-game `SEC_ADMINISTRATOR` session. A core-level permission rejection can arrive as unstructured chat. Standard players whose commands are declined only whisper to themselves. [Core chat receive path](../../tortoise-wow/src/game/Handlers/ChatHandler.cpp), [core command and system-message path](../../tortoise-wow/src/game/Chat/Chat.cpp)

```text
.azerothevents v2 <operation> <request-id> [value]
AZEROTHEVENTS|2|<request-id>|<kind>|<payload>
```

Canonical unsigned decimal request IDs range from 1 to 2147483647. Event IDs are 1 to 65535. Catalogue cursors are 0 to 65535. History cursors may be 0 to 4294967295. `0` begins a new collection. The server bounds input to 96 bytes after the command name and responses to at most 255 bytes. Native descriptions are stripped of in-band pipes and control characters and limited to 160 UTF-8 bytes without cutting a code point.

| Request | `value` | Reply before `END` |
| --- | --- | --- |
| `hello` | omitted | `HELLO` with `<serverEpoch>\|<refreshSeconds>`. A refresh hint of zero disables polling. |
| `list`, `refresh` | catalogue cursor | `META` then `ROW` records in ascending ID order. |
| `active` | catalogue cursor | `META` then active `ROW` records in ascending ID order. |
| `info`, `status` | event ID | `INFO` followed by `DETAIL`. |
| `start`, `stop`, `restart` | event ID | `INFO`, `DETAIL`, then `OK` or `ERR` when the ID is known and the request reaches lifecycle validation. Early rejection may send only `ERR`. |
| `history` | history cursor | `META` then `LOG` records in descending sequence order. |

| Record | Payload |
| --- | --- |
| `META` | `<nextCursor>\|<rowCount>`. At most 12 records. Nonzero cursor is the final ID or sequence of this page, exclusive on the next request. Zero ends pagination. |
| `ROW`, `INFO` | `<id>\|<active>\|<enabled>\|<safety>\|<capabilities>\|<group>\|<hardcoded>\|<origin>\|<description>` |
| `DETAIL` | `<hardcoded>\|<requiredPhase>\|<startEpoch>\|<endEpoch>\|<recurrenceMinutes>\|<durationMinutes>\|<origin>\|<parentId>\|<childrenCSV>\|<reason>` |
| `OK`, `ERR` | `<code>\|<message>`. Code is a stable lowercase token. The message explains the observed result or restriction. |
| `LOG` | `<sequence>\|<epoch>\|<eventId>\|<action>\|<resultCode>`. Volatile server history of up to 64 module lifecycle attempts, without account IDs. |
| `END` | Empty payload. Completes the correlated response. |

`active`, `enabled`, and `hardcoded` are independent `0`/`1` flags. Capabilities are bits `1` for start, `2` for stop, and `4` for restart. They describe policy and configuration. Whether a command makes sense in the current state is checked again by the server. Inspection is implicit. Safety uses `A`–`E`, and origin uses `vanilla`, `turtle`, or `unknown`. A zero epoch means unavailable. Parent zero and an empty child list mean no single parent or no known children respectively. Detail timestamps come from the loaded native row and can reflect changes made by existing core commands.

The client uses one in-flight request, a minimum 350 ms send interval, and a five-second timeout. It validates complete pages and replies before changing displayed state, ignores unrelated lines and past request IDs, and leaves uncertain operations for an authoritative refresh. The server applies a 250 ms request interval and a two-second account lifecycle interval. Automatic polling is limited to the visible window. A catalogue is a sequence of live pages, not an atomic realm snapshot.

## Compatibility

Prompt 1 clients can still send `.azerothevents list|info|start|stop <request> <cursor-or-id>` and receive v1 records. V1 uses `id|active|eligible|enabled|safety|description` for rows, and human-only result payloads. The v2 client handshakes before loading and shows unavailable or incompatible status if it cannot complete the handshake. An explicit unsupported `v<number>` request receives `version_mismatch` in a v2 envelope when its request ID is valid. The server keeps `.azerothevents help` and readable typed commands for administrators.
