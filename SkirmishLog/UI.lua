-- The Skirmish Log window: one row per enemy player in the viewed zone, drawn
-- like the game's built-in damage meter (see Skin.lua).
local _, addon = ...

local Skin = addon.Skin
local NEARBY_SECONDS = 60
local CONFIRM_SECONDS = 3
local ROW_STEP = Skin.ROW + Skin.GAP
local ROWS_TOP = Skin.HEADER + 2
local ROWS_LEFT, ROWS_RIGHT, ROWS_BOTTOM = 5, -11, 6
local DEFAULT_WIDTH, DEFAULT_HEIGHT = 324, 200
local MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT = 200, 90, 700, 900

local window, db
local rows = {}
local view = {offset = 0}
addon.view, addon.rows = view, rows

function addon.ViewedZone()
    return view.zone or addon.currentZone or addon.UNKNOWN_ZONE
end

local function Now()
    return time()
end

-- Saves where the window is. A collapsed window keeps its open height.
local function SavePosition()
    local point, _, relativePoint, x, y = window:GetPoint(1)
    local saved = db.window
    saved.point, saved.relativePoint, saved.x, saved.y = point, relativePoint, x, y
    saved.width = window:GetWidth()
    if not saved.collapsed then saved.height = window:GetHeight() end
end

-- Fight details for one player, shown on hover.
local function ShowPlayerTooltip(row)
    local entry = row.entry
    if not entry then return end
    local player = entry.player
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local r, g, b = addon.ClassColor(player.classFile)
    GameTooltip:AddLine(addon.PlayerKey(addon.DisplayName(player), player.realm), r, g, b)
    local identity = {"Level " .. addon.FormatLevel(player.level)}
    if player.race then identity[#identity + 1] = player.race end
    if player.class then identity[#identity + 1] = player.class end
    GameTooltip:AddLine(table.concat(identity, " "), 1, 1, 1)
    local record = "Record " .. addon.FormatRecord(player.wins, player.losses)
    if player.draws > 0 then record = record .. " (" .. player.draws .. " draws)" end
    GameTooltip:AddDoubleLine(record, "W/L ratio " .. addon.FormatRatio(player.wins, player.losses),
        1, 0.82, 0, addon.RecordColor(player.wins, player.losses))
    if player.last > 0 then
        GameTooltip:AddLine("Last fight " .. date("%m/%d %H:%M", player.last) .. " ("
            .. addon.FormatAgo(Now() - player.last) .. " ago)", 0.8, 0.8, 0.8)
    end
    local encounters = player.encounters
    if #encounters > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Recent fights", 1, 0.82, 0)
        for index = 1, math.min(5, #encounters) do
            local encounter = encounters[index]
            GameTooltip:AddDoubleLine(date("%m/%d %H:%M", encounter.ended or 0),
                addon.EncounterSummary(encounter), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        local theirs = addon.TopSpells(encounters, "spells", 6)
        if #theirs > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Their spells: " .. addon.FormatSpells(theirs), 1, 0.5, 0.5, true)
        end
        local mine = addon.TopSpells(encounters, "mySpells", 6)
        if #mine > 0 then
            GameTooltip:AddLine("Your spells: " .. addon.FormatSpells(mine), 0.5, 0.8, 1, true)
        end
        if not addon.combatLog then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Damage counts every source during the fight; this client has no combat log.",
                0.6, 0.6, 0.6, true)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click to open every fight and its damage breakdown.", 0.4, 0.8, 1)
    if addon.LatestLocated(player) then
        GameTooltip:AddLine("Right-click to share a map pin of where you last fought.", 0.4, 0.8, 1)
    end
    GameTooltip:Show()
end

-- Sets a map pin where a fight ended and puts its link in the chat box to share.
function addon.ShareFightLocation(player, encounter)
    if not (encounter and addon.ValidLocation(encounter.where)) then
        addon.Message("No location was saved for that fight (fights saved before this version, "
            .. "or where the client hides your position, have none).")
        return false
    end
    local where = encounter.where
    local link, pinned = addon.SetMapPin(where)
    local inGeneral, why = addon.PutInGeneralChat(addon.PinShareText(link, player, addon.PlayerFaction()))
    local hint = "  Press Enter to post it in General chat."
    if not inGeneral then
        hint = why == "not-joined" and "  You are not in General chat, so the chat box uses your last channel."
            or "  Could not switch the chat box to General; it uses your last channel."
    end
    addon.Message((pinned and "Map pin set" or "Map pin") .. " at " .. addon.FormatCoords(where.x, where.y)
        .. " where you fought " .. addon.DisplayName(player) .. ": " .. link .. hint)
    return true
end

-- Right-click a player: pin where you last fought them (win, loss, or draw).
local function ShareLastFight(entry)
    local player = entry.player
    local located, newest = addon.LatestLocated(player)
    addon.ShareFightLocation(player, located or newest)
end

-- A row: class icon, then a meter bar with the player on the left and the
-- record on the right (row.left and row.right are the bar's texts).
local function CreateRow(index)
    local row = CreateFrame("Button", nil, window.body)
    row:SetHeight(Skin.ROW)
    row:SetPoint("TOPLEFT", window, "TOPLEFT", ROWS_LEFT, -(ROWS_TOP + (index - 1) * ROW_STEP))
    row:SetPoint("RIGHT", window, "RIGHT", ROWS_RIGHT, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT")
    row.icon:SetPoint("BOTTOMLEFT")
    row.icon:SetWidth(Skin.ICON_WIDTH)
    row.bar = Skin.Bar(row)
    row.bar:SetPoint("TOPLEFT", row.icon, "TOPRIGHT")
    row.bar:SetPoint("BOTTOMRIGHT")
    row.left, row.right = row.bar.name, row.bar.value
    row:SetScript("OnEnter", ShowPlayerTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if self.entry and button == "RightButton" then
            ShareLastFight(self.entry)
        elseif self.entry and addon.ShowPlayerDetail then
            addon.ShowPlayerDetail(addon.ViewedZone(), self.entry.key)
        end
    end)
    rows[index] = row
    return row
end

local function VisibleRows()
    local height = window:GetHeight() - ROWS_TOP - ROWS_BOTTOM
    return math.max(1, math.floor((height + Skin.GAP) / ROW_STEP))
end

local function RowText(entry, now, rank)
    local player = entry.player
    local text = rank .. ". " .. addon.FormatLevel(player.level) .. "  " .. addon.DisplayName(player)
    if addon.tracker and addon.tracker:Get(entry.key) then
        text = "|cffffd100>|r " .. text
    end
    local seen = addon.seen and addon.seen[entry.key]
    if seen and now - seen <= NEARBY_SECONDS then
        text = text .. (player.losses > 0 and "  |cffff4d4dNEARBY|r" or "  |cffaaaaaanearby|r")
    end
    return text
end

function addon.RefreshUI()
    if addon.RenderDetail then addon.RenderDetail() end
    if not window or not window:IsShown() then return end
    local now = Now()
    local zone = addon.ViewedZone()
    local list = addon.SortedPlayers(db, zone)
    local totals = addon.ZoneTotals(db, zone)
    local current = zone == addon.currentZone
    window.zone:SetText((current and "" or "|cffaaaaaa(viewing)|r ") .. zone)
    window.totalsText = totals.players .. " players  |cff4dff4d" .. totals.wins .. "W|r |cffff4d4d"
        .. totals.losses .. "L|r  " .. addon.FormatRatio(totals.wins, totals.losses)
    window.empty:SetShown(#list == 0)

    local visible = VisibleRows()
    view.offset = math.max(0, math.min(view.offset, #list - visible))
    local most = 1
    for _, entry in ipairs(list) do
        local player = entry.player
        most = math.max(most, player.wins + player.losses + player.draws)
    end
    for index = 1, math.max(visible, #rows) do
        local row = rows[index] or (index <= visible and CreateRow(index))
        local entry = index <= visible and list[view.offset + index]
        if row then
            row.entry = entry or nil
            if entry then
                local player = entry.player
                row.bar:SetMinMaxValues(0, most)
                row.bar:SetValue(player.wins + player.losses + player.draws)
                row.bar:SetStatusBarColor(addon.ClassColor(player.classFile))
                Skin.SetClassIcon(row.icon, player.classFile)
                row.left:SetText(RowText(entry, now, view.offset + index))
                row.right:SetText(addon.FormatRecord(player.wins, player.losses)
                    .. " (" .. addon.FormatRatio(player.wins, player.losses) .. ")  "
                    .. addon.FormatAgo(now - player.last))
                row:Show()
            else
                row:Hide()
            end
        end
    end
end

-- Zone menu (the game's dropdown menu): click the zone name to pick a zone
-- with recorded fights.
local MENU_HEIGHT = 240

local function SelectZone(zone)
    view.zone = zone ~= addon.currentZone and zone or nil
    view.offset = 0
    addon.RefreshUI()
end

-- Menu entries: a way back to the current zone while viewing another, then
-- every zone with recorded fights, most recent first.
function addon.ZoneMenuEntries()
    local entries = {}
    local viewed = addon.ViewedZone()
    if view.zone and addon.currentZone then
        entries[#entries + 1] = {zone = addon.currentZone,
            text = "|cff66ccff< Back to " .. addon.currentZone .. "|r"}
    end
    for _, entry in ipairs(addon.RecordedZones(db)) do
        local here = entry.zone == addon.currentZone and "  |cffaaaaaa(here)|r" or ""
        entries[#entries + 1] = {
            zone = entry.zone, selected = entry.zone == viewed,
            text = entry.zone .. here,
            right = entry.players .. (entry.players == 1 and " player  " or " players  ")
                .. addon.FormatRecord(entry.wins, entry.losses),
        }
    end
    if #entries == 0 then entries[1] = {text = "|cff999999No recorded fights yet.|r"} end
    return entries
end

local function BuildZoneMenu(_, root)
    root:SetScrollMode(MENU_HEIGHT)
    for _, entry in ipairs(addon.ZoneMenuEntries()) do
        local text = entry.right and (entry.text .. "   |cffaaaaaa" .. entry.right .. "|r") or entry.text
        local function Select() SelectZone(entry.zone) end
        if not entry.zone then
            root:CreateTitle(text)
        elseif entry.selected ~= nil then
            root:CreateRadio(text, function() return entry.selected end, Select)
        else
            root:CreateButton(text, Select)
        end
    end
end

-- Clear ("C") asks for a second click within a few seconds. Shift-click clears every zone.
local CLEAR_LABELS = {idle = "C", zone = "|cffff4d4d?|r", all = "|cffff4d4d!|r"}

local function ClearClicked(button)
    local all = IsShiftKeyDown and IsShiftKeyDown()
    local mode = all and "all" or "zone"
    local now = GetTime()
    if button.confirm == mode and now - button.confirmAt <= CONFIRM_SECONDS then
        button.confirm = nil
        button.text:SetText(CLEAR_LABELS.idle)
        if all then
            addon.ClearAll(db)
            addon.Message("Cleared records for every zone.")
        else
            local zone = addon.ViewedZone()
            addon.ClearZone(db, zone)
            addon.Message("Cleared records for " .. zone .. ".")
        end
        view.zone, view.offset = nil, 0
        addon.RefreshUI()
        return
    end
    button.confirm, button.confirmAt = mode, now
    button.text:SetText(all and CLEAR_LABELS.all or CLEAR_LABELS.zone)
end

local function ApplyLock()
    window.grip:SetShown(not db.window.locked)
end

-- Collapsed, the window is only its header, like the client's minimized meter.
local function ApplyCollapse()
    local collapsed = db.window.collapsed == true
    window.body:SetShown(not collapsed)
    if collapsed then
        window:SetResizeBounds(MIN_WIDTH, Skin.HEADER, MAX_WIDTH, Skin.HEADER)
        window:SetHeight(Skin.HEADER)
    else
        window:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
        window:SetHeight(db.window.height or DEFAULT_HEIGHT)
    end
    window.collapse.art:SetAtlas(collapsed and "UI-QuestTrackerButton-Expand-All"
        or "UI-QuestTrackerButton-Collapse-All")
end

-- Anchors the window by its top-left corner, so collapsing keeps the header in place.
local function PinTop()
    local left, top = window:GetLeft(), window:GetTop()
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

function addon.SetCollapsed(collapsed)
    PinTop()
    SavePosition() -- before collapsing, so the open height is kept
    db.window.collapsed = collapsed
    ApplyCollapse()
end

-- Settings menu behind the gear (and the minimap button's right-click).
local function BuildSettings(_, root)
    root:CreateTitle("Settings")
    root:CreateCheckbox("Lock window", function() return db.window.locked == true end,
        function() addon.SetLocked(not db.window.locked) end)
    root:CreateCheckbox("Rival alerts", function() return db.alerts == true end,
        function() db.alerts = not db.alerts end)
    root:CreateCheckbox("Alert sound", function() return db.alertSound == true end,
        function() db.alertSound = not db.alertSound end)
    root:CreateCheckbox("Minimap button", function() return not db.minimap.hide end,
        function() addon.SetMinimapButtonShown(db.minimap.hide == true) end)
    root:CreateDivider()
    root:CreateButton("Close Skirmish Log", function() addon.SetShown(false) end)
end

function addon.OpenSettings(owner)
    MenuUtil.CreateContextMenu(owner, BuildSettings)
end


function addon.CreateWindow(savedDB)
    db = savedDB
    local saved = db.window
    window = CreateFrame("Frame", "SkirmishLogFrame", UIParent)
    addon.window = window
    window:SetSize(saved.width or DEFAULT_WIDTH, saved.height or DEFAULT_HEIGHT)
    window:SetPoint(saved.point or "CENTER", UIParent, saved.relativePoint or saved.point or "CENTER",
        saved.x or 0, saved.y or 0)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:SetResizable(true)
    window:EnableMouse(true)
    -- Everything below the header; collapsing hides it.
    window.body = CreateFrame("Frame", nil, window)
    window.body:SetAllPoints()
    window.background = Skin.Background(window.body)

    local header = Skin.Header(window, function()
        if not db.window.locked then window:StartMoving() end
    end, function()
        window:StopMovingOrSizing()
        SavePosition()
    end)
    window.header = header
    local collapse = Skin.RedButton(header, function()
        return db.window.collapsed and "Show the player list" or "Collapse to the header"
    end, function()
        addon.SetCollapsed(not db.window.collapsed)
    end)
    window.collapse = collapse
    local settings = Skin.GearButton(header, "Settings", function(self) addon.OpenSettings(self) end)
    settings:SetPoint("RIGHT", collapse, "LEFT", -2, -2)
    window.settings = settings
    local clear = Skin.LetterButton(header, CLEAR_LABELS.idle,
        "Clear this zone's records: click twice.\nShift-click twice to clear every zone.", ClearClicked)
    clear:SetPoint("RIGHT", settings, "LEFT", -2, 3)
    window.clear = clear
    -- The title is the zone: a dropdown of zones with recorded fights.
    local zoneButton = Skin.Dropdown(header, function()
        return window.totalsText .. "\nClick to see another zone's history"
    end, function(self)
        MenuUtil.CreateContextMenu(self, BuildZoneMenu)
    end)
    zoneButton:SetPoint("RIGHT", clear, "LEFT", -5, 0)
    window.zoneButton, window.zone = zoneButton, zoneButton.text

    window.empty = window.body:CreateFontString(nil, "OVERLAY", Skin.TITLE_FONT)
    window.empty:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 20, 0)
    window.empty:SetPoint("BOTTOMRIGHT", -20, 0)
    window.empty:SetJustifyH("CENTER")
    window.empty:SetText("No enemy players recorded in this zone yet.")

    window.grip = Skin.ResizeHandle(window.body, window, function()
        SavePosition()
        addon.RefreshUI()
    end)

    window:EnableMouseWheel(true)
    window:SetScript("OnMouseWheel", function(_, delta)
        view.offset = math.max(0, view.offset - delta)
        addon.RefreshUI()
    end)
    window:SetScript("OnSizeChanged", function() addon.RefreshUI() end)
    window:SetScript("OnShow", function() addon.RefreshUI() end)
    local sinceRefresh = 0
    window:SetScript("OnUpdate", function(_, elapsed)
        window.grip:SetAlpha(window:IsMouseOver() and 1 or 0)
        sinceRefresh = sinceRefresh + elapsed
        if sinceRefresh >= 5 then
            sinceRefresh = 0
            if clear.confirm and GetTime() - clear.confirmAt > CONFIRM_SECONDS then
                clear.confirm = nil
                clear.text:SetText(CLEAR_LABELS.idle)
            end
            addon.RefreshUI()
        end
    end)

    ApplyLock()
    ApplyCollapse()
    window:SetShown(not saved.hidden)
    addon.RefreshUI()
    return window
end

function addon.SetShown(shown)
    db.window.hidden = not shown
    window:SetShown(shown)
end

function addon.SetLocked(locked)
    db.window.locked = locked
    ApplyLock()
end

function addon.ResetWindow()
    db.window = {locked = db.window.locked}
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    window:SetSize(DEFAULT_WIDTH, DEFAULT_HEIGHT)
    ApplyCollapse()
    SavePosition()
    addon.SetShown(true)
end

function addon.ResetView()
    view.zone, view.offset = nil, 0
    addon.RefreshUI()
end
