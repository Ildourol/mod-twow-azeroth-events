# Architecture

`Addmod_twow_azeroth_eventsScripts` registers one `CommandScript` and one `WorldScript`. The core's discovery and generated static loader use the module directory name. The module reads settings at startup before marking itself ready, and reads them again after a core config reload. Startup logs the number of valid rows available in `sGameEventMgr`.

`AzerothEvents.cpp` handles authorization, typed commands and wire requests, native calls, auditing, and private protocol output. `EventCatalogue.cpp` supplies reviewed stock categories and relationships and checks live row identity and native flags. Administrator chat work is processed on the world thread, where the native scheduler and module configuration hooks also run. The module reads authoritative fields directly for each request. Timing and replay IDs stay in memory per account. A bounded server history stores lifecycle attempts across administrator sessions until shutdown.

The client sends a command by private self-whisper. The core parses it and `ChatHandler` returns structured system messages to that session. The addon handshakes, correlates responses, and updates snapshots after a complete response. It fetches bounded pages and polls only when visible and configured to do so. [Wire protocol](ADDON_PROTOCOL.md)

The source audit is a separate offline workflow. [The catalogue](EVENT_CATALOGUE.md) documents the stock SQL and where its coverage ends. Its JSON snapshot is for development and review. Runtime catalogue data comes from the core event map, including realm changes loaded by that core.
