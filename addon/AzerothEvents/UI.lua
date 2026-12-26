local Addon = AzerothEvents
local Text = Addon.Text
local RowCount = 10
local Width, Height = 700, 494
local DialogKey = "AZEROTHEVENTS_CONFIRM_EVENT"
local rows = {}
local filters = {
    "all", "active", "inactive", "disabled", "manageable", "protected", "internal", "hardcoded", "vanilla", "turtle",
}
local sorts = { "id", "name", "category", "state", "management" }
local refreshOptions = { 0, 30, 60, 120 }
local colors = {
    good = { 0.53, 0.86, 0.49 }, error = { 1, 0.44, 0.41 }, dim = { 0.73, 0.76, 0.8 },
    neutral = { 0.92, 0.9, 0.83 }, gold = { 1, 0.82, 0.45 },
}
local offset = 0
local selectedLogID

local window = CreateFrame("Frame", "AzerothEventsWindow", UIParent)
window:SetWidth(Width)
window:SetHeight(Height)
window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
window:SetFrameStrata("DIALOG")
window:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 9, right = 9, top = 9, bottom = 9 },
})
window:EnableMouse(true)
window:SetMovable(true)
if window.SetClampedToScreen then
    window:SetClampedToScreen(true)
end
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", function() this:StartMoving() end)
window:SetScript("OnDragStop", function()
    this:StopMovingOrSizing()
    local x, y = this:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if Addon.settings and x and y and parentX and parentY then
        Addon.settings.x = x - parentX
        Addon.settings.y = y - parentY
    end
end)
window:Hide()
table.insert(UISpecialFrames, "AzerothEventsWindow")

local close = CreateFrame("Button", "AzerothEventsClose", window, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -5, -5)

local function label(parent, text, template, x, y, width, height)
    local fontString = parent:CreateFontString(nil, "OVERLAY", template)
    fontString:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    fontString:SetWidth(width)
    fontString:SetHeight(height)
    fontString:SetJustifyH("LEFT")
    if fontString.SetJustifyV then
        fontString:SetJustifyV("TOP")
    end
    fontString:SetText(text)
    return fontString
end

local function button(name, text, parent, x, y, width, onClick)
    local control = CreateFrame("Button", "AzerothEvents" .. name, parent, "UIPanelButtonTemplate")
    control:SetWidth(width)
    control:SetHeight(24)
    control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    control:SetText(text)
    control:SetScript("OnClick", onClick)
    return control
end

local function tooltip(control, title, body)
    control:SetScript("OnEnter", function()
        if GameTooltip then
            GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
            GameTooltip:SetText(title)
            if body then
                GameTooltip:AddLine(body, 1, 1, 1, true)
            end
            GameTooltip:Show()
        end
    end)
    control:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
end

local function textColor(control, color)
    control:SetTextColor(color[1], color[2], color[3])
end

local function setEnabled(control, enabled)
    if enabled then
        control:Enable()
    else
        control:Disable()
    end
end

local function clockTime(timestamp)
    if timestamp == 0 then
        return Text.unknown
    end
    if type(date) == "function" then
        local success, result = pcall(date, "!%Y-%m-%d %H:%M UTC", timestamp)
        if success and result then
            return result
        end
    end
    return tostring(timestamp)
end

local function titleCase(token)
    local value = string.gsub(token, "[_%-]", " ")
    return string.upper(string.sub(value, 1, 1)) .. string.sub(value, 2)
end

local function eventName(row)
    if row.description ~= "" then
        return row.description
    end
    return Text.unnamed
end

local function groupName(token)
    return Text.groups[token] or titleCase(token)
end

local function stateText(row)
    if Addon.stale then
        return Text.unknown, colors.dim
    end
    if not row.enabled then
        return row.active and Text.active .. " / " .. Text.disabled or Text.disabled, colors.dim
    end
    if row.active then
        return Text.active, colors.good
    end
    return Text.inactive, colors.neutral
end

local function rollover(value, choices)
    for index, choice in ipairs(choices) do
        if choice == value then
            return choices[index + 1]
        end
    end
    return choices[1]
end

local function availableGroups()
    local values, seen = {}, {}
    for _, row in ipairs(Addon.rows) do
        if not seen[row.group] then
            seen[row.group] = true
            table.insert(values, row.group)
        end
    end
    table.sort(values, function(a, b)
        return groupName(a) < groupName(b)
    end)
    return values
end

local settingsPanel
local showHelp = false
local function chooseView(view)
    showHelp = false
    settingsPanel:Hide()
    if Addon.SetView(view) then
        offset = 0
        selectedLogID = nil
    end
    Addon.Render()
end

label(window, Text.title, "GameFontNormalLarge", 21, -16, 300, 22)
local connection = label(window, Text.subtitle, "GameFontHighlightSmall", 22, -39, 405, 16)
local activeSummary = label(window, Text.activeUnknown, "GameFontNormalSmall", 430, -38, 215, 15)
local catalogueTab = button("Catalogue", Text.catalogue, window, 20, -59, 93, function() chooseView("catalogue") end)
local activeTab = button("Active", Text.activeView, window, 116, -59, 72, function() chooseView("active") end)
local favoriteTab = button("Favorites", Text.favoritesView, window, 191, -59, 85, function() chooseView("favorites") end)
local historyTab = button("History", Text.history, window, 279, -59, 75, function() chooseView("history") end)
local refresh = button("Refresh", Text.refresh, window, 398, -59, 76, function() Addon.Refresh() end)
local settings = button("Settings", Text.settings, window, 479, -59, 80, function()
    if settingsPanel:IsShown() then
        settingsPanel:Hide()
    else
        settingsPanel:Show()
    end
end)
button("Help", Text.help, window, 564, -59, 75, function()
    showHelp = not showHelp
    Addon.Render()
end)
tooltip(refresh, Text.refresh, Text.tabTip)

local appliedSearch = ""
local search = CreateFrame("EditBox", "AzerothEventsSearch", window)
search:SetPoint("TOPLEFT", window, "TOPLEFT", 20, -106)
search:SetWidth(268)
search:SetHeight(23)
search:SetFontObject(GameFontHighlightSmall)
search:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
search:SetBackdropColor(0, 0, 0, 0.75)
if search.SetTextInsets then
    search:SetTextInsets(7, 7, 0, 0)
end
search:SetAutoFocus(false)
search:SetMaxLetters(80)
local function applySearch()
    appliedSearch = search:GetText() or ""
    offset = 0
    search:ClearFocus()
    Addon.Render()
end
search:SetScript("OnEscapePressed", function()
    this:SetText(appliedSearch)
    this:ClearFocus()
end)
search:SetScript("OnEnterPressed", applySearch)
local searchButton = button("SearchButton", Text.searchButton, window, 292, -106, 71, applySearch)
local searchLabel = label(window, Text.search, "GameFontHighlightSmall", 24, -90, 339, 15)

local groupFilter = button("GroupFilter", Text.allGroups, window, 20, -135, 125, function()
    Addon.settings.group = rollover(Addon.settings.group, availableGroups())
    offset = 0
    Addon.Render()
end)
local stateFilter = button("StateFilter", Text.filters.all, window, 149, -135, 112, function()
    Addon.settings.filter = rollover(Addon.settings.filter, filters) or "all"
    offset = 0
    Addon.Render()
end)
local sort = button("Sort", Text.sorts.id, window, 264, -135, 99, function()
    Addon.settings.sort = rollover(Addon.settings.sort, sorts) or "id"
    offset = 0
    Addon.Render()
end)

local leftHeader = label(window, Text.nativeEvent, "GameFontNormalSmall", 25, -169, 200, 15)
local centerHeader = label(window, Text.state, "GameFontNormalSmall", 236, -169, 80, 15)
local rightHeader = label(window, "", "GameFontNormalSmall", 309, -169, 78, 15)

local function scrollList(direction)
    offset = math.max(0, offset + direction)
    Addon.Render()
end

local function wireWheel(frame)
    if frame.EnableMouseWheel then
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function()
            if arg1 then
                scrollList(-arg1)
            end
        end)
    end
end
wireWheel(window)

for index = 1, RowCount do
    local row = CreateFrame("Button", nil, window)
    row:SetWidth(343)
    row:SetHeight(23)
    row:SetPoint("TOPLEFT", window, "TOPLEFT", 20, -187 - (index - 1) * 23)
    local selection = row:CreateTexture(nil, "BACKGROUND")
    selection:SetAllPoints(row)
    selection:SetTexture(0.35, 0.27, 0.12, 0.85)
    row.selection = selection
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.title = label(row, "", "GameFontHighlightSmall", 5, -2, 203, 15)
    row.category = label(row, "", "GameFontNormalSmall", 6, -13, 203, 11)
    row.state = label(row, "", "GameFontHighlightSmall", 215, -2, 66, 15)
    row.extra = label(row, "", "GameFontHighlightSmall", 288, -2, 63, 15)
    row:SetScript("OnClick", function()
        if this.eventID then
            showHelp = false
            Addon.Select(this.eventID)
        elseif this.logID then
            showHelp = false
            selectedLogID = this.logID
            Addon.Render()
        end
    end)
    wireWheel(row)
    rows[index] = row
end

local empty = label(window, "", "GameFontHighlightSmall", 25, -189, 338, 42)
local syncingSlider = false
local scrollbar = CreateFrame("Slider", "AzerothEventsScrollBar", window)
scrollbar:SetOrientation("VERTICAL")
scrollbar:SetWidth(16)
scrollbar:SetHeight(RowCount * 23)
scrollbar:SetPoint("TOPLEFT", window, "TOPLEFT", 366, -187)
scrollbar:SetBackdrop({
    bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
    edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
    tile = true, tileSize = 8, edgeSize = 8,
    insets = { left = 3, right = 3, top = 6, bottom = 6 },
})
scrollbar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
scrollbar:SetValueStep(1)
scrollbar:SetMinMaxValues(0, 0)
scrollbar:SetValue(0)
scrollbar:SetScript("OnValueChanged", function()
    if syncingSlider or not arg1 then
        return
    end
    local nextOffset = math.floor(arg1 + 0.5)
    if nextOffset ~= offset then
        offset = nextOffset
        Addon.Render()
    end
end)
wireWheel(scrollbar)

local function updateScrollbar(count)
    local maxOffset = math.max(0, count - RowCount)
    syncingSlider = true
    scrollbar:SetMinMaxValues(0, maxOffset)
    scrollbar:SetValue(offset)
    syncingSlider = false
    if scrollbar.EnableMouse then
        scrollbar:EnableMouse(maxOffset > 0)
    end
    if scrollbar.SetAlpha then
        scrollbar:SetAlpha(maxOffset > 0 and 1 or 0.35)
    end
end

local up = button("Up", Text.up, window, 20, -420, 63, function() scrollList(-RowCount) end)
local down = button("Down", Text.down, window, 88, -420, 69, function() scrollList(RowCount) end)
local position = label(window, "", "GameFontHighlightSmall", 167, -426, 190, 18)
local status = label(window, Text.idle, "GameFontHighlightSmall", 23, -455, 651, 31)

local detailsTitle = label(window, Text.noSelection, "GameFontNormal", 387, -93, 286, 42)
local detailsState = label(window, "", "GameFontHighlightSmall", 389, -139, 280, 20)
local detailBody = label(window, "", "GameFontHighlightSmall", 389, -164, 282, 178)
local detailRefresh = button("Inspect", Text.refreshStatus, window, 387, -348, 131, function()
    Addon.Inspect("status")
end)
local favorite = button("Favorite", Text.addFavorite, window, 525, -348, 144, function()
    local id = Addon.selected
    if id then
        local favorites = Addon.settings.favorites
        if favorites[id] then
            favorites[id] = nil
        else
            favorites[id] = true
        end
        Addon.Render()
    end
end)

local operationButtons = {}
local function confirm(verb)
    if not Addon.CanOperate(verb) then
        return
    end
    local event = Addon.SelectedRow()
    Addon.confirmation = { id = event.id, verb = verb }
    StaticPopup_Show(DialogKey, string.format(Text.confirm, Text[verb], eventName(event), event.id))
end
operationButtons.start = button("Start", Text.start, window, 387, -378, 91, function() confirm("start") end)
operationButtons.stop = button("Stop", Text.stop, window, 482, -378, 91, function() confirm("stop") end)
operationButtons.restart = button("Restart", Text.restart, window, 577, -378, 92, function() confirm("restart") end)

local TravelDialog = "AZEROTHEVENTS_CONFIRM_TRAVEL"
local travelSelection
local function confirmTravel(faction)
    local row = Addon.SelectedRow()
    local destination = Addon.TravelDestination(row, faction)
    if destination then
        travelSelection = { id = row.id, faction = faction }
        StaticPopup_Show(TravelDialog, destination[1])
    end
end
local travelAlliance = button("TeleportAlliance", "Teleport Alliance", window, 387, -408, 138, function()
    confirmTravel("Alliance")
end)
local travelHorde = button("TeleportHorde", "Teleport Horde", window, 531, -408, 138, function()
    confirmTravel("Horde")
end)
StaticPopupDialogs[TravelDialog] = {
    text = "Teleport to %s using your realm's GM command?",
    button1 = ACCEPT, button2 = CANCEL, timeout = 0, hideOnEscape = true,
    OnAccept = function()
        local selection = travelSelection
        travelSelection = nil
        if selection then
            Addon.TravelToSelection(selection.id, selection.faction)
        end
    end,
    OnCancel = function() travelSelection = nil end,
}

StaticPopupDialogs[DialogKey] = {
    text = "%s",
    button1 = ACCEPT,
    button2 = CANCEL,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    OnAccept = function()
        local confirmed = Addon.confirmation
        Addon.confirmation = nil
        if confirmed then
            Addon.Mutate(confirmed.verb, confirmed.id)
        end
    end,
    OnCancel = function() Addon.confirmation = nil end,
}

local minimap
local refreshSetting
local minimapSetting
local function centerWindow()
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    Addon.settings.x, Addon.settings.y = nil, nil
end

settingsPanel = CreateFrame("Frame", "AzerothEventsSettingsPanel", window)
settingsPanel:SetWidth(240)
settingsPanel:SetHeight(160)
settingsPanel:SetPoint("TOPRIGHT", window, "TOPRIGHT", -18, -87)
settingsPanel:SetFrameStrata("FULLSCREEN_DIALOG")
settingsPanel:EnableMouse(true)
settingsPanel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
label(settingsPanel, Text.settings, "GameFontNormal", 13, -12, 197, 15)
refreshSetting = button("RefreshSetting", Text.realmRefresh, settingsPanel, 12, -32, 215, function()
    Addon.settings.refresh = rollover(Addon.settings.refresh, refreshOptions)
    Addon.ResetRefresh()
    Addon.Render()
end)
minimapSetting = button("MinimapSetting", Text.minimapShown, settingsPanel, 12, -61, 215, function()
    Addon.settings.minimap = not Addon.settings.minimap
    Addon.ApplySettings()
    Addon.Render()
end)
button("ResetPosition", Text.resetPosition, settingsPanel, 12, -90, 215, centerWindow)
button("CloseSettings", Text.close, settingsPanel, 12, -119, 215, function() settingsPanel:Hide() end)
settingsPanel:Hide()

function Addon.ApplySettings()
    local preference = Addon.settings
    if type(preference.x) == "number" and type(preference.y) == "number"
        and math.abs(preference.x) <= 1500 and math.abs(preference.y) <= 1000 then
        window:ClearAllPoints()
        window:SetPoint("CENTER", UIParent, "CENTER", preference.x, preference.y)
    end
    if minimap then
        if preference.minimap then
            minimap:Show()
        else
            minimap:Hide()
        end
    end
end

local function filtered(row, settings, query)
    if Addon.view == "favorites" and not settings.favorites[row.id] then
        return false
    end
    if settings.group and row.group ~= settings.group then
        return false
    end
    local filter = settings.filter
    if filter == "active" and not row.active
        or filter == "inactive" and (row.active or not row.enabled)
        or filter == "disabled" and row.enabled
        or filter == "manageable" and row.mask == 0
        or filter == "protected" and row.safety ~= "C"
        or filter == "internal" and row.safety ~= "D"
        or filter == "hardcoded" and not row.hardcoded
        or filter == "vanilla" and row.origin ~= "vanilla"
        or filter == "turtle" and row.origin ~= "turtle" then
        return false
    end
    return query == "" or string.find(string.lower(eventName(row)), query, 1, true)
        or string.find(tostring(row.id), query, 1, true)
        or string.find(string.lower(groupName(row.group)), query, 1, true)
        or string.find(string.lower(Text.safety[row.safety]), query, 1, true)
end

local function sortableValue(row, sortBy)
    if sortBy == "name" then
        return string.lower(eventName(row))
    elseif sortBy == "category" then
        return groupName(row.group)
    elseif sortBy == "state" then
        return row.active and 0 or 1
    elseif sortBy == "management" then
        return row.mask ~= 0 and 0 or 1
    end
    return row.id
end

local function availability(row)
    if Addon.stale then
        return Text.unknown
    end
    if row.safety == "C" then
        return Text.filters.protected
    elseif row.safety == "B" then
        return "Special"
    elseif row.safety == "D" then
        return Text.filters.internal
    elseif row.mask ~= 0 then
        return Text.manageable
    end
    return Text.readOnly
end

local function showEventDetails(selected)
    if showHelp then
        detailsTitle:SetText(Text.help)
        detailsState:SetText("")
        detailBody:SetText(Text.helpBody)
        return
    elseif Addon.view == "history" then
        detailsTitle:SetText(Text.history)
        detailsState:SetText("")
        local details = Text.historyHelp
        for _, entry in ipairs(Addon.history) do
            if entry.id == selectedLogID then
                local name = Addon.names[entry.eventID]
                details = table.concat({
                    "#" .. entry.eventID .. (name and ("  " .. name) or ""),
                    Text.action .. ": " .. titleCase(entry.action),
                    Text.outcome .. ": " .. titleCase(entry.code),
                    clockTime(entry.time),
                    "",
                    Text.historyHelp,
                }, "\n")
                break
            end
        end
        detailBody:SetText(details)
        return
    elseif not selected then
        detailsTitle:SetText(Text.nativeEvent)
        detailsState:SetText("")
        detailBody:SetText(Text.noSelection)
        return
    end

    local state, color = stateText(selected)
    detailsTitle:SetText(string.format("#%d  %s", selected.id, eventName(selected)))
    detailsState:SetText(state .. "  -  " .. Text.safety[selected.safety])
    textColor(detailsState, color)

    local detail = Addon.detail
    if not detail or detail.id ~= selected.id or Addon.stale then
        detailBody:SetText(groupName(selected.group) .. "\n" .. (Addon.job and Text.pending or Text.noDetail))
        return
    end

    local children = {}
    local limit = 12
    for index, id in ipairs(detail.children) do
        if index > limit then
            table.insert(children, "...")
            break
        end
        table.insert(children, "#" .. id)
    end
    local capabilities = {}
    local verbs = { "start", "stop", "restart" }
    for index, verb in ipairs(verbs) do
        local bit = 2 ^ (index - 1)
        if math.mod(math.floor(selected.mask / bit), 2) ~= 0 then
            table.insert(capabilities, Text[verb])
        end
    end
    local values = {
        groupName(selected.group) .. "  /  " .. (detail.hardcoded and Text.hardcoded or Text.standard),
        Text.origin .. ": " .. (Text.origins[detail.origin] or Text.unknown)
            .. "  /  " .. Text.requiredPhase .. ": " .. detail.phase,
        "",
        Text.schedule,
        Text.starts .. ": " .. clockTime(detail.starts),
        Text.ends .. ": " .. clockTime(detail.ends),
        Text.recurrence .. ": " .. (detail.recurrence > 0 and string.format(Text.minute, detail.recurrence) or Text.minuteUnknown),
        Text.duration .. ": " .. (detail.duration > 0 and string.format(Text.minute, detail.duration) or Text.minuteUnknown),
        Text.parent .. ": " .. (detail.parent > 0 and ("#" .. detail.parent) or Text.unknown),
        Text.children .. ": " .. (table.getn(children) > 0 and table.concat(children, ", ") or Text.unknown),
        Text.capabilities .. ": " .. (table.getn(capabilities) > 0 and table.concat(capabilities, ", ") or Text.readOnly),
    }
    if detail.reason ~= "" then
        table.insert(values, "")
        table.insert(values, detail.reason)
    end
    detailBody:SetText(table.concat(values, "\n"))
end

local function renderHeader(preference, busy, viewingHistory)
    local statusText = Text.connectionLabels[Addon.connection]
    if Addon.pending and Addon.pending.verb == "hello" then
        statusText = Text.connecting
    end
    connection:SetText(statusText)
    textColor(connection, Addon.connection == "ready" and colors.good or colors.gold)
    activeSummary:SetText(Addon.activeCount and not Addon.stale
        and string.format(Text.activeCount, Addon.activeCount) or Text.activeUnknown)
    status:SetText(Addon.status)
    textColor(status, Addon.statusFailed and colors.error or colors.neutral)
    setEnabled(catalogueTab, not busy and Addon.view ~= "catalogue")
    setEnabled(activeTab, not busy and Addon.view ~= "active")
    setEnabled(favoriteTab, not busy and Addon.view ~= "favorites")
    setEnabled(historyTab, not busy and Addon.view ~= "history")
    setEnabled(refresh, not busy)

    local controls = { search, searchButton, searchLabel, groupFilter, stateFilter, sort }
    for _, control in ipairs(controls) do
        if viewingHistory then
            control:Hide()
        else
            control:Show()
        end
    end
    groupFilter:SetText(preference.group and groupName(preference.group) or Text.allGroups)
    stateFilter:SetText(Text.filters[preference.filter])
    sort:SetText(Text.sorts[preference.sort])
    refreshSetting:SetText(preference.refresh == 0 and Text.disabledRefresh
        or preference.refresh and string.format(Text.customRefresh, preference.refresh) or Text.realmRefresh)
    minimapSetting:SetText(preference.minimap and Text.minimapShown or Text.minimapHidden)
end

local function renderRows(preference, busy, viewingHistory)
    local visible = Addon.history
    if viewingHistory then
        leftHeader:SetText(Text.nativeEvent)
        centerHeader:SetText(Text.action)
        rightHeader:SetText(Text.outcome)
    else
        visible = {}
        local query = string.lower(appliedSearch)
        for _, row in ipairs(Addon.rows) do
            if filtered(row, preference, query) then
                table.insert(visible, row)
            end
        end
        local sortBy = preference.sort
        table.sort(visible, function(a, b)
            local ka, kb = sortableValue(a, sortBy), sortableValue(b, sortBy)
            if ka == kb then
                return a.id < b.id
            end
            return ka < kb
        end)
        leftHeader:SetText(Text.nativeEvent)
        centerHeader:SetText(Text.state)
        rightHeader:SetText(Text.action)
    end

    local count = table.getn(visible)
    offset = math.min(offset, math.max(0, count - RowCount))
    for index = 1, RowCount do
        local frame = rows[index]
        local row = visible[offset + index]
        if not row then
            frame:Hide()
        elseif viewingHistory then
            local name = Addon.names[row.eventID]
            frame.eventID = nil
            frame.logID = row.id
            frame.title:SetText("#" .. row.eventID .. (name and ("  " .. name) or ""))
            frame.category:SetText(clockTime(row.time))
            frame.state:SetText(titleCase(row.action))
            textColor(frame.state, colors.neutral)
            frame.extra:SetText(titleCase(row.code))
            if row.id == selectedLogID then
                frame.selection:Show()
            else
                frame.selection:Hide()
            end
            frame:Show()
        else
            local state, color = stateText(row)
            frame.eventID = row.id
            frame.logID = nil
            frame.title:SetText(string.format("%s#%d  %s", preference.favorites[row.id] and "* " or "", row.id, eventName(row)))
            frame.category:SetText(groupName(row.group))
            frame.state:SetText(state)
            textColor(frame.state, color)
            frame.extra:SetText(availability(row))
            if row.id == Addon.selected then
                frame.selection:Show()
            else
                frame.selection:Hide()
            end
            frame:Show()
        end
    end
    if count == 0 and not busy then
        empty:SetText(viewingHistory and Text.noHistory or Text.noEvents)
        empty:Show()
    else
        empty:Hide()
    end
    position:SetText(count > 0 and string.format("%d-%d of %d", offset + 1, math.min(offset + RowCount, count), count) or "")
    updateScrollbar(count)
    setEnabled(up, offset > 0)
    setEnabled(down, offset + RowCount < count)
end

local function renderActions(preference, busy)
    local selected = Addon.SelectedRow()
    showEventDetails(selected)
    setEnabled(detailRefresh, selected and not busy and Addon.connection == "ready" and not showHelp)
    setEnabled(favorite, selected and not showHelp)
    favorite:SetText(selected and preference.favorites[selected.id] and Text.removeFavorite or Text.addFavorite)
    for verb, control in pairs(operationButtons) do
        setEnabled(control, not showHelp and Addon.CanOperate(verb))
    end
    local canTravel = not busy and not showHelp and Addon.connection == "ready" and not Addon.stale
    setEnabled(travelAlliance, canTravel and Addon.TravelDestination(selected, "Alliance"))
    setEnabled(travelHorde, canTravel and Addon.TravelDestination(selected, "Horde"))
end

function Addon.Render()
    local preference = Addon.settings
    if not preference then
        return
    end
    local busy = Addon.pending or Addon.job
    local viewingHistory = Addon.view == "history"
    renderHeader(preference, busy, viewingHistory)
    renderRows(preference, busy, viewingHistory)
    renderActions(preference, busy)
end

local function toggleWindow()
    if window:IsShown() then
        window:Hide()
    else
        window:Show()
    end
end

window:SetScript("OnShow", function()
    Addon.SetVisible(true)
    Addon.Render()
end)
window:SetScript("OnHide", function()
    this:StopMovingOrSizing()
    search:ClearFocus()
    settingsPanel:Hide()
    Addon.confirmation = nil
    StaticPopup_Hide(DialogKey)
    travelSelection = nil
    StaticPopup_Hide(TravelDialog)
    Addon.SetVisible(false)
end)

if Minimap then
    minimap = CreateFrame("Button", "AzerothEventsMinimapButton", Minimap)
    minimap:SetWidth(30)
    minimap:SetHeight(30)
    minimap:SetPoint("CENTER", Minimap, "CENTER", -59, 51)
    minimap:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local border = minimap:CreateTexture(nil, "OVERLAY")
    border:SetWidth(53)
    border:SetHeight(53)
    border:SetPoint("TOPLEFT", minimap, "TOPLEFT", -1, 1)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    local icon = minimap:CreateTexture(nil, "BACKGROUND")
    icon:SetWidth(20)
    icon:SetHeight(20)
    icon:SetPoint("CENTER", minimap, "CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\Spell_Arcane_PortalStormwind")
    minimap:SetScript("OnClick", toggleWindow)
    tooltip(minimap, Text.title, Text.subtitle)
end

SLASH_AZEROTHEVENTS1 = "/azerothevents"
SlashCmdList.AZEROTHEVENTS = toggleWindow
