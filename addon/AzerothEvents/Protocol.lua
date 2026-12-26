local Addon = AzerothEvents
local Protocol = {}
Addon.Protocol = Protocol

local MaxRequestID = 2147483647
local MaxEventID = 65535
local MaxHistoryID = 4294967295
local MaxExactInteger = 9007199254740991
local PageSize = 12
local token = "([A-Za-z0-9_%-]+)"
local successCodes = { start = "started", stop = "stopped", restart = "restarted" }

Protocol.maxRequestID = MaxRequestID
Protocol.maxRows = PageSize

local function decimal(text, minimum, maximum)
    if type(text) ~= "string" or not string.find(text, "^[0-9]+$") then
        return nil
    end
    local number = tonumber(text)
    if not number or number < minimum or number > maximum or string.format("%.0f", number) ~= text then
        return nil
    end
    return number
end

function Protocol.IsMutation(verb)
    return successCodes[verb] ~= nil
end

local function isPage(verb)
    return verb == "list" or verb == "active" or verb == "history"
end

local function maxValue(verb)
    return verb == "history" and MaxHistoryID or MaxEventID
end

function Protocol.Command(verb, requestID, value)
    if type(verb) ~= "string" or not decimal(tostring(requestID), 1, MaxRequestID) then
        return nil
    end
    local command = ".azerothevents v2 " .. verb .. " " .. string.format("%.0f", requestID)
    if verb == "hello" then
        if value == nil then
            return command
        end
        return nil
    end
    if not isPage(verb) and not Protocol.IsMutation(verb) and verb ~= "info" and verb ~= "status" then
        return nil
    end
    if type(value) ~= "number" or not decimal(string.format("%.0f", value), isPage(verb) and 0 or 1, maxValue(verb))
        or value ~= math.floor(value) then
        return nil
    end
    return command .. " " .. string.format("%.0f", value)
end

function Protocol.NewRequest(verb, requestID, value)
    return {
        verb = verb,
        id = requestID,
        value = value,
        rows = {},
        rowPayloads = {},
        rowCount = 0,
    }
end

local function parseEvent(payload)
    local _, _, idText, active, enabled, safety, cap, group, hardcoded, origin, description =
        string.find(payload, "^([0-9]+)|([01])|([01])|([ABCDE])|([0-7])|" .. token .. "|([01])|" .. token .. "|([^|]*)$")
    local id = decimal(idText, 1, MaxEventID)
    local mask = tonumber(cap)
    if not id or not mask or (mask ~= 0 and hardcoded ~= "0")
        or (origin ~= "unknown" and origin ~= "vanilla" and origin ~= "turtle") then
        return nil
    end
    return {
        id = id,
        active = active == "1",
        enabled = enabled == "1",
        safety = safety,
        mask = mask,
        group = group,
        hardcoded = hardcoded == "1",
        origin = origin,
        description = description,
    }
end

local function parseDetails(payload)
    local _, _, hardcoded, phase, starts, ends, recurrence, duration, origin, parent, children, reason =
        string.find(payload, "^([01])|([0-9]+)|([0-9]+)|([0-9]+)|([0-9]+)|([0-9]+)|" .. token ..
            "|([0-9]+)|([0-9,]*)|([^|]*)$")
    if not hardcoded then
        return nil
    end
    phase = decimal(phase, 0, 255)
    starts = decimal(starts, 0, MaxExactInteger)
    ends = decimal(ends, 0, MaxExactInteger)
    recurrence = decimal(recurrence, 0, MaxHistoryID)
    duration = decimal(duration, 0, MaxHistoryID)
    parent = decimal(parent, 0, MaxEventID)
    if not phase or not starts or not ends or not recurrence or not duration or not parent then
        return nil
    end

    local childIDs = {}
    local known = {}
    if children ~= "" then
        local offset = 1
        while offset <= string.len(children) do
            local first, last, digits = string.find(children, "([0-9]+)", offset)
            local id = decimal(digits, 1, MaxEventID)
            if first ~= offset or not id or known[id] then
                return nil
            end
            known[id] = true
            table.insert(childIDs, id)
            if last == string.len(children) then
                break
            end
            if string.sub(children, last + 1, last + 1) ~= "," or last + 1 == string.len(children) then
                return nil
            end
            offset = last + 2
        end
    end

    return {
        hardcoded = hardcoded == "1", phase = phase, starts = starts, ends = ends,
        recurrence = recurrence, duration = duration, origin = origin,
        parent = parent, children = childIDs, reason = reason,
    }
end

local function parseLog(payload)
    local _, _, sequence, time, eventID, action, code =
        string.find(payload, "^([0-9]+)|([0-9]+)|([0-9]+)|" .. token .. "|" .. token .. "$")
    sequence = decimal(sequence, 1, MaxHistoryID)
    time = decimal(time, 0, MaxExactInteger)
    eventID = decimal(eventID, 0, MaxEventID)
    if not sequence or not time or not eventID then
        return nil
    end
    return { id = sequence, time = time, eventID = eventID, action = action, code = code }
end

local function completed(request)
    if request.error then
        return not request.ok and not request.meta and not request.hello
            and ((request.info and request.detail) or not request.info)
    end
    if request.verb == "hello" then
        return request.hello
    end
    if isPage(request.verb) then
        local last = request.rows[request.rowCount]
        return request.meta and request.rowCount == request.expectedRows
            and (request.nextCursor == 0 or (last and last.id == request.nextCursor))
    end
    if not request.info or not request.detail then
        return false
    end
    if Protocol.IsMutation(request.verb) then
        return request.ok and request.info.active == (request.verb ~= "stop")
    end
    return not request.ok
end

local function receivePage(request, kind, payload)
    local descending = request.verb == "history"
    if kind == "META" then
        local _, _, cursorText, countText = string.find(payload, "^([0-9]+)|([0-9]+)$")
        local cursor = decimal(cursorText, 0, maxValue(request.verb))
        local count = decimal(countText, 0, PageSize)
        if not cursor or not count or (cursor ~= 0 and count == 0) then
            return "invalid"
        end
        if request.meta and request.meta ~= payload then
            return "invalid"
        end
        request.meta = payload
        request.nextCursor = cursor
        request.expectedRows = count
        return "pending"
    end
    if kind ~= (descending and "LOG" or "ROW") or not request.meta then
        return "invalid"
    end
    local row
    if descending then
        row = parseLog(payload)
    else
        row = parseEvent(payload)
    end
    if not row or (request.verb == "active" and not row.active) then
        return "invalid"
    end
    if request.rowPayloads[row.id] then
        return request.rowPayloads[row.id] == payload and "pending" or "invalid"
    end
    local previous = request.rows[request.rowCount]
    local boundary = previous and previous.id or request.value
    if request.rowCount >= request.expectedRows
        or (descending and boundary ~= 0 and row.id >= boundary)
        or (not descending and row.id <= boundary) then
        return "invalid"
    end
    request.rowCount = request.rowCount + 1
    request.rows[request.rowCount] = row
    request.rowPayloads[row.id] = payload
    return "pending"
end

function Protocol.Receive(request, line)
    if type(line) ~= "string" then
        return "ignore"
    end
    -- ClassicAPI's chat IconFilter escapes "|A" and "|T" as "||A" and "||T"
    -- across server-delivered CHAT_MSG_SYSTEM lines. Restore those delimiters
    -- before header matching and the 255-byte wire-length check.
    if string.find(line, "^AZEROTHEVENTS|") then
        line = string.gsub(line, "||([AT])", "|%1")
    end
    local _, _, version, idText, kind, payload = string.find(line, "^AZEROTHEVENTS|([0-9]+)|([0-9]+)|([A-Z]+)|(.*)$")
    if version ~= "2" then
        if version and decimal(idText, 1, MaxRequestID) == request.id then
            return "incompatible"
        end
        return "ignore"
    end
    if decimal(idText, 1, MaxRequestID) ~= request.id then
        return "ignore"
    end
    if string.len(line) > 255 or string.find(payload, "[%z\1-\31\127]") then
        return "invalid"
    end
    if kind == "END" then
        return payload == "" and completed(request) and "complete" or "invalid"
    end

    local key = string.lower(kind)
    if request.payloads and request.payloads[key] == payload then
        return "pending"
    end
    if request.error or request.ok then
        return "invalid"
    end
    if kind == "ERR" or kind == "OK" then
        local _, _, code, message = string.find(payload, "^" .. token .. "|([^|]+)$")
        if not code or (kind == "OK" and (successCodes[request.verb] ~= code or not request.detail))
            or (kind == "ERR" and (request.meta or request.hello)) then
            return "invalid"
        end
        request.code = code
        if kind == "ERR" then
            request.error = message
        else
            request.ok = message
        end
    elseif isPage(request.verb) then
        return receivePage(request, kind, payload)
    elseif kind == "HELLO" and request.verb == "hello" and not request.hello then
        local _, _, time, seconds = string.find(payload, "^([0-9]+)|([0-9]+)$")
        time = decimal(time, 0, MaxExactInteger)
        seconds = decimal(seconds, 0, 86400)
        if not time or not seconds then
            return "invalid"
        end
        request.hello = { time = time, seconds = seconds }
    elseif request.verb ~= "hello" and kind == "INFO" and not request.info then
        local row = parseEvent(payload)
        if not row or row.id ~= request.value then
            return "invalid"
        end
        request.info = row
    elseif request.verb ~= "hello" and kind == "DETAIL" and request.info and not request.detail then
        local detail = parseDetails(payload)
        if not detail or detail.hardcoded ~= request.info.hardcoded or detail.origin ~= request.info.origin then
            return "invalid"
        end
        request.detail = detail
    else
        return "invalid"
    end

    request.payloads = request.payloads or {}
    request.payloads[key] = payload
    return "pending"
end
