-- The Skirmish Log window: one row per enemy player in the viewed zone.
local _, addon = ...

local ROW_HEIGHT = 18
local TITLE_HEIGHT = 20
local SUMMARY_HEIGHT = 16
local NEARBY_SECONDS = 60
local CONFIRM_SECONDS = 3
local WHITE = "Interface\\Buttons\\WHITE8X8"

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

local function SavePosition()
    local point, _, relativePoint, x, y = window:GetPoint(1)
    local saved = db.window
    saved.point, saved.relativePoint, saved.x, saved.y = point, relativePoint, x, y
    saved.width, saved.height = window:GetWidth(), window:GetHeight()
end

local function FlatButton(parent, label, width, tooltip, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 16)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("CENTER")
    button.text:SetText(label)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.15)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tooltip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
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
    local inGeneral, why = addon.PutInGeneralChat(addon.PinShareText(link, addon.PlayerFaction()))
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

local function CreateRow(index)
    local row = CreateFrame("Button", nil, window)
    row:SetHeight(ROW_HEIGHT - 1)
    row:SetPoint("TOPLEFT", window, "TOPLEFT", 2,
        -(TITLE_HEIGHT + SUMMARY_HEIGHT + 2 + (index - 1) * ROW_HEIGHT))
    row:SetPoint("RIGHT", window, "RIGHT", -2, 0)
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.background:SetAllPoints()
    row.background:SetColorTexture(1, 1, 1, 0.04)
    row.bar = row:CreateTexture(nil, "BORDER")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetTexture(WHITE)
    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.left:SetPoint("LEFT", 4, 0)
    row.left:SetJustifyH("LEFT")
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetJustifyH("RIGHT")
    row.left:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
    row.left:SetWordWrap(false)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.1)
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
    local height = window:GetHeight() - TITLE_HEIGHT - SUMMARY_HEIGHT - 6
    return math.max(1, math.floor(height / ROW_HEIGHT))
end

local function RowText(entry, now)
    local player = entry.player
    local text = addon.FormatLevel(player.level) .. "  " .. addon.DisplayName(player)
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
    if addon.RenderZoneMenu then addon.RenderZoneMenu() end
    window.totals:SetText(totals.players .. " players  |cff4dff4d" .. totals.wins .. "W|r |cffff4d4d"
        .. totals.losses .. "L|r  " .. addon.FormatRatio(totals.wins, totals.losses))
    window.empty:SetShown(#list == 0)

    local visible = VisibleRows()
    view.offset = math.max(0, math.min(view.offset, #list - visible))
    local most = 1
    for _, entry in ipairs(list) do
        local player = entry.player
        most = math.max(most, player.wins + player.losses + player.draws)
    end
    local width = window:GetWidth() - 4
    for index = 1, math.max(visible, #rows) do
        local row = rows[index] or (index <= visible and CreateRow(index))
        local entry = index <= visible and list[view.offset + index]
        if row then
            row.entry = entry or nil
            if entry then
                local player = entry.player
                local fights = player.wins + player.losses + player.draws
                row.bar:SetWidth(math.max(1, width * fights / most))
                local r, g, b = addon.ClassColor(player.classFile)
                row.bar:SetVertexColor(r, g, b, 0.45)
                row.left:SetText(RowText(entry, now))
                local cr, cg, cb = addon.RecordColor(player.wins, player.losses)
                row.right:SetText(addon.FormatRecord(player.wins, player.losses)
                    .. " (" .. addon.FormatRatio(player.wins, player.losses) .. ")  "
                    .. addon.FormatAgo(now - player.last))
                row.right:SetTextColor(cr, cg, cb)
                row:Show()
            else
                row:Hide()
            end
        end
    end
end

-- Zone menu: click the zone name to pick a zone with recorded fights.
local MENU_ROWS = 12
local MENU_ROW_HEIGHT = 16
local menu

local function SelectZone(zone)
    view.zone = zone ~= addon.currentZone and zone or nil
    view.offset = 0
    if menu then menu:Hide() end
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

local function MenuRow(index)
    local row = CreateFrame("Button", nil, menu)
    row:SetHeight(MENU_ROW_HEIGHT)
    row:SetPoint("TOPLEFT", menu, "TOPLEFT", 3, -(3 + (index - 1) * MENU_ROW_HEIGHT))
    row:SetPoint("RIGHT", menu, "RIGHT", -3, 0)
    row.selectedTexture = row:CreateTexture(nil, "BACKGROUND")
    row.selectedTexture:SetAllPoints()
    row.selectedTexture:SetColorTexture(1, 0.82, 0, 0.18)
    row.highlight = row:CreateTexture(nil, "HIGHLIGHT")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 1, 1, 0.12)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.left = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.left:SetPoint("LEFT", 4, 0)
    row.left:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.left:SetJustifyH("LEFT")
    row.left:SetWordWrap(false)
    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnClick", function(self)
        if self.entry and self.entry.zone then SelectZone(self.entry.zone) end
    end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta) menu:GetScript("OnMouseWheel")(menu, delta) end)
    menu.rows[index] = row
    return row
end

function addon.RenderZoneMenu()
    if not menu or not menu:IsShown() then return end
    local entries = addon.ZoneMenuEntries()
    local count = math.min(MENU_ROWS, #entries)
    menu.offset = math.max(0, math.min(menu.offset, #entries - count))
    menu:SetSize(math.max(220, window:GetWidth() - 8), count * MENU_ROW_HEIGHT + 6)
    for index = 1, math.max(count, #menu.rows) do
        local row = menu.rows[index] or (index <= count and MenuRow(index))
        local entry = index <= count and entries[menu.offset + index]
        if row then
            row.entry = entry or nil
            if entry then
                row.left:SetText(entry.text)
                row.right:SetText(entry.right or "")
                row.selectedTexture:SetShown(entry.selected == true)
                row.highlight:SetShown(entry.zone ~= nil)
                row:Show()
            else
                row:Hide()
            end
        end
    end
end

local function CreateZoneMenu(anchor)
    menu = CreateFrame("Frame", "SkirmishLogZoneMenu", window,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    addon.zoneMenu = menu
    menu.rows, menu.offset = {}, 0
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -2, -2)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    if menu.SetBackdrop then
        menu:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 1})
        menu:SetBackdropColor(0.06, 0.06, 0.08, 0.97)
        menu:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    end
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function(_, delta)
        menu.offset = math.max(0, menu.offset - delta)
        addon.RenderZoneMenu()
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "SkirmishLogZoneMenu") end
    menu:Hide()
end

local function ToggleZoneMenu()
    if menu:IsShown() then
        menu:Hide()
        return
    end
    menu.offset = 0
    menu:Show()
    addon.RenderZoneMenu()
end

-- Clear asks for a second click within a few seconds. Shift-click clears every zone.
local function ClearClicked(button)
    local all = IsShiftKeyDown and IsShiftKeyDown()
    local mode = all and "all" or "zone"
    local now = GetTime()
    if button.confirm == mode and now - button.confirmAt <= CONFIRM_SECONDS then
        button.confirm = nil
        button.text:SetText("Clear")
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
    button.text:SetText(all and "|cffff4d4dAll?|r" or "|cffff4d4dSure?|r")
end

local function ApplyLock()
    local locked = db.window.locked
    window.grip:SetShown(not locked)
end

function addon.CreateWindow(savedDB)
    db = savedDB
    local saved = db.window
    window = CreateFrame("Frame", "SkirmishLogFrame", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    addon.window = window
    window:SetSize(saved.width or 260, saved.height or 200)
    window:SetPoint(saved.point or "CENTER", UIParent, saved.relativePoint or saved.point or "CENTER",
        saved.x or 0, saved.y or 0)
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:SetResizable(true)
    window:EnableMouse(true)
    if window.SetResizeBounds then
        window:SetResizeBounds(180, 90, 700, 900)
    elseif window.SetMinResize then
        window:SetMinResize(180, 90)
    end
    if window.SetBackdrop then
        window:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 1})
        window:SetBackdropColor(0.04, 0.04, 0.06, 0.82)
        window:SetBackdropBorderColor(0, 0, 0, 1)
    end

    local title = CreateFrame("Frame", nil, window)
    title:SetPoint("TOPLEFT", 1, -1)
    title:SetPoint("TOPRIGHT", -1, -1)
    title:SetHeight(TITLE_HEIGHT)
    title:EnableMouse(true)
    title:RegisterForDrag("LeftButton")
    title:SetScript("OnDragStart", function()
        if not db.window.locked then window:StartMoving() end
    end)
    title:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
        SavePosition()
    end)
    local titleBackground = title:CreateTexture(nil, "BACKGROUND")
    titleBackground:SetAllPoints()
    titleBackground:SetColorTexture(0.35, 0.05, 0.05, 0.9)
    local label = title:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("LEFT", 6, 0)
    label:SetText("Skirmish Log")

    local close = FlatButton(title, "x", 16, "Hide the window (/skirmish to show)", function()
        addon.SetShown(false)
    end)
    close:SetPoint("RIGHT", -2, 0)
    local clear = FlatButton(title, "Clear", 38,
        "Clear this zone's records: click twice.\nShift-click twice to clear every zone.", ClearClicked)
    clear:SetPoint("RIGHT", close, "LEFT", -2, 0)
    window.clear = clear
    window.totals = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.totals:SetPoint("TOPRIGHT", -6, -(TITLE_HEIGHT + 3))
    window.totals:SetJustifyH("RIGHT")
    -- The zone name is a button that opens the zone menu.
    local zoneButton = CreateFrame("Button", nil, window)
    zoneButton:SetPoint("TOPLEFT", 4, -(TITLE_HEIGHT + 1))
    zoneButton:SetPoint("RIGHT", window.totals, "LEFT", -6, 0)
    zoneButton:SetHeight(SUMMARY_HEIGHT)
    local arrow = zoneButton:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(10, 10)
    arrow:SetPoint("LEFT", 2, 0)
    arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    local zoneHighlight = zoneButton:CreateTexture(nil, "HIGHLIGHT")
    zoneHighlight:SetAllPoints()
    zoneHighlight:SetColorTexture(1, 1, 1, 0.1)
    window.zone = zoneButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    window.zone:SetPoint("LEFT", arrow, "RIGHT", 3, 0)
    window.zone:SetPoint("RIGHT", 0, 0)
    window.zone:SetJustifyH("LEFT")
    window.zone:SetWordWrap(false)
    zoneButton:RegisterForClicks("LeftButtonUp")
    zoneButton:SetScript("OnClick", function() ToggleZoneMenu() end)
    zoneButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Click to see another zone's history", 1, 1, 1)
        GameTooltip:Show()
    end)
    zoneButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    window.zoneButton = zoneButton
    CreateZoneMenu(zoneButton)
    window.empty = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    window.empty:SetPoint("TOPLEFT", 8, -(TITLE_HEIGHT + SUMMARY_HEIGHT + 8))
    window.empty:SetPoint("RIGHT", -8, 0)
    window.empty:SetJustifyH("LEFT")
    window.empty:SetText("No enemy players recorded in this zone yet.")

    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() window:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        window:StopMovingOrSizing()
        SavePosition()
        addon.RefreshUI()
    end)
    window.grip = grip

    window:EnableMouseWheel(true)
    window:SetScript("OnMouseWheel", function(_, delta)
        view.offset = math.max(0, view.offset - delta)
        addon.RefreshUI()
    end)
    window:SetScript("OnSizeChanged", function() addon.RefreshUI() end)
    window:SetScript("OnShow", function() addon.RefreshUI() end)
    local sinceRefresh = 0
    window:SetScript("OnUpdate", function(_, elapsed)
        sinceRefresh = sinceRefresh + elapsed
        if sinceRefresh >= 5 then
            sinceRefresh = 0
            if clear.confirm and GetTime() - clear.confirmAt > CONFIRM_SECONDS then
                clear.confirm = nil
                clear.text:SetText("Clear")
            end
            addon.RefreshUI()
        end
    end)

    ApplyLock()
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
    window:SetSize(260, 200)
    SavePosition()
    addon.SetShown(true)
end

function addon.ResetView()
    view.zone, view.offset = nil, 0
    addon.RefreshUI()
end
