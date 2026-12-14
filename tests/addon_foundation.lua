-- Run from the module root with a Lua 5.0 or 5.1 interpreter.
local function equal(actual, expected)
    if actual ~= expected then
        error("expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

dofile("addon/AzerothEvents/Localization.lua")
dofile("addon/AzerothEvents/Protocol.lua")

local Protocol = AzerothEvents.Protocol
local inactive = "11|0|1|A|7|seasonal|0|vanilla|Harvest Festival"
local active = "11|1|1|A|7|seasonal|0|vanilla|Harvest Festival"
local protected = "17|0|0|C|0|invasion|1|vanilla|Scourge Invasion"
local details = "0|0|1754617577|1764617577|525600|10080|vanilla|0||Native scheduler may reverse the change."
local protectedDetails = "1|6|0|0|0|0|vanilla|0|18,19|Protected progression"
local function line(id, kind, payload)
    return "AZEROTHEVENTS|2|" .. id .. "|" .. kind .. "|" .. payload
end
local function input(request, kind, payload, expected)
    equal(Protocol.Receive(request, line(request.id, kind, payload)), expected)
end

equal(Protocol.Command("hello", 1), ".azerothevents v2 hello 1")
equal(Protocol.Command("hello", 1, 0), nil)
equal(Protocol.Command("list", 2147483647, 0), ".azerothevents v2 list 2147483647 0")
equal(Protocol.Command("history", 2147483647, 4294967295), ".azerothevents v2 history 2147483647 4294967295")
equal(Protocol.Command("stop", 0, 3), nil)
equal(Protocol.Command("stop", 1, 65536), nil)
equal(Protocol.Command("start now", 1, 3), nil)
equal(Protocol.Command(nil, 1, 3), nil)
equal(Protocol.Command("start", 1, "1 4"), nil)
equal(Protocol.Command("start", 1, 4.5), nil)

local request = Protocol.NewRequest("hello", 5)
equal(Protocol.Receive(request, "unrelated chat"), "ignore")
equal(Protocol.Receive(request, line(4, "END", "")), "ignore")
equal(Protocol.Receive(request, "AZEROTHEVENTS|1|5|END|"), "incompatible")
input(request, "END", "", "invalid")
input(request, "HELLO", "1754617577|30", "pending")
input(request, "HELLO", "1754617577|30", "pending")
input(request, "END", "", "complete")
equal(request.hello.seconds, 30)

request = Protocol.NewRequest("list", 5, 0)
input(request, "META", "17|2", "pending")
input(request, "ROW", inactive, "pending")
input(request, "ROW", inactive, "pending")
input(request, "ROW", protected, "pending")
input(request, "END", "", "complete")
equal(request.rowCount, 2)
equal(request.rows[1].mask, 7)
equal(request.rows[2].hardcoded, true)
equal(request.rows[2].enabled, false)

request = Protocol.NewRequest("list", 5, 17)
input(request, "ROW", "22|0|1|E|0|unclassified|0|unknown|Known event", "invalid")
input(request, "META", "31|2", "pending")
input(request, "ROW", "22|0|1|E|0|unclassified|0|unknown|Known event", "pending")
input(request, "END", "", "invalid")
input(request, "ROW", "22|0|1|E|0|unclassified|0|unknown|Conflicting event", "invalid")

request = Protocol.NewRequest("list", 5, 31)
input(request, "META", "31|0", "invalid")
input(request, "META", "0|13", "invalid")
input(request, "META", "0|1", "pending")
input(request, "ROW", "33|0|0|B|7|seasonal|0|vanilla|Disabled manageable", "pending")
input(request, "ROW", "34|0|1|A|1|seasonal|1|vanilla|Hardcoded with capability", "invalid")
input(request, "ROW", "33|0|0|A|0|seasonal|0|unknown|Extra|column", "invalid")
input(request, "ROW", "33|0|0|A|0|seasonal|0|unknown|Control\ncharacter", "invalid")
input(request, "ROW", "33|0|0|A|0|seasonal|0|unknown|" .. string.rep("a", 256), "invalid")

request = Protocol.NewRequest("start", 6, 11)
input(request, "INFO", protected, "invalid")
input(request, "DETAIL", details, "invalid")
input(request, "OK", "started|Started", "invalid")
input(request, "INFO", active, "pending")
input(request, "DETAIL", protectedDetails, "invalid")
input(request, "DETAIL", details, "pending")
input(request, "OK", "restarted|Restarted instead", "invalid")
input(request, "OK", "started|Started", "pending")
input(request, "INFO", active, "pending")
input(request, "END", "", "complete")

request = Protocol.NewRequest("stop", 6, 11)
input(request, "INFO", active, "pending")
input(request, "DETAIL", details, "pending")
input(request, "OK", "stopped|Stopped", "pending")
input(request, "END", "", "invalid")

request = Protocol.NewRequest("start", 6, 17)
input(request, "INFO", protected, "pending")
input(request, "DETAIL", protectedDetails, "pending")
input(request, "ERR", "protected|Protected progression.", "pending")
input(request, "END", "", "complete")
equal(request.info.active, false)
equal(request.detail.children[2], 19)
equal(request.code, "protected")

request = Protocol.NewRequest("active", 8, 0)
input(request, "META", "0|1", "pending")
input(request, "ROW", inactive, "invalid")

request = Protocol.NewRequest("history", 8, 301)
input(request, "META", "0|2", "pending")
input(request, "LOG", "301|1754617577|11|start|started", "invalid")
input(request, "LOG", "300|1754617577|11|start|started", "pending")
input(request, "LOG", "299|1754617560|17|stop|protected", "pending")
input(request, "END", "", "complete")
equal(request.rows[1].eventID, 11)

-- Minimal FrameXML stand-ins exercise the real addon entry points and event callbacks.
local now = 5
local clientFrames = {}
local sent = {}
local failDispatch
local popup
local methods = {}
local frameMeta = { __index = methods }
local function invoke(frame, entry)
    if frame.scripts[entry] then
        local previous = this
        this = frame
        frame.scripts[entry]()
        this = previous
    end
end

UISpecialFrames = {}
SlashCmdList = {}
StaticPopupDialogs = {}
ACCEPT = "Accept"
CANCEL = "Cancel"

function GetTime() return now end
function UnitName(unit)
    equal(unit, "player")
    return "Testgm"
end
function SendChatMessage(command, chatType, language, target)
    equal(chatType, "WHISPER")
    equal(language, nil)
    equal(target, "Testgm")
    if failDispatch then
        error("Simulated chat dispatch failure")
    end
    table.insert(sent, command)
end
function StaticPopup_Show(name, message)
    equal(type(message), "string")
    popup = name
end
function StaticPopup_Hide(name)
    if popup == name then
        popup = nil
    end
end

function methods:SetScript(name, callback)
    -- FontStrings are regions, not frames. UI code must never attach scripts to them.
    if self.kind == "FontString" or self.kind == "Texture" then
        error("region does not support scripts")
    end
    self.scripts[name] = callback
end
function methods:CreateFontString() return CreateFrame("FontString") end
function methods:CreateTexture() return CreateFrame("Texture") end
function methods:IsShown() return self.shown end
function methods:Show()
    if not self.shown then
        self.shown = true
        invoke(self, "OnShow")
    end
end
function methods:Hide()
    if self.shown then
        self.shown = false
        invoke(self, "OnHide")
    end
end
function methods:Enable()
    if self.kind == "Slider" then
        error("Slider does not support Enable in Vanilla")
    end
    self.disabled = false
end
function methods:Disable()
    if self.kind == "Slider" then
        error("Slider does not support Disable in Vanilla")
    end
    self.disabled = true
end
function methods:SetText(text) self.text = text end
function methods:GetText() return self.text end
function methods:GetCenter() return 400, 300 end
function CreateFrame(kind, name)
    local frame = setmetatable({ scripts = {}, shown = true, disabled = false, kind = kind }, frameMeta)
    table.insert(clientFrames, frame)
    if name then
        _G[name] = frame
    end
    return frame
end
function methods:SetMinMaxValues(minVal, maxVal)
    self.minVal, self.maxVal = minVal, maxVal
end
function methods:SetValue(val)
    local minVal = self.minVal or 0
    local maxVal = self.maxVal or 0
    val = math.max(minVal, math.min(maxVal, val))
    if self.val ~= val then
        self.val = val
        arg1 = val
        invoke(self, "OnValueChanged")
        arg1 = nil
    end
end
function methods:GetValue() return self.val or 0 end
for _, method in ipairs({
    "SetWidth", "SetHeight", "SetPoint", "SetFrameStrata", "SetBackdrop",
    "EnableMouse", "SetMovable", "RegisterForDrag", "SetHighlightTexture",
    "SetJustifyH", "SetAllPoints", "SetTexture", "SetFontObject", "SetBackdropColor",
    "SetAutoFocus", "SetMaxLetters", "SetTextColor", "RegisterEvent", "UnregisterEvent",
    "StopMovingOrSizing", "ClearFocus", "ClearAllPoints", "EnableMouseWheel",
    "SetOrientation", "SetThumbTexture", "SetValueStep", "SetAlpha",
}) do
    methods[method] = function() end
end

local chatMessages = {}
function ChatFrame_OnEvent(chatEvent)
    if (chatEvent or event) == "CHAT_MSG_SYSTEM" then
        table.insert(chatMessages, arg1)
    end
end

UIParent = CreateFrame("Frame", "UIParent")
Minimap = CreateFrame("Frame", "Minimap")
function UnitFactionGroup() return "Alliance" end
dofile("addon/AzerothEvents/Core.lua")
local listener = clientFrames[3]
dofile("addon/AzerothEvents/Travel.lua")
dofile("addon/AzerothEvents/UI.lua")
local Addon = AzerothEvents

local checked = {}
local function checkUpvalues(callback)
    if checked[callback] then return end
    checked[callback] = true
    assert(debug.getinfo(callback, "u").nups <= 32, "Vanilla upvalue limit exceeded")
    for index = 1, 32 do
        local _, value = debug.getupvalue(callback, index)
        if type(value) == "function" then checkUpvalues(value) end
    end
end
checkUpvalues(Addon.Render)
for _, frame in ipairs(clientFrames) do
    for _, callback in pairs(frame.scripts) do checkUpvalues(callback) end
end
assert(AzerothEventsMinimapButton.scripts.OnClick)

local function gameEvent(name, argument)
    event, arg1 = name, argument
    invoke(listener, "OnEvent")
    event, arg1 = nil, nil
end
local function reply(kind, payload)
    gameEvent("CHAT_MSG_SYSTEM", line(Addon.pending.id, kind, payload))
end
local function click(control)
    equal(control.disabled, false)
    invoke(control, "OnClick")
end
local function advance(time)
    now = time
    invoke(listener, "OnUpdate")
end
local function command(verb, value)
    local base = string.format(".azerothevents v2 %s %d", verb, Addon.pending.id)
    if value then
        base = base .. " " .. value
    end
    equal(sent[table.getn(sent)], base)
end
local function inspectSuccess(info, detail)
    reply("INFO", info)
    reply("DETAIL", detail)
    reply("END", "")
end

gameEvent("ADDON_LOADED", "AzerothEvents")
equal(table.getn(sent), 0)
event, arg1 = "CHAT_MSG_SYSTEM", "AZEROTHEVENTS|2|99|HELLO|1754617577|30"
ChatFrame_OnEvent("CHAT_MSG_SYSTEM")
equal(table.getn(chatMessages), 0)
event, arg1 = "CHAT_MSG_SYSTEM", "Normal system message"
ChatFrame_OnEvent("CHAT_MSG_SYSTEM")
equal(table.getn(chatMessages), 1)
equal(chatMessages[1], "Normal system message")
event, arg1 = nil, nil
click(AzerothEventsMinimapButton)
equal(AzerothEventsWindow:IsShown(), true)
command("hello")
reply("HELLO", "1754617577|30")
reply("END", "")
equal(Addon.connection, "ready")
advance(5.2)
equal(table.getn(sent), 1)
advance(5.4)
command("list", 0)
reply("META", "17|2")
reply("ROW", inactive)
reply("ROW", protected)
reply("END", "")
equal(table.getn(Addon.rows), 0)
advance(5.8)
command("list", 17)
reply("META", "0|1")
reply("ROW", "37|0|0|B|0|fair|1|unknown|Darkmoon Faire")
reply("END", "")
equal(table.getn(Addon.rows), 3)
equal(Addon.stale, false)

local function displayedIDs()
    local ids = {}
    for _, frame in ipairs(clientFrames) do
        if frame.shown and frame.eventID then
            table.insert(ids, frame.eventID)
        end
    end
    return table.concat(ids, ",")
end
Addon.settings.sort = "name"
Addon.Render()
equal(displayedIDs(), "37,11,17")
Addon.settings.filter = "hardcoded"
Addon.Render()
equal(displayedIDs(), "37,17")
Addon.settings.filter = "vanilla"
Addon.Render()
equal(displayedIDs(), "11,17")
Addon.settings.filter = "all"
Addon.settings.sort = "id"
AzerothEventsSearch:SetText("darkmoon")
invoke(AzerothEventsSearch, "OnTextChanged")
equal(displayedIDs(), "37")
AzerothEventsSearch:SetText("")
invoke(AzerothEventsSearch, "OnTextChanged")

advance(6.2)
Addon.Select(17)
command("info", 17)
inspectSuccess(protected, protectedDetails)
equal(AzerothEventsTeleportAlliance.disabled, false)
equal(AzerothEventsTeleportHorde.disabled, false)
equal(Addon.TravelDestination({ id = 9999, description = "Unknown" }), nil)
equal(AzerothEventsStart.disabled, true)
equal(AzerothEventsStop.disabled, true)
equal(AzerothEventsRestart.disabled, true)
advance(6.6)
Addon.Select(11)
command("info", 11)
inspectSuccess(inactive, details)
equal(AzerothEventsTeleportAlliance.disabled, false)
equal(AzerothEventsTeleportHorde.disabled, false)
local beforeTravel = table.getn(sent)
click(AzerothEventsTeleportAlliance)
equal(table.getn(sent), beforeTravel)
StaticPopupDialogs[popup].OnCancel()
equal(table.getn(sent), beforeTravel)
click(AzerothEventsTeleportAlliance)
StaticPopupDialogs[popup].OnAccept()
equal(sent[table.getn(sent)], ".go xyz -5060.04 -788.611 495.148 0")
click(AzerothEventsTeleportHorde)
StaticPopupDialogs[popup].OnAccept()
equal(sent[table.getn(sent)], ".go xyz 1322.99 -4400.1 27.2511 1")
equal(Addon.TravelDestination({ id = 11, description = "Custom Event" }), nil)
equal(Addon.TravelToSelection(17), false)
equal(AzerothEventsStart.disabled, false)
equal(AzerothEventsStop.disabled, true)
local sentBefore = table.getn(sent)
click(AzerothEventsStart)
equal(table.getn(sent), sentBefore)
local dialog = StaticPopupDialogs[popup]
dialog.OnCancel()
equal(table.getn(sent), sentBefore)

advance(7)
click(AzerothEventsStart)
dialog.OnAccept()
command("start", 11)
reply("INFO", active)
reply("DETAIL", details)
reply("OK", "started|The native event is active.")
equal(Addon.rows[1].active, false)
reply("END", "")
equal(Addon.rows[1].active, true)
equal(AzerothEventsStop.disabled, false)
equal(AzerothEventsRestart.disabled, false)

advance(7.5)
click(AzerothEventsRestart)
dialog.OnAccept()
command("restart", 11)
reply("INFO", active)
reply("DETAIL", details)
reply("OK", "restarted|The event restarted.")
reply("END", "")
equal(Addon.rows[1].active, true)

click(AzerothEventsFavorite)
equal(Addon.settings.favorites[11], true)
sentBefore = table.getn(sent)
click(AzerothEventsFavorites)
equal(Addon.view, "favorites")
equal(table.getn(sent), sentBefore)
click(AzerothEventsCatalogue)

advance(8)
Addon.Select(11)
command("info", 11)
inspectSuccess(active, details)
advance(8.5)
click(AzerothEventsStop)
dialog.OnAccept()
command("stop", 11)
local timedOut = Addon.pending.id
advance(14)
equal(Addon.pending, nil)
equal(Addon.stale, true)
equal(AzerothEventsStop.disabled, true)
gameEvent("CHAT_MSG_SYSTEM", line(timedOut, "INFO", inactive))
gameEvent("CHAT_MSG_SYSTEM", line(timedOut, "END", ""))
equal(Addon.rows[1].active, true)
equal(Addon.stale, true)

click(AzerothEventsRefresh)
command("hello")
reply("HELLO", "1754617590|30")
reply("END", "")
advance(14.5)
command("list", 0)
reply("META", "0|1")
reply("ROW", inactive)
reply("END", "")
advance(15)
command("status", 11)
inspectSuccess(inactive, details)
equal(Addon.stale, false)
equal(Addon.rows[1].active, false)
equal(AzerothEventsStart.disabled, false)

advance(15.5)
click(AzerothEventsActive)
command("active", 0)
reply("META", "0|0")
reply("END", "")
equal(Addon.activeCount, 0)
advance(16)
click(AzerothEventsHistory)
command("history", 0)
reply("META", "0|1")
reply("LOG", "2|1754617577|11|restart|restarted")
reply("END", "")
equal(Addon.history[1].eventID, 11)

SlashCmdList.AZEROTHEVENTS()
equal(AzerothEventsWindow:IsShown(), false)
sentBefore = table.getn(sent)
advance(100)
equal(table.getn(sent), sentBefore)
SlashCmdList.AZEROTHEVENTS()
command("hello")
reply("HELLO", "1754617677|30")
reply("END", "")
advance(100.5)
command("history", 0)
reply("ERR", "disabled|Azeroth Events is disabled.")
reply("END", "")
equal(Addon.stale, true)
equal(AzerothEventsStart.disabled, true)
advance(131)
command("hello")
gameEvent("CHAT_MSG_SYSTEM", "AZEROTHEVENTS|1|" .. Addon.pending.id .. "|END|")
equal(Addon.connection, "incompatible")

advance(131.5)
click(AzerothEventsCatalogue)
command("hello")
reply("HELLO", "1754617700|0")
reply("END", "")
advance(132)
command("list", 0)
reply("META", "0|1")
reply("ROW", inactive)
reply("END", "")
advance(132.5)
Addon.Select(11)
inspectSuccess(inactive, details)

advance(133)
failDispatch = true
click(AzerothEventsStart)
dialog.OnAccept()
equal(Addon.pending, nil)
equal(Addon.stale, true)
equal(string.find(Addon.status, Addon.Text.dispatchFailed, 1, true) ~= nil, true)
failDispatch = false

advance(133.5)
click(AzerothEventsRefresh)
command("hello")
reply("HELLO", "1754617702|0")
reply("END", "")
advance(134)
command("list", 0)
reply("META", "0|1")
reply("ROW", inactive)
reply("END", "")
advance(134.5)
command("status", 11)
inspectSuccess(inactive, details)
advance(135)
click(AzerothEventsStart)
dialog.OnAccept()
command("start", 11)
SlashCmdList.AZEROTHEVENTS()
SlashCmdList.AZEROTHEVENTS()
reply("INFO", active)
reply("DETAIL", details)
reply("OK", "started|The native event is active.")
reply("END", "")
equal(Addon.rows[1].active, true)
equal(AzerothEventsStop.disabled, true)
advance(135.5)
command("hello")

print("Addon v2 protocol and mocked client checks passed")
