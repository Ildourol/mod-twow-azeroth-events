#include "Chat/Chat.h"
#include "Config/Config.h"
#include "Database/DatabaseEnv.h"
#include "EventCatalogue.h"
#include "Log.h"
#include "ScriptObjects.h"
#include "WorldSession.h"

#include <algorithm>
#include <array>
#include <charconv>
#include <chrono>
#include <ctime>
#include <deque>
#include <limits>
#include <sstream>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace
{
    constexpr std::size_t PageSize = 12;
    constexpr std::size_t HistoryLimit = 64;
    constexpr uint32 MaxRequestId = 2147483647;
    constexpr uint32 MaxEventId = (std::numeric_limits<uint16>::max)();
    constexpr std::size_t MaxCommandBytes = 96;
    constexpr std::size_t MaxReplyBytes = 255;
    constexpr std::size_t MaxDescriptionBytes = 160;
    using Clock = std::chrono::steady_clock;

    struct Settings
    {
        bool enabled = false;
        bool manual = false;
        bool restart = false;
        bool inMemoryOnly = true;
        bool persist = false;
        uint32 refreshSeconds = 0;
        std::vector<uint16> eventIds;
    };

    struct AccountRequests
    {
        Clock::time_point lastRequest{};
        Clock::time_point lastMutation{};
        std::array<uint32, 32> lifecycleIds{};
        std::size_t nextId = 0;
    };

    struct AuditEntry
    {
        uint32 sequence;
        std::time_t timestamp;
        uint16 event;
        char const* action;
        char const* code;
    };

    struct Result
    {
        bool success;
        char const* code;
        char const* message;
    };

    // Administrator chat and the world lifecycle hooks run on the world thread.
    Settings settings;
    bool ready = false;
    bool persistenceTableReady = false;
    std::unordered_map<uint32, AccountRequests> accountRequests;
    Clock::time_point nextRequestCleanup{};
    std::deque<AuditEntry> auditHistory;
    uint32 auditSequence = 0;

    bool ParseNumber(std::string_view token, uint32 max, uint32& value)
    {
        if (token.empty() || (token.size() > 1 && token.front() == '0'))
            return false;

        auto const end = token.data() + token.size();
        auto const result = std::from_chars(token.data(), end, value);
        return result.ec == std::errc{} && result.ptr == end && value <= max;
    }

    bool ReadSwitch(char const* key, bool& value, char const* fallback = "1")
    {
        auto const raw = sConfig.GetStringDefault(key, fallback);
        if (raw != "0" && raw != "1" && raw != "true" && raw != "false")
        {
            sLog.outError("[AzerothEvents] invalid boolean setting %s", key);
            return false;
        }
        value = raw == "1" || raw == "true";
        return true;
    }

    bool ReadAllowlist(std::vector<uint16>& ids)
    {
        auto const raw = sConfig.GetStringDefault("AzerothEvents.ManualEventIds", "");
        std::string_view remaining(raw);
        auto const firstNonSpace = remaining.find_first_not_of(" \t");
        if (firstNonSpace == std::string_view::npos)
            return true;
        while (true)
        {
            auto const delimiter = remaining.find(',');
            auto token = remaining.substr(0, delimiter);
            auto const first = token.find_first_not_of(" \t");
            auto const last = token.find_last_not_of(" \t");
            uint32 id = 0;
            if (first == std::string_view::npos || !ParseNumber(token.substr(first, last - first + 1), MaxEventId, id) ||
                id == 0 || ids.size() >= 32)
                return false;
            ids.push_back(static_cast<uint16>(id));
            if (delimiter == std::string_view::npos)
                break;
            remaining.remove_prefix(delimiter + 1);
        }
        std::sort(ids.begin(), ids.end());
        return std::adjacent_find(ids.begin(), ids.end()) == ids.end();
    }

    bool IsAllowlisted(uint16 id)
    {
        return settings.eventIds.empty() || std::binary_search(settings.eventIds.begin(), settings.eventIds.end(), id);
    }

    std::string WireText(std::string_view input, std::size_t limit)
    {
        std::size_t count = std::min(input.size(), limit);
        while (count < input.size() && count > 0 &&
               (static_cast<unsigned char>(input[count]) & 0xC0) == 0x80)
            --count;

        std::string result(input.substr(0, count));
        for (char& byte : result)
        {
            auto const value = static_cast<unsigned char>(byte);
            if (value < 32 || value == 127 || byte == '|')
                byte = ' ';
        }
        return result;
    }

    struct Response
    {
        ChatHandler& handler;
        uint32 version = 0;
        uint32 request = 0;

        void Text(std::string const& text) const { handler.SendSysMessage(text.c_str()); }

        void Frame(std::string_view kind, std::string const& payload = {}) const
        {
            std::string message = "AZEROTHEVENTS|" + std::to_string(version) + '|' + std::to_string(request) + '|';
            message.append(kind);
            message += '|';
            message += payload;
            if (message.size() > MaxReplyBytes)
            {
                sLog.outError("[AzerothEvents] oversized response for request=%u", request);
                return;
            }
            Text(message);
        }

        void Outcome(Result const& result) const
        {
            if (version == 2)
                Frame(result.success ? "OK" : "ERR", std::string(result.code) + '|' + result.message);
            else if (version == 1)
                Frame(result.success ? "OK" : "ERR", result.message);
            else
                Text(result.message);
        }

        void End() const
        {
            if (version)
                Frame("END");
        }
    };

    uint32 Capabilities(uint16 id, GameEventData const& event)
    {
        if (!settings.manual || !IsAllowlisted(id) || !event.isValid() || event.hardcoded != 0)
            return 0;
        return settings.restart ? 7 : 3;
    }

    std::string Epoch(std::time_t time)
    {
        return std::to_string(time > 0 ? time : 0);
    }

    void EventRow(Response const& response, char const* kind, uint16 id, GameEventData const& event)
    {
        bool const active = sGameEventMgr.IsActiveEvent(id);
        uint32 const capabilities = Capabilities(id, event);
        char const safety = AzerothEvents::Classify(id, event);
        auto const description = WireText(event.description, MaxDescriptionBytes);
        auto const metadata = AzerothEvents::Describe(id, event);
        auto const prefix = std::to_string(id) + '|' + (active ? '1' : '0') + '|';
        if (response.version == 2)
        {
            response.Frame(kind, prefix + (event.disabled ? '0' : '1') + '|' + safety + '|' +
                std::to_string(capabilities) + '|' + metadata.group + '|' + (event.hardcoded ? '1' : '0') + '|' +
                metadata.origin + '|' + description);
        }
        else if (response.version == 1)
        {
            response.Frame(kind, prefix + (capabilities ? '1' : '0') + '|' + (event.disabled ? '0' : '1') + '|' +
                safety + '|' + description);
        }
        else
        {
            response.Text(std::to_string(id) + " " + description + " [" + metadata.group + ", " + safety + ", " +
                (active ? "active" : "inactive") + (event.disabled ? ", disabled" : ", enabled") + ']');
        }
    }

    void EventInfo(Response const& response, uint16 id, GameEventData const& event)
    {
        EventRow(response, "INFO", id, event);
        if (response.version == 1)
            return;

        auto const metadata = AzerothEvents::Describe(id, event);
        char const* reason = "";
        if (!event.isValid())
            reason = "Event has an invalid zero-length schedule.";
        else if (event.hardcoded != 0)
            reason = "Event has a hardcoded native lifecycle handler.";
        else if (!settings.manual)
            reason = "Manual lifecycle is disabled in module configuration.";
        else if (!IsAllowlisted(id))
            reason = "This event is outside the configured manual allowlist.";
        else if (!settings.restart)
            reason = "Start and stop are supported. Restart is disabled in module configuration.";
        if (response.version == 2)
        {
            auto const fields = std::string(event.hardcoded ? "1|" : "0|") +
                "0|" + Epoch(event.start) + '|' + Epoch(event.end) + '|' +
                std::to_string(event.occurence) + '|' + std::to_string(event.length) + '|' + metadata.origin + '|' +
                std::to_string(metadata.parent) + '|' + metadata.children + '|';
            // Reserve room for the longest envelope and preserve every numeric field.
            if (fields.size() < 220)
                response.Frame("DETAIL", fields + WireText(reason, 220 - fields.size()));
            else
                response.Frame("DETAIL", fields);
        }
        else
        {
            response.Text(std::string(event.hardcoded ? "Hardcoded" : "Standard") + ", origin " + metadata.origin +
                ", required phase 0, duration " +
                std::to_string(event.length) + " min, recurrence " + std::to_string(event.occurence) + " min");
            response.Text("Loaded schedule (Unix seconds): " + Epoch(event.start) + " to " + Epoch(event.end) +
                ". Parent: " + std::to_string(metadata.parent) + ". Children: " + metadata.children);
            response.Text(reason);
        }
    }

    void ListEvents(Response const& response, uint32 cursor, bool activeOnly)
    {
        auto const& events = sGameEventMgr.GetEventMap();
        std::array<uint16, PageSize> page{};
        std::size_t count = 0;
        uint16 next = 0;
        auto const collect = [&](uint16 id)
        {
            if (!sGameEventMgr.IsValidEvent(id) || id == 0)
                return true;
            if (count == page.size())
            {
                next = page.back();
                return false;
            }
            page[count++] = id;
            return true;
        };

        if (activeOnly)
        {
            auto const& active = sGameEventMgr.GetActiveEventList();
            for (auto it = active.upper_bound(static_cast<uint16>(cursor)); it != active.end(); ++it)
                if (!collect(*it))
                    break;
        }
        else
        {
            for (uint32 id = cursor + 1; id <= MaxEventId && id < events.size(); ++id)
                if (!collect(static_cast<uint16>(id)))
                    break;
        }

        if (response.version)
            response.Frame("META", std::to_string(next) + '|' + std::to_string(count));
        else if (count == 0)
            response.Text("No events on this page.");
        for (std::size_t index = 0; index < count; ++index)
            EventRow(response, "ROW", page[index], events[page[index]]);
        if (!response.version && next)
            response.Text(std::string("Next page: .azerothevents ") + (activeOnly ? "active " : "list ") + std::to_string(next));
    }

    void Record(uint32 account, uint32 request, uint16 id, char const* action, Result const& result)
    {
        sLog.outInfo("[AzerothEvents] account=%u action=%s event=%u request=%u result=%s",
            account, action, uint32(id), request, result.code);
        if (auditSequence == (std::numeric_limits<uint32>::max)())
        {
            auditSequence = 0;
            auditHistory.clear();
        }
        if (auditHistory.size() == HistoryLimit)
            auditHistory.pop_back();
        auditHistory.push_front({ ++auditSequence, std::time(nullptr), id, action, result.code });
    }

    void ListHistory(Response const& response, uint32 cursor)
    {
        auto first = std::find_if(auditHistory.begin(), auditHistory.end(), [cursor](AuditEntry const& entry)
        {
            return !cursor || entry.sequence < cursor;
        });
        auto const remaining = static_cast<std::size_t>(auditHistory.end() - first);
        auto const count = std::min(remaining, PageSize);
        uint32 const next = remaining > count ? (first + count - 1)->sequence : 0;
        if (response.version)
            response.Frame("META", std::to_string(next) + '|' + std::to_string(count));
        else if (!count)
            response.Text("No recent module lifecycle requests.");
        for (auto it = first; it != first + count; ++it)
        {
            auto const prefix = std::to_string(it->sequence) + '|' + Epoch(it->timestamp) + '|';
            if (response.version)
                response.Frame("LOG", prefix + std::to_string(it->event) + '|' + it->action + '|' + it->code);
            else
                response.Text(Epoch(it->timestamp) + " event " + std::to_string(it->event) + ' ' + it->action + ": " + it->code);
        }
        if (!response.version && next)
            response.Text("Next page: .azerothevents history " + std::to_string(next));
    }

    char const* ActionName(std::string_view verb)
    {
        if (verb == "start")
            return "start";
        if (verb == "stop")
            return "stop";
        return verb == "restart" ? "restart" : nullptr;
    }

    bool CanCheckSchedule(GameEventData const& event)
    {
        return event.occurence != 0 && event.occurence <= ((std::numeric_limits<uint32>::max)() / MINUTE);
    }

    void EnsurePersistenceTable()
    {
        if (persistenceTableReady)
            return;
        WorldDatabase.Execute(
            "CREATE TABLE IF NOT EXISTS `azeroth_events_overrides` ("
            "`event_id` SMALLINT UNSIGNED NOT NULL PRIMARY KEY,"
            "`action` VARCHAR(16) NOT NULL,"
            "`updated_at` BIGINT UNSIGNED NOT NULL"
            ") ENGINE=InnoDB DEFAULT CHARSET=utf8mb4");
        persistenceTableReady = true;
    }

    void SaveOverride(uint16 id, char const* action)
    {
        if (!settings.persist)
            return;
        EnsurePersistenceTable();
        auto const nowEpoch = static_cast<unsigned long long>(std::max<std::time_t>(0, std::time(nullptr)));
        WorldDatabase.PExecute(
            "INSERT INTO `azeroth_events_overrides` (`event_id`, `action`, `updated_at`) "
            "VALUES (%u, '%s', %llu) ON DUPLICATE KEY UPDATE `action` = '%s', `updated_at` = VALUES(`updated_at`)",
            id, action, nowEpoch, action);
    }

    void ApplyPersistedOverrides()
    {
        if (!settings.enabled || !settings.manual || !settings.persist || settings.inMemoryOnly)
            return;
        EnsurePersistenceTable();
        std::unique_ptr<QueryResult> result(WorldDatabase.Query("SELECT `event_id`, `action` FROM `azeroth_events_overrides`"));
        if (!result)
            return;
        uint32 applied = 0;
        do
        {
            Field* fields = result->Fetch();
            uint16 const id = fields[0].GetUInt16();
            std::string const action = fields[1].GetCppString();
            if (!sGameEventMgr.IsValidEvent(id) || !IsAllowlisted(id))
                continue;
            auto const& event = sGameEventMgr.GetEventMap()[id];
            if (event.hardcoded != 0)
                continue;
            if (action == "start")
            {
                if (event.disabled != 0)
                    sGameEventMgr.EnableEvent(id, true);
                sGameEventMgr.StartEvent(id, true, false);
                ++applied;
            }
            else if (action == "stop")
            {
                sGameEventMgr.StopEvent(id, true);
                if (CanCheckSchedule(event) && sGameEventMgr.CheckOneGameEvent(id, std::time(nullptr)))
                    sGameEventMgr.EnableEvent(id, false);
                ++applied;
            }
        } while (result->NextRow());
        sLog.outInfo("[AzerothEvents] applied %u persisted lifecycle override(s)", applied);
    }

    Result Lifecycle(AccountRequests& recent, uint32 request, uint16 id, std::string_view action, Clock::time_point now)
    {
        if (request)
        {
            auto const& ids = recent.lifecycleIds;
            if (std::find(ids.begin(), ids.end(), request) != ids.end())
                return { false, "duplicate", "Duplicate lifecycle request. Refresh status before retrying." };
        }

        if (recent.lastMutation != Clock::time_point{} && now - recent.lastMutation < std::chrono::seconds(2))
            return { false, "rate_limited", "Wait two seconds between lifecycle requests." };

        auto const& event = sGameEventMgr.GetEventMap()[id];
        if (!settings.manual)
            return { false, "read_only", "Manual lifecycle is disabled in module configuration." };
        if (!event.isValid())
            return { false, "invalid_event", "Event has an invalid zero-length schedule." };
        if (event.hardcoded != 0)
            return { false, "unsupported", "Hardcoded native events are inspect-only." };
        if (!IsAllowlisted(id))
            return { false, "not_allowlisted", "This event is outside the configured manual allowlist." };

        bool const restart = action == "restart";
        bool const active = sGameEventMgr.IsActiveEvent(id);
        if (restart && !settings.restart)
            return { false, "unsupported", "Restart is disabled in module configuration." };
        if (!active && action != "start")
            return { false, "already_inactive", "Event is already inactive." };
        if (active && action == "start")
            return { false, "already_active", "Event is already active." };

        // Record accepted lifecycle requests only after validation passes so
        // rejected or rate-limited attempts do not poison the dedupe ring.
        if (request)
        {
            recent.lifecycleIds[recent.nextId] = request;
            recent.nextId = (recent.nextId + 1) % recent.lifecycleIds.size();
        }
        recent.lastMutation = now;

        if (action != "start")
        {
            sGameEventMgr.StopEvent(id, true);
            // Native EnableEvent persists `game_event.disabled`. Only touch the
            // stock row when the operator explicitly left in-memory-only mode.
            if (!restart && !settings.inMemoryOnly &&
                CanCheckSchedule(event) && sGameEventMgr.CheckOneGameEvent(id, std::time(nullptr)))
                sGameEventMgr.EnableEvent(id, false);
            if (sGameEventMgr.IsActiveEvent(id))
                return { false, "native_failure", "The native stop did not make the event inactive." };
            if (!restart)
            {
                SaveOverride(id, "stop");
                return { true, "stopped", "Event stopped." };
            }
        }

        if (sGameEventMgr.GetEventMap()[id].disabled != 0)
        {
            if (settings.inMemoryOnly)
                return { false, "disabled_event",
                    "Event is disabled in the native catalogue; enable it natively or disable InMemoryOnly before starting it." };
            sGameEventMgr.EnableEvent(id, true);
        }
        sGameEventMgr.StartEvent(id, true, false);
        if (!sGameEventMgr.IsActiveEvent(id))
            return { false, "native_failure", restart ? "The event stopped but remained inactive after the restart attempt."
                                                       : "The native start did not make the event active." };
        SaveOverride(id, "start");
        return { true, restart ? "restarted" : "started", restart ? "Event restarted." : "Event started." };
    }

    AccountRequests& Requests(uint32 account, Clock::time_point now)
    {
        if (now >= nextRequestCleanup)
        {
            for (auto entry = accountRequests.begin(); entry != accountRequests.end();)
            {
                if (now - entry->second.lastRequest >= std::chrono::minutes(10))
                    entry = accountRequests.erase(entry);
                else
                    ++entry;
            }
            nextRequestCleanup = now + std::chrono::minutes(1);
        }
        return accountRequests[account];
    }

    void ShowHelp(Response const& response)
    {
        response.Text("Azeroth Events: .azerothevents list|active|refresh [cursor]");
        response.Text(".azerothevents info|status|start|stop|restart <event-id>");
        response.Text(".azerothevents history [cursor] or .azerothevents diagnostics");
    }

    bool HandleCommand(ChatHandler* handler, char* args)
    {
        WorldSession* session = handler->GetSession();
        if (!session || session->GetSecurity() < SEC_GAMEMASTER)
        {
            sLog.outInfo("[AzerothEvents] account=%u denied by gamemaster permission check", session ? session->GetAccountId() : 0u);
            handler->SendSysMessage("Azeroth Events requires an in-game GM (level 3+) session.");
            return true;
        }

        uint32 const account = session->GetAccountId();
        Response response{ *handler };
        std::string_view const input(args);
        if (input.size() > MaxCommandBytes)
        {
            sLog.outInfo("[AzerothEvents] account=%u oversized request", account);
            response.Text("Azeroth Events request is too long.");
            return true;
        }

        std::istringstream parser{std::string(input)};
        std::string verb, argument, trailing;
        parser >> verb;
        bool unsupportedVersion = false;
        if (verb.size() > 1 && verb.front() == 'v' && verb[1] >= '0' && verb[1] <= '9')
        {
            unsupportedVersion = verb != "v2";
            response.version = 2;
            std::string requestToken;
            parser >> verb >> requestToken >> argument >> trailing;
            if (!ParseNumber(requestToken, MaxRequestId, response.request) || !response.request)
            {
                response.Text("Azeroth Events protocol requires a positive decimal request ID.");
                return true;
            }
        }
        else
        {
            parser >> argument >> trailing;
            if (!trailing.empty() && (verb == "list" || verb == "info" || verb == "start" || verb == "stop"))
            {
                response.version = 1;
                if (!ParseNumber(argument, MaxRequestId, response.request) || !response.request)
                {
                    response.Text("Azeroth Events protocol requires a positive decimal request ID.");
                    return true;
                }
                argument = trailing;
                trailing.clear();
                parser >> trailing;
            }
        }

        auto const now = Clock::now();
        auto& recent = Requests(account, now);
        Result result{ false, "invalid_request", "Invalid Azeroth Events command arguments." };
        bool const hasExtra = !trailing.empty();
        char const* action = ActionName(verb);
        if (recent.lastRequest != Clock::time_point{} && now - recent.lastRequest < std::chrono::milliseconds(250))
        {
            response.Outcome({ false, "rate_limited", "Wait briefly between Azeroth Events requests." });
            response.End();
            return true;
        }
        recent.lastRequest = now;

        if (unsupportedVersion)
            result = { false, "version_mismatch", "Unsupported Azeroth Events protocol. Use version 2." };
        else if (!hasExtra && argument.empty() && !response.version && (verb.empty() || verb == "help"))
        {
            ShowHelp(response);
            return true;
        }
        else if (!hasExtra && argument.empty() && !response.version && verb == "diagnostics")
        {
                response.Text("Azeroth Events v2. Enabled=" + std::to_string(settings.enabled) +
                ", ready=" + std::to_string(ready) + ", manual=" + std::to_string(settings.manual) +
                ", restart=" + std::to_string(settings.restart) + ", inMemory=" + std::to_string(settings.inMemoryOnly) +
                ", persist=" + std::to_string(settings.persist) +
                ", history=" + std::to_string(auditHistory.size()));
            return true;
        }
        else if (!settings.enabled || !ready)
            result = { false, "module_disabled", "Azeroth Events is disabled or unavailable on this realm." };
        else if (!hasExtra && response.version == 2 && verb == "hello" && argument.empty())
        {
            response.Frame("HELLO", Epoch(std::time(nullptr)) + '|' + std::to_string(settings.refreshSeconds));
            response.End();
            return true;
        }
        else if (!hasExtra && (verb == "list" || verb == "active" || verb == "refresh" || verb == "history"))
        {
            uint32 cursor = 0;
            if ((!response.version && argument.empty()) || ParseNumber(argument,
                verb == "history" ? (std::numeric_limits<uint32>::max)() : MaxEventId, cursor))
            {
                if (verb == "history")
                    ListHistory(response, cursor);
                else
                    ListEvents(response, cursor, verb == "active");
                response.End();
                return true;
            }
        }
        else if (!hasExtra && (verb == "info" || verb == "status" || action))
        {
            uint32 parsedId = 0;
            if (!ParseNumber(argument, MaxEventId, parsedId) || !parsedId ||
                !sGameEventMgr.IsValidEvent(static_cast<uint16>(parsedId)))
            {
                sLog.outInfo("[AzerothEvents] account=%u request=%u invalid event=%u", account, response.request, parsedId);
                result = { false, "invalid_event", "Event ID is unavailable in the loaded native catalogue." };
            }
            else
            {
                auto const id = static_cast<uint16>(parsedId);
                if (action)
                {
                    result = Lifecycle(recent, response.request, id, action, now);
                    Record(account, response.request, id, action, result);
                }
                EventInfo(response, id, sGameEventMgr.GetEventMap()[id]);
                if (action)
                    response.Outcome(result);
                response.End();
                return true;
            }
        }
        else if (!hasExtra)
            result = { false, "unknown_operation", "Unknown Azeroth Events operation. Use .azerothevents help." };

        response.Outcome(result);
        response.End();
        return true;
    }

    class AzerothEventsCommands final : public CommandScript
    {
    public:
        AzerothEventsCommands() : CommandScript("AzerothEventsCommands") {}

        std::vector<ChatCommand> GetCommands() const override
        {
            ChatCommand cmd("azerothevents", SEC_GAMEMASTER, false, nullptr, "Usage: .azerothevents help", nullptr);
            cmd.ModuleHandler = &HandleCommand;
            return { cmd };
        }
    };

    class AzerothEventsWorld final : public WorldScript
    {
    public:
        AzerothEventsWorld() : WorldScript("AzerothEventsWorld", {
            WORLDHOOK_ON_AFTER_CONFIG_LOAD, WORLDHOOK_ON_STARTUP, WORLDHOOK_ON_SHUTDOWN }) {}

        void OnAfterConfigLoad(bool reload) override
        {
            if (reload)
                LoadSettings();
        }

        void OnStartup() override
        {
            // The core registers module scripts after its initial config hook.
            LoadSettings();
            auto const& events = sGameEventMgr.GetEventMap();
            auto const count = events.empty() ? 0u : static_cast<unsigned>(std::count_if(events.begin() + 1,
                events.end(), [](GameEventData const& event) { return event.isValid(); }));
            ready = true;
            sLog.outInfo("[AzerothEvents] native catalogue has %u valid events", count);
            ApplyPersistedOverrides();
        }

        void OnShutdown() override
        {
            ready = false;
            persistenceTableReady = false;
            settings = {};
            auditSequence = 0;
            nextRequestCleanup = {};
            accountRequests.clear();
            auditHistory.clear();
        }

    private:
        void LoadSettings()
        {
            Settings next;
            bool const enableOk = ReadSwitch("AzerothEvents.Enable", next.enabled);
            bool const manualOk = ReadSwitch("AzerothEvents.AllowManualLifecycle", next.manual);
            bool const restartOk = ReadSwitch("AzerothEvents.AllowRestart", next.restart);
            bool const inMemoryOk = ReadSwitch("AzerothEvents.InMemoryOnly", next.inMemoryOnly, "1");
            bool const persistOk = ReadSwitch("AzerothEvents.PersistLifecycle", next.persist, "0");
            bool const allowlistOk = ReadAllowlist(next.eventIds);
            auto const refresh = sConfig.GetStringDefault("AzerothEvents.RefreshSeconds", "0");
            bool const refreshOk = ParseNumber(refresh, 300, next.refreshSeconds) &&
                (next.refreshSeconds == 0 || next.refreshSeconds >= 5);
            if (!enableOk || !manualOk || !restartOk || !inMemoryOk || !persistOk || !refreshOk || !allowlistOk)
            {
                if (!refreshOk)
                    sLog.outError("[AzerothEvents] RefreshSeconds must be 0 or an integer from 5 to 300");
                if (!allowlistOk)
                    sLog.outError("[AzerothEvents] ManualEventIds must contain at most 32 distinct decimal event IDs");
                sLog.outError("[AzerothEvents] invalid configuration; all module operations are disabled");
                settings = {};
                return;
            }
            if (next.persist && next.inMemoryOnly)
            {
                sLog.outError("[AzerothEvents] PersistLifecycle=1 requires InMemoryOnly=0; persistence disabled for this run.");
                next.persist = false;
            }
            settings = next;
            sLog.outInfo("[AzerothEvents] enabled=%u manual=%u restart=%u in-memory=%u persist=%u refresh-seconds=%u",
                unsigned(settings.enabled), unsigned(settings.enabled && settings.manual),
                unsigned(settings.enabled && settings.manual && settings.restart),
                unsigned(settings.inMemoryOnly), unsigned(settings.enabled && settings.manual && settings.persist),
                settings.refreshSeconds);
        }

    };
}

void Addmod_twow_azeroth_eventsScripts()
{
    new AzerothEventsCommands();
    new AzerothEventsWorld();
}
