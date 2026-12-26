local Addon = AzerothEvents
local Protocol = Addon.Protocol
local Text = Addon.Text
local Timeout = 5
local RequestInterval = 0.35
local CatalogueLimit = 2048
local HistoryLimit = 120

Addon.rows = {}
Addon.history = {}
Addon.names = {}
Addon.view = "catalogue"
Addon.status = Text.idle
Addon.connection = "offline"
Addon.stale = true

local function setStatus(message, failed)
    Addon.status = message
    Addon.statusFailed = failed
    if Addon.Render then
        Addon.Render()
    end
end

local function loadSettings()
    if type(AzerothEventsDB) ~= "table" then
        AzerothEventsDB = {}
    end
    local settings = AzerothEventsDB
    if not Text.filters[settings.filter] then
        settings.filter = "all"
    end
    if not Text.sorts[settings.sort] then
        settings.sort = "id"
    end
    if type(settings.group) ~= "string" or not string.find(settings.group, "^[A-Za-z0-9_%-]+$") then
        settings.group = nil
    end
    if settings.refresh ~= 0 and settings.refresh ~= 30
        and settings.refresh ~= 60 and settings.refresh ~= 120 then
        settings.refresh = 0
    end
    settings.minimap = settings.minimap ~= false

    local favorites = {}
    if type(settings.favorites) == "table" then
        for id, value in pairs(settings.favorites) do
            if type(id) == "number" and id > 0 and id <= 65535 and id == math.floor(id) and value == true then
                favorites[id] = true
            end
        end
    end
    settings.favorites = favorites

    if type(settings.requestID) ~= "number" or settings.requestID < 0
        or settings.requestID >= Protocol.maxRequestID or settings.requestID ~= math.floor(settings.requestID) then
        settings.requestID = math.mod(math.floor(GetTime() * 1000), Protocol.maxRequestID)
    end
    Addon.settings = settings
    if Addon.ApplySettings then
        Addon.ApplySettings()
    end
end

local function refreshPeriod()
    local preference = Addon.settings.refresh
    if not preference or preference == 0 then
        return nil
    end
    local minimum = Addon.serverRefresh
    if minimum == 0 then
        return nil
    end
    return math.max(preference, minimum or preference)
end

function Addon.ResetRefresh()
    local interval = refreshPeriod()
    Addon.refreshAt = interval and (GetTime() + interval) or nil
end

local function failure(message, request, connection)
    Addon.pending = nil
    Addon.job = nil
    Addon.stale = true
    Addon.detail = nil
    if connection then
        Addon.connection = connection
        if connection == "offline" or connection == "incompatible" then
            Addon.serverRefresh = nil
            Addon.serverTime = nil
        end
    end
    if request and Protocol.IsMutation(request.verb) then
        message = message .. " " .. Text.uncertain
    end
    Addon.ResetRefresh()
    setStatus(message, true)
end

local function canSend(now)
    return not Addon.pending and (not Addon.lastSent or now - Addon.lastSent >= RequestInterval)
end

local function send(verb, value)
    local now = GetTime()
    if not canSend(now) then
        return false
    end
    local player = UnitName("player")
    if not player or player == "" then
        failure(Text.dispatchFailed, nil, "offline")
        return false
    end
    local settings = Addon.settings
    local requestID = settings.requestID + 1
    local command = Protocol.Command(verb, requestID, value)
    if not command then
        failure(Text.dispatchFailed, nil, "offline")
        return false
    end
    settings.requestID = math.mod(requestID, Protocol.maxRequestID)
    Addon.lastSent = now

    local request = Protocol.NewRequest(verb, requestID, value)
    request.deadline = now + Timeout
    Addon.pending = request
    setStatus(verb == "hello" and Text.connecting or Text.pending, false)
    if not pcall(SendChatMessage, command, "WHISPER", nil, player) then
        failure(Text.dispatchFailed, request, "offline")
        return false
    end
    return true
end

local function sendJob(now)
    local job = Addon.job
    if not job or not Addon.visible or not canSend(now) then
        return
    end
    if job.needsHello or Addon.connection ~= "ready" then
        send("hello")
    else
        send(job.verb, job.value)
    end
end

function Addon.SelectedRow()
    for _, row in ipairs(Addon.rows) do
        if row.id == Addon.selected then
            return row
        end
    end
    return nil
end

function Addon.Refresh(needsHello)
    if not Addon.settings or Addon.pending or Addon.job or not Addon.visible then
        return false
    end
    local verb = "list"
    if Addon.view == "history" or Addon.view == "active" then
        verb = Addon.view
    end
    Addon.job = { verb = verb, value = 0, rows = {}, count = 0, needsHello = needsHello }
    sendJob(GetTime())
    return true
end

function Addon.SetView(view)
    if view == Addon.view or Addon.pending or Addon.job then
        return false
    end
    local oldView = Addon.view
    Addon.view = view
    Addon.selected = nil
    Addon.detail = nil
    if not Addon.stale and (oldView == "catalogue" or oldView == "favorites")
        and (view == "catalogue" or view == "favorites") then
        Addon.Render()
        return true
    end
    Addon.rows = {}
    Addon.activeCount = nil
    Addon.stale = true
    if view == "history" then
        Addon.history = {}
    end
    setStatus(Text.idle, false)
    return true
end

function Addon.Inspect(verb)
    if not Addon.selected or Addon.pending or Addon.job or Addon.connection ~= "ready" then
        return false
    end
    Addon.job = { verb = verb or "status", value = Addon.selected }
    sendJob(GetTime())
    return true
end

function Addon.Select(id)
    if Addon.selected ~= id then
        Addon.selected = id
        Addon.detail = nil
        if not Addon.Inspect("info") then
            Addon.inspectAfterRequest = id
        end
        Addon.Render()
    end
end

function Addon.CanOperate(verb)
    if not Addon.visible or Addon.connection ~= "ready" or Addon.stale or Addon.pending
        or Addon.job or Addon.reopenRefresh or not Addon.detail then
        return false
    end
    local row = Addon.SelectedRow()
    if not row or Addon.detail.id ~= row.id or row.hardcoded then
        return false
    end
    local bit = 4
    if verb == "start" then
        bit = 1
    elseif verb == "stop" then
        bit = 2
    elseif verb ~= "restart" then
        return false
    end
    return math.mod(math.floor(row.mask / bit), 2) ~= 0 and row.active == (verb ~= "start")
end

function Addon.Mutate(verb, eventID)
    if Addon.selected ~= eventID or not Addon.CanOperate(verb) then
        return false
    end
    if not canSend(GetTime()) then
        setStatus(Text.tryShortly, true)
        return false
    end
    return send(verb, eventID)
end

function Addon.SetVisible(visible)
    if not Addon.settings then
        return
    end
    Addon.visible = visible
    if visible then
        Addon.reopenRefresh = nil
        if not Addon.pending and not Addon.job and Addon.stale then
            setStatus(Text.idle, false)
        end
    elseif Addon.job then
        Addon.job = nil
        if Addon.pending and not Protocol.IsMutation(Addon.pending.verb) then
            Addon.pending = nil
        end
    end
    if not visible then
        Addon.inspectAfterRequest = nil
        Addon.reopenRefresh = nil
    end
end

local function recountActive()
    local count = 0
    for _, row in ipairs(Addon.rows) do
        if row.active then
            count = count + 1
        end
    end
    Addon.activeCount = count
end

local function applyInfo(request)
    local row = request.info
    if not row or not request.detail then
        return
    end
    for index, previous in ipairs(Addon.rows) do
        if previous.id == row.id then
            if Addon.view == "active" and not row.active then
                table.remove(Addon.rows, index)
                Addon.selected = nil
                Addon.detail = nil
            else
                Addon.rows[index] = row
            end
            break
        end
    end
    if Addon.selected == row.id then
        request.detail.id = row.id
        Addon.detail = request.detail
    end
    recountActive()
end

local function finishPage(request)
    local job = Addon.job
    if not job or job.verb ~= request.verb then
        return
    end
    local history = job.verb == "history"
    for _, row in ipairs(request.rows) do
        if job.count == (history and HistoryLimit or CatalogueLimit) then
            job.truncated = true
            break
        end
        job.count = job.count + 1
        job.rows[job.count] = row
    end
    if request.nextCursor ~= 0 and job.count == (history and HistoryLimit or CatalogueLimit) then
        job.truncated = true
    end

    if request.nextCursor ~= 0 and not job.truncated then
        job.value = request.nextCursor
        setStatus(Text.pending, false)
        return
    end

    Addon.job = nil
    Addon.stale = false
    if history then
        Addon.history = job.rows
    else
        Addon.rows = job.rows
        Addon.names = {}
        for _, row in ipairs(Addon.rows) do
            Addon.names[row.id] = row.description
        end
        recountActive()
        Addon.detail = nil
        if Addon.SelectedRow() then
            Addon.inspectAfterRequest = nil
            Addon.Inspect("status")
        else
            Addon.selected = nil
        end
    end
    Addon.ResetRefresh()
    setStatus(job.truncated and Text.truncated or Text.received, job.truncated)
end

local function receive(line)
    local request = Addon.pending
    if not request then
        return
    end
    local outcome = Protocol.Receive(request, line)
    if outcome == "incompatible" then
        failure(Text.incompatible, request, "incompatible")
        return
    elseif outcome == "invalid" then
        failure(Text.invalid, request)
        return
    elseif outcome ~= "complete" then
        return
    end

    Addon.pending = nil
    if request.error then
        if request.code == "version_mismatch" then
            failure(Text.incompatible, request, "incompatible")
            return
        end
        if request.info and request.detail then
            Addon.job = nil
            applyInfo(request)
            Addon.ResetRefresh()
            setStatus(request.error, true)
        else
            local connection
            if request.verb == "hello" or request.code == "disabled" or request.code == "module_disabled" then
                connection = "offline"
            end
            failure(request.error, nil, connection)
        end
        return
    end

    if request.hello then
        Addon.connection = "ready"
        Addon.serverRefresh = request.hello.seconds
        Addon.serverTime = request.hello.time
        if Addon.job then
            Addon.job.needsHello = false
        end
        Addon.ResetRefresh()
        setStatus(Text.connected, false)
    elseif request.meta then
        finishPage(request)
    else
        Addon.job = nil
        applyInfo(request)
        Addon.ResetRefresh()
        setStatus(request.ok or Text.received, false)
    end
end

local function hookChat()
    if Addon.chatHooked or type(ChatFrame_OnEvent) ~= "function" then
        return
    end
    Addon.chatHooked = true
    local previousChatFrameOnEvent = ChatFrame_OnEvent
    ChatFrame_OnEvent = function(chatEvent)
        local activeEvent = chatEvent or event
        if activeEvent == "CHAT_MSG_SYSTEM" and type(arg1) == "string"
            and string.find(arg1, "^AZEROTHEVENTS|[0-9]+|[0-9]+|") then
            return
        end
        return previousChatFrameOnEvent(chatEvent)
    end
end

local listener = CreateFrame("Frame")
listener:RegisterEvent("ADDON_LOADED")
listener:RegisterEvent("CHAT_MSG_SYSTEM")
listener:SetScript("OnEvent", function()
    if event == "ADDON_LOADED" and arg1 == "AzerothEvents" then
        hookChat()
        loadSettings()
        this:UnregisterEvent("ADDON_LOADED")
    elseif event == "CHAT_MSG_SYSTEM" then
        receive(arg1)
    end
end)
listener:SetScript("OnUpdate", function()
    local now = GetTime()
    local request = Addon.pending
    if request then
        if now >= request.deadline then
            local message = request.verb == "hello" and Text.unavailable or Text.timeout
            failure(message, request, "offline")
        end
        return
    end
    if not Addon.visible or not Addon.settings then
        return
    end
    if Addon.job then
        sendJob(now)
    elseif Addon.reopenRefresh then
        Addon.reopenRefresh = not Addon.Refresh(true)
    elseif Addon.inspectAfterRequest then
        local id = Addon.inspectAfterRequest
        Addon.inspectAfterRequest = nil
        if id == Addon.selected and Addon.SelectedRow() then
            Addon.Inspect("status")
        end
    elseif Addon.refreshAt and now >= Addon.refreshAt then
        Addon.Refresh()
    end
end)
