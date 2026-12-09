#include "EventCatalogue.h"
#include "ScriptObjects.h"

#include <algorithm>
#include <iterator>

namespace AzerothEvents
{
    namespace
    {
        struct StockEventRecord
        {
            uint16 id;
            char category;
            bool allowRestart;
            char const* group;
            char const* origin;
            uint16 parent;
            char const* children;
        };

        constexpr StockEventRecord StockCatalogue[] =
        {
            {   1, 'A', false, "holidays",     "vanilla", 0,  "" },
            {   2, 'B', false, "holidays",     "vanilla", 0,  "21" },
            {   4, 'B', false, "fairs",        "vanilla", 0,  "23" },
            {   5, 'B', false, "fairs",        "vanilla", 0,  "24" },
            {   6, 'B', false, "internal",     "vanilla", 0,  "" },
            {   7, 'A', false, "holidays",     "vanilla", 0,  "" },
            {   8, 'B', false, "holidays",     "vanilla", 0,  "110,111,112,113,114,115" },
            {   9, 'B', false, "holidays",     "vanilla", 0,  "28" },
            {  10, 'A', true, "holidays",     "vanilla", 0,  "" },
            {  11, 'A', false, "holidays",     "vanilla", 0,  "" },
            {  12, 'A', false, "holidays",     "vanilla", 0,  "" },
            {  13, 'B', false, "invasions",    "vanilla", 0,  "68,69,70,71,72,73,74,75" },
            {  14, 'B', false, "competitions", "vanilla", 15, "" },
            {  15, 'B', false, "competitions", "vanilla", 0,  "14,40" },
            {  16, 'B', false, "competitions", "vanilla", 0,  "" },
            {  17, 'C', false, "invasions",    "vanilla", 0,  "80,81,129,130" },
            {  18, 'B', false, "pvp",          "vanilla", 0,  "" },
            {  19, 'B', false, "pvp",          "vanilla", 0,  "" },
            {  20, 'B', false, "pvp",          "vanilla", 0,  "" },
            {  21, 'D', false, "holidays",     "vanilla", 2,  "" },
            {  22, 'C', false, "progression",  "vanilla", 84, "" },
            {  23, 'D', false, "fairs",        "vanilla", 4,  "" },
            {  24, 'D', false, "fairs",        "vanilla", 5,  "" },
            {  25, 'E', false, "unclassified", "unknown", 0,  "" },
            {  27, 'D', false, "world_cycles", "unknown", 0,  "" },
            {  28, 'D', false, "holidays",     "vanilla", 9,  "" },
            {  29, 'B', false, "dungeons",     "vanilla", 0,  "" },
            {  30, 'B', false, "dungeons",     "vanilla", 0,  "" },
            {  31, 'B', false, "dungeons",     "vanilla", 0,  "" },
            {  32, 'B', false, "dungeons",     "vanilla", 0,  "" },
            {  33, 'E', false, "competitions", "unknown", 0,  "" },
            {  34, 'B', false, "holidays",     "vanilla", 0,  "6,39" },
            {  35, 'B', false, "dungeons",     "vanilla", 0,  "" },
            {  36, 'B', false, "dungeons",     "vanilla", 0,  "" },
            {  37, 'B', false, "dungeons",     "vanilla", 0,  "" },
            {  38, 'B', false, "holidays",     "vanilla", 0,  "6,39" },
            {  39, 'D', false, "internal",     "vanilla", 0,  "" },
            {  40, 'B', false, "competitions", "vanilla", 15, "" },
            {  41, 'B', false, "holidays",     "vanilla", 0,  "6" },
            {  42, 'B', false, "holidays",     "vanilla", 0,  "6" },
            {  45, 'D', false, "fishing",      "vanilla", 0,  "" },
            {  46, 'D', false, "fishing",      "vanilla", 0,  "" },
            {  47, 'D', false, "fishing",      "vanilla", 0,  "" },
            {  48, 'D', false, "fishing",      "vanilla", 0,  "" },
            {  49, 'D', false, "world_cycles", "vanilla", 0,  "" },
            {  50, 'B', false, "pvp",          "turtle",  0,  "" },
            {  51, 'B', false, "pvp",          "turtle",  0,  "" },
            {  52, 'C', false, "progression",  "vanilla", 84, "" },
            {  53, 'C', false, "progression",  "vanilla", 84, "" },
            {  54, 'C', false, "progression",  "vanilla", 84, "" },
            {  55, 'C', false, "progression",  "vanilla", 84, "" },
            {  56, 'C', false, "progression",  "vanilla", 84, "" },
            {  57, 'C', false, "progression",  "vanilla", 84, "" },
            {  58, 'C', false, "progression",  "vanilla", 84, "" },
            {  59, 'C', false, "progression",  "vanilla", 84, "" },
            {  60, 'C', false, "progression",  "vanilla", 84, "" },
            {  61, 'C', false, "progression",  "vanilla", 84, "" },
            {  62, 'C', false, "progression",  "vanilla", 84, "" },
            {  63, 'C', false, "progression",  "vanilla", 84, "" },
            {  64, 'C', false, "progression",  "vanilla", 84, "" },
            {  65, 'C', false, "progression",  "vanilla", 84, "" },
            {  66, 'B', false, "world_bosses", "vanilla", 0,  "" },
            {  68, 'D', false, "invasions",    "vanilla", 13, "" },
            {  69, 'D', false, "invasions",    "vanilla", 13, "" },
            {  70, 'D', false, "invasions",    "vanilla", 13, "" },
            {  71, 'D', false, "invasions",    "vanilla", 13, "" },
            {  72, 'D', false, "invasions",    "vanilla", 13, "" },
            {  73, 'D', false, "invasions",    "vanilla", 13, "" },
            {  74, 'D', false, "invasions",    "vanilla", 13, "" },
            {  75, 'D', false, "invasions",    "vanilla", 13, "" },
            {  78, 'B', false, "world_cycles", "vanilla", 0,  "" },
            {  80, 'D', false, "invasions",    "vanilla", 17, "" },
            {  81, 'D', false, "invasions",    "vanilla", 17, "" },
            {  83, 'C', false, "progression",  "vanilla", 84, "" },
            {  84, 'C', false, "progression",  "vanilla", 0,  "22,52,53,54,55,56,57,58,59,60,61,62,63,64,65,83,85,86" },
            {  85, 'C', false, "progression",  "vanilla", 84, "" },
            {  86, 'C', false, "progression",  "vanilla", 84, "" },
            { 103, 'B', false, "pvp",          "vanilla", 0,  "" },
            { 110, 'D', false, "holidays",     "vanilla", 8,  "" },
            { 111, 'D', false, "holidays",     "vanilla", 8,  "" },
            { 112, 'D', false, "holidays",     "vanilla", 8,  "" },
            { 113, 'D', false, "holidays",     "vanilla", 8,  "" },
            { 114, 'D', false, "holidays",     "vanilla", 8,  "" },
            { 115, 'D', false, "holidays",     "vanilla", 8,  "" },
            { 129, 'D', false, "invasions",    "vanilla", 17, "" },
            { 130, 'D', false, "invasions",    "vanilla", 17, "" },
            { 150, 'B', false, "world_cycles", "vanilla", 0,  "" },
            { 151, 'B', false, "world_cycles", "vanilla", 0,  "" },
            { 152, 'B', false, "world_cycles", "unknown", 0,  "" },
            { 156, 'C', false, "progression",  "vanilla", 0,  "" },
            { 158, 'C', false, "progression",  "vanilla", 0,  "" },
            { 159, 'C', false, "progression",  "vanilla", 0,  "" },
            { 160, 'C', false, "progression",  "vanilla", 0,  "" },
            { 161, 'E', false, "competitions", "turtle",  0,  "" },
            { 162, 'E', false, "world_bosses", "unknown", 0,  "" },
            { 163, 'C', false, "progression",  "vanilla", 0,  "" },
            { 164, 'C', false, "progression",  "vanilla", 0,  "" },
        };

        struct ReviewedIdentity
        {
            uint16 id;
            char const* description;
            uint32 holiday;
            uint32 recurrence;
            uint32 duration;
        };

        // Mutation is available only for these reviewed identities. Native rows
        // still supply all display data and determine whether an event is active.
        constexpr ReviewedIdentity ReviewedEvents[] =
        {
            {  1, "Midsummer Fire Festival", 341, 525600, 30240 },
            { 10, "Children's Week",         201,  40320, 10080 },
            { 11, "Harvest Festival",        321, 525600, 10080 },
            { 12, "Hallow's End",            324, 525600, 20160 },
        };

        StockEventRecord const* FindStockRecord(uint16 id)
        {
            auto const end = std::end(StockCatalogue);
            auto const record = std::lower_bound(std::begin(StockCatalogue), end, id,
                [](StockEventRecord const& entry, uint16 value) { return entry.id < value; });
            return record != end && record->id == id ? record : nullptr;
        }
    }

    char Classify(uint16 id, GameEventData const& event)
    {
        if (StockEventRecord const* record = FindStockRecord(id))
        {
            if (record->category == 'A')
            {
                if (event.requiredPhase != 0)
                    return 'C';
                if (event.hardcoded != 0)
                    return 'B';
            }
            return record->category;
        }

        if (event.requiredPhase != 0)
            return 'C';
        if (event.hardcoded != 0)
            return 'B';
        return 'E';
    }

    EventMetadata Describe(uint16 id, GameEventData const& /*event*/)
    {
        if (StockEventRecord const* record = FindStockRecord(id))
            return { record->group, record->origin, record->parent, record->children };

        return { "unclassified", "unknown", 0, "" };
    }

    char const* ManagementRestriction(uint16 id, GameEventData const& event)
    {
        if (!event.isValid())
            return "Event has an invalid zero-length schedule.";

        if (event.requiredPhase != 0)
            return "Event is gated by a realm content phase.";

        char const category = Classify(id, event);
        if (category == 'D')
            return "Event is a dependent child or internal sub-event.";
        if (event.disabled != 0)
            return "Event is disabled in the loaded native catalogue.";

        switch (category)
        {
            case 'A':
                break;
            case 'B':
                return "Event has a special, coordinated, or reward-coupled lifecycle.";
            case 'C':
                return "Event affects protected realm progression or content gates.";
            default:
                return "Event is unverified or unsupported for manual lifecycle.";
        }

        if (event.hardcoded != 0 || ScriptRegistry<GameEventScript>::GetScriptById(id))
            return "Event has a native or module-provided lifecycle handler.";

        for (auto const& identity : ReviewedEvents)
        {
            if (identity.id == id && event.description == identity.description && event.holiday_id == identity.holiday &&
                event.occurence == identity.recurrence && event.length == identity.duration &&
                event.start > 0 && event.end > event.start)
                return nullptr;
        }
        return "The loaded event does not match a reviewed lifecycle identity.";
    }

    bool CanManage(uint16 id, GameEventData const& event)
    {
        return ManagementRestriction(id, event) == nullptr;
    }

    bool CanRestart(uint16 id, GameEventData const& event)
    {
        if (!CanManage(id, event))
            return false;

        StockEventRecord const* record = FindStockRecord(id);
        return record != nullptr && record->allowRestart;
    }
}
