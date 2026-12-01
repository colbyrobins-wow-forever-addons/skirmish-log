-- The fight window, opened in the middle of the screen by clicking a player:
-- their recorded fights on the left, the chosen fight's attacks and damage on
-- the right. Drawn like the game's built-in damage meter (see Skin.lua).
local _, addon = ...

local Skin = addon.Skin
local STEP = Skin.ROW + Skin.GAP
local WIDTH, HEIGHT = 640, 400
local LIST_WIDTH = 200
local PANE_TOP = Skin.HEADER + 4
local PANE_HEIGHT = HEIGHT - PANE_TOP - 6
local ICON_SIZE = Skin.ROW
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local AUTO_ATTACK = 6603
-- Bars with no single spell behind them.
local GROUP_ICONS = {["Melee / other"] = AUTO_ATTACK, ["Auto attack / other"] = AUTO_ATTACK}
local COLORS = {header = {1, 0.82, 0}, text = {1, 1, 1}, dim = {0.6, 0.6, 0.6}, spacer = {1, 1, 1}}
local FONTS = {bar = Skin.BAR_FONT, header = "GameFontNormal"}

local window
local panes = {}
local state = {}
addon.detail, addon.detailPanes = state, panes

local function CurrentPlayer()
    local record = addon.db and addon.ZoneRecord(addon.db, state.zone)
    return record and record.players[state.key]
end

-- The fight is kept by reference, so a new fight shifting the list does not
-- change which one is open. Defaults to the newest fight.
local function CurrentEncounter(player)
    for _, encounter in ipairs(player.encounters) do
        if encounter == state.encounter then return encounter end
    end
    state.encounter = player.encounters[1]
    return state.encounter
end

local function Scroll(pane, delta)
    pane.offset = math.max(0, pane.offset - delta * 3)
    addon.RenderDetail()
end

local function LineClicked(line, button)
    local spec = line.spec
    if not spec or not spec.encounter then return end
    if button == "RightButton" then
        local player = CurrentPlayer()
        if player then addon.ShareFightLocation(player, spec.encounter) end
        return
    end
    state.encounter, panes.main.offset = spec.encounter, 0
    addon.RenderDetail()
end

local function LineEnter(line)
    local spec = line.spec
    if not (spec and spec.tooltip) then return end
    GameTooltip:SetOwner(line, "ANCHOR_RIGHT")
    GameTooltip:AddLine(spec.text, 1, 1, 1)
    for _, text in ipairs(spec.tooltip) do GameTooltip:AddLine(text, 0.85, 0.85, 0.85, true) end
    GameTooltip:Show()
end

-- A line is a meter bar (spell icon, bar, name and amount) or plain text.
-- Its texts sit on a layer above the bar, so they show either way.
local function CreateLine(pane, index)
    local line = CreateFrame("Button", nil, pane)
    line:SetHeight(Skin.ROW)
    line:SetPoint("TOPLEFT", pane, "TOPLEFT", 2, -(2 + (index - 1) * STEP))
    line:SetWidth(pane.width - 4)
    line.selectedTexture = line:CreateTexture(nil, "BACKGROUND")
    line.selectedTexture:SetAllPoints()
    line.selectedTexture:SetColorTexture(1, 0.82, 0, 0.18)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(ICON_SIZE, ICON_SIZE)
    line.icon:SetPoint("LEFT", 0, 0)
    line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    line.bar = Skin.Bar(line)
    line.bar:SetPoint("TOPLEFT", ICON_SIZE, 0)
    line.bar:SetPoint("BOTTOMRIGHT")
    line.bar:SetMinMaxValues(0, 1)
    local texts = CreateFrame("Frame", nil, line)
    texts:SetAllPoints()
    texts:SetFrameLevel(line.bar:GetFrameLevel() + 2)
    line.right = texts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.right:SetPoint("RIGHT", -5, 0)
    line.right:SetJustifyH("RIGHT")
    line.left = texts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.left:SetJustifyH("LEFT")
    line.left:SetWordWrap(false)
    line.highlight = line:CreateTexture(nil, "HIGHLIGHT")
    line.highlight:SetAllPoints()
    line.highlight:SetColorTexture(1, 1, 1, 0.12)
    line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    line:SetScript("OnClick", LineClicked)
    line:SetScript("OnEnter", LineEnter)
    line:SetScript("OnLeave", function() GameTooltip:Hide() end)
    line:EnableMouseWheel(true)
    line:SetScript("OnMouseWheel", function(_, delta) Scroll(pane, delta) end)
    pane.lines[index] = line
    return line
end

-- The bar's spell icon: saved with meter data, else looked up by name.
local function BarIcon(spec)
    return spec.icon or addon.SpellIcon(GROUP_ICONS[spec.text]) or addon.SpellIcon(spec.text) or UNKNOWN_ICON
end

local function RenderPane(pane, specs, barColors)
    local visible = math.max(1, math.floor((PANE_HEIGHT - 4 + Skin.GAP) / STEP))
    pane.offset = math.max(0, math.min(pane.offset, #specs - visible))
    for index = 1, math.max(visible, #pane.lines) do
        local line = pane.lines[index] or (index <= visible and CreateLine(pane, index))
        local spec = index <= visible and specs[pane.offset + index]
        if line then
            line.spec = spec or nil
            if spec then
                local isBar = spec.kind == "bar"
                local color = COLORS[spec.kind] or COLORS.text
                local font = FONTS[spec.kind] or "GameFontHighlightSmall"
                line.left:SetFontObject(font)
                line.right:SetFontObject(font)
                line.left:SetText(spec.text)
                line.left:SetTextColor(color[1], color[2], color[3])
                line.right:SetText(spec.right or "")
                line.right:SetTextColor(color[1], color[2], color[3])
                line.highlight:SetShown(spec.encounter ~= nil or spec.tooltip ~= nil)
                line.selectedTexture:SetShown(spec.selected == true)
                line.left:ClearAllPoints()
                line.left:SetPoint("LEFT", isBar and ICON_SIZE + 3 or 3, 0)
                line.left:SetPoint("RIGHT", line.right, "LEFT", -6, 0)
                line.icon:SetShown(isBar)
                line.bar:SetShown(isBar)
                if isBar then
                    line.icon:SetTexture(BarIcon(spec))
                    line.bar:SetValue(spec.fraction)
                    line.bar:SetStatusBarColor(unpack(barColors[spec.owner] or barColors.theirs))
                end
                line:Show()
            else
                line:Hide()
            end
        end
    end
end

function addon.RenderDetail()
    if not window or not window:IsShown() then return end
    local player = CurrentPlayer()
    if not player then
        window:Hide()
        return
    end
    local encounter = CurrentEncounter(player)
    local r, g, b = addon.ClassColor(player.classFile)
    window.title:SetText(addon.PlayerTitle(player))
    window.title:SetTextColor(r, g, b)
    window.record:SetText(addon.RecordText(player) .. "   |cffaaaaaa" .. state.zone .. "|r")

    local main
    if not encounter then
        main = {{text = "No fights saved with this player.", kind = "dim"}}
    else
        main = addon.EncounterParseLines(encounter)
    end
    local _, myClass = addon.Call(UnitClass, "player")
    local barColors = {mine = {addon.ClassColor(myClass)}, theirs = {r, g, b}}
    RenderPane(panes.list, addon.FightLines(player, encounter), barColors)
    RenderPane(panes.main, main, barColors)
end

local function NewPane(name, left, width)
    local pane = CreateFrame("Frame", nil, window)
    pane:SetPoint("TOPLEFT", window, "TOPLEFT", left, -PANE_TOP)
    pane:SetSize(width, PANE_HEIGHT)
    pane.width, pane.offset, pane.lines = width, 0, {}
    pane:EnableMouseWheel(true)
    pane:SetScript("OnMouseWheel", function(_, delta) Scroll(pane, delta) end)
    panes[name] = pane
    return pane
end

local function CreateWindow()
    window = CreateFrame("Frame", "SkirmishLogDetail", UIParent)
    addon.detailWindow = window
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window.background = Skin.Background(window)
    -- Escape closes it, like other popup windows.
    table.insert(UISpecialFrames, "SkirmishLogDetail")

    local header = Skin.Header(window, function() window:StartMoving() end,
        function() window:StopMovingOrSizing() end)
    window.header = header
    window.close = Skin.RedButton(header, "Close (Esc)", function() addon.HideDetail() end)
    window.title = header:CreateFontString(nil, "OVERLAY", Skin.TITLE_FONT)
    window.title:SetPoint("LEFT", 8, 1)
    window.record = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.record:SetPoint("LEFT", window.title, "RIGHT", 12, 0)
    window.record:SetPoint("RIGHT", window.close, "LEFT", -8, 0)
    window.record:SetJustifyH("LEFT")
    window.record:SetWordWrap(false)

    NewPane("list", 5, LIST_WIDTH)
    NewPane("main", LIST_WIDTH + 12, WIDTH - LIST_WIDTH - 17)
    local divider = window:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", window, "TOPLEFT", LIST_WIDTH + 8, -PANE_TOP)
    divider:SetSize(1, PANE_HEIGHT)
    divider:SetColorTexture(1, 0.82, 0, 0.25)
    window:Hide()
end

-- Opens the fight window for a player, on their newest fight.
function addon.ShowPlayerDetail(zone, key)
    if not window then CreateWindow() end
    if state.zone ~= zone or state.key ~= key then
        state.zone, state.key, state.encounter = zone, key, nil
        panes.list.offset, panes.main.offset = 0, 0
    end
    window:Show()
    addon.RenderDetail()
end

function addon.HideDetail()
    if window then window:Hide() end
end
