# Core API audit

Baseline `tortoise-wow` `1181dev` at `a4972d9a8e4e6a6233cf7292becb6997e3335aa5`. Comparison `origin/main` at `48cb227f2cb698920dc2f60eeadd6546243eb75e`. `TortoiseBots` main at `d12b858ff53da1b70a39b487738b78227255d4a1` is an optional read-only reference, and the module has no bot dependency.

| Source and symbol | Verified interface and behavior |
| --- | --- |
| `src/game/GameEventMgr.h`, `GameEventMgr` | `GameEventDataMap const& GetEventMap() const`, `bool IsValidEvent(uint16) const`, `bool IsActiveEvent(uint16) const`, `bool IsEnabled(uint16)`. The map is a vector indexed by event ID. Validity is based on `length > 0`. Keep reads on the world thread. |
| `src/game/GameEventMgr.cpp`, `LoadFromDB` | Reserves ID 0, loads the `game_event` row, and folds current phase restrictions into the effective disabled flag. Initializes hardcoded controllers, resolves creature/object/pool affiliations, quests and mail. No tracked general prerequisite table is loaded. |
| `GameEventMgr::StartEvent`, `StopEvent` | `void StartEvent(uint16 event_id, bool overwrite = false, bool resume = false)` and `void StopEvent(uint16 event_id, bool overwrite = false)`. They apply/unapply world effects and invoke existing scripts. `overwrite=true` changes in-memory schedule timestamps. `resume=true` suppresses start mail on native restart resumption. |
| `GameEventMgr::EnableEvent`, `Update`, `Initialize` | `void EnableEvent(uint16, bool, bool updateDB = true)` can write the world disabled flag and has separate hardcoded behavior. `uint32 Update(ActiveEvents const* activeAtShutdown = nullptr)` runs the scheduler. `uint32 Initialize()` reads and clears `game_event_status` and recalculates state against the loaded calendar. |
| `src/game/ScriptObjects.h`, `CommandScript`, `WorldScript` | `virtual std::vector<ChatCommand> GetCommands() const`, `virtual void OnAfterConfigLoad(bool reload)`, `virtual void OnStartup()`, `virtual void OnShutdown()`. `AllCommandScript::CanExecuteCommand(ChatHandler*, char const*, char const*)` is an existing preflight hook. The module uses its own command registration. |
| `src/game/ScriptMgr.h`, `ScriptRegistry<GameEventScript>` | `static TScript* GetScriptById(uint32 id)` exposes the registry consulted by the core during start and stop. A registered handler blocks the reviewed generic lifecycle path. |
| `src/game/Chat/Chat.h` and `.cpp` | `ChatCommand::ModuleHandler` is `bool (*)(ChatHandler*, char*)`. Existing command tables incorporate registered `CommandScript`s. `ChatHandler::GetSession()` is public. `ChatHandler::GetAccountId()` is protected. `void SendSysMessage(char const*)` builds a private `CHAT_MSG_SYSTEM` packet for the session. |
| `src/game/Protocol/Opcodes.cpp`, `WorldSession.cpp`, `Handlers/ChatHandler.cpp` | `CMSG_MESSAGECHAT` defaults to `PACKET_PROCESS_WORLD`. Async routing for CMSG chat only applies to `SEC_PLAYER`. WHISPER invokes `ProcessChatMessageAfterSecurityCheck` before recipient routing. `ParseCommands` consumes commands with `.` or `!` for privileged accounts. |
| `src/shared/Config/Config.{h,cpp}`, `World.cpp`, `ScriptMgr.cpp` | `std::string GetStringDefault(char const* name, char const* def)`. Initial `World::LoadConfigSettings()` precedes `ScriptMgr::Initialize()` and its module loader callback. Use `OnStartup` to load settings and mark the service ready after native event initialization. `.reload config` uses `LoadConfigSettings(true)` and `OnAfterConfigLoad(true)`. `OnShutdown` only releases module state. |
| `modules/CMakeLists.txt`, `cmake/ConfigureModules.cmake` | Discovery scans `modules/*/src`, collects source and config defaults, generates the loader symbol from the folder name and supports static and dynamic linkage. Static is the module's verification target. |

## Built-in commands

`Chat.cpp` has administrator `.event list`, `.event <id>`, `.event start <id>`, `.event stop <id>`, `.event enable <id>`, and `.event disable <id>`. `.lookup event <name>` is available to moderator-level accounts. `Commands.cpp` implements the default `.event <id>` handler and checks native schedule timing. Native start/stop pass `overwrite=true`. Enable/disable call `EnableEvent` with database update enabled. The native handlers do not apply the project-specific lifecycle policy.

## Branch comparison

The relevant event, chat, hardcoded event, configuration, SQL, and module build files are source-compatible at these revisions. `1181dev` differs in Eluna CMake source selection and thread-check factoring in `World.cpp`, and adds an unrelated bot script hook in `ScriptObjects.h`. Protocol transport is source-inspected on both branches. Prompt 2 native compilation and live addon verification are pending for both branches.

See [event catalogue](EVENT_CATALOGUE.md) for persistence tables, flag and schedule widths, and source data anomalies. See [lifecycle](EVENT_LIFECYCLE.md) for operation semantics and the protected domain.
