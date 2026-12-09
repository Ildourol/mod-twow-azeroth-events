local Addon = AzerothEvents

-- Reviewed stock event names and world positions. Never construct commands
-- from the server-supplied event descriptions or from user input.
local destinations = {
    [1] = { name = "Midsummer Fire Festival",
        Alliance = { "Stormwind festival camp", ".go xyz -8831.34 871.603 98.7346 0" },
        Horde = { "Orgrimmar festival camp", ".go xyz 1950.21 -4277.09 30.3329 1" } },
    [2] = { name = "Feast of Winter Veil",
        Alliance = { "Greatfather Winter, Ironforge", ".go xyz -4914.36 -976.11 501.453 0" },
        Horde = { "Great-father Winter, Orgrimmar", ".go xyz 1626.74 -4416.81 15.5537 1" } },
    [4] = { name = "Darkmoon Faire (Elwynn)", site = { "Darkmoon Faire, Elwynn", ".go xyz -9554.4 81.7822 59.0065 0" } },
    [5] = { name = "Darkmoon Faire (Mulgore)", site = { "Darkmoon Faire, Mulgore", ".go xyz -1574.88 139.981 -7.72747 1" } },
    [10] = { name = "Children's Week",
        Alliance = { "Stormwind Orphan Matron", ".go xyz -8621.17 744.422 96.8627 0" },
        Horde = { "Orgrimmar Orphan Matron", ".go xyz 2038.21 -4672.55 25.1536 1" } },
    [11] = { name = "Harvest Festival",
        Alliance = { "Harvest Festival, Ironforge gates", ".go xyz -5060.04 -788.611 495.148 0" },
        Horde = { "Harvest Festival, Orgrimmar gates", ".go xyz 1322.99 -4400.1 27.2511 1" } },
    [12] = { name = "Hallow's End",
        Alliance = { "Sergeant Hartman, Southshore", ".go xyz -826.324 -532.834 14.45 0" },
        Horde = { "Wickerman festival, Tirisfal", ".go xyz 1760.69 510.543 36.0153 0" } },
    [15] = { name = "Stranglethorn Fishing Extravaganza: Tournament",
        site = { "Fishing tournament turn-in, Booty Bay", ".go xyz -14436.9 472.986 15.3296 0" } },
    [16] = { name = "Gurubashi Arena Booty Run", site = { "Gurubashi Arena", ".tele GurubashiArena" } },
}

function Addon.TravelDestination(row)
    local event = row and destinations[row.id]
    if not event or event.name ~= row.description then
        return nil
    end
    local faction = UnitFactionGroup("player")
    return event.site or event[faction]
end

function Addon.TravelToSelection(id)
    if Addon.connection ~= "ready" or Addon.stale or Addon.pending or Addon.job then
        return false
    end
    local row = Addon.SelectedRow()
    local destination = row and row.id == id and Addon.TravelDestination(row)
    local name = UnitName("player")
    if not destination or not name then
        return false
    end
    return pcall(SendChatMessage, destination[2], "WHISPER", nil, name)
end
