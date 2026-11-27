-- The fight window, opened in the middle of the screen by clicking a player:
-- their recorded fights on the left, the chosen fight's attacks and damage on the right.
local _, addon = ...

local LINE_HEIGHT = 15
local TITLE_HEIGHT = 22
local WIDTH, HEIGHT = 640, 400
local LIST_WIDTH = 200
local PANE_HEIGHT = HEIGHT - TITLE_HEIGHT - 10
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ICON_SIZE = LINE_HEIGHT - 1
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local AUTO_ATTACK = 6603
-- Bars with no single spell behind them.
local GROUP_ICONS = {["Melee / other"] = AUTO_ATTACK, ["Auto attack / other"] = AUTO_ATTACK}
local COLORS = {header = {1, 0.82, 0}, text = {1, 1, 1}, dim = {0.6, 0.6, 0.6}, spacer = {1, 1, 1}}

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

local function CreateLine(pane, index)
    local line = CreateFrame("Button", nil, pane)
    line:SetHeight(LINE_HEIGHT)
    line:SetPoint("TOPLEFT", pane, "TOPLEFT", 2, -(2 + (index - 1) * LINE_HEIGHT))
    line:SetWidth(pane.width - 4)
    line.selectedTexture = line:CreateTexture(nil, "BACKGROUND")
    line.selectedTexture:SetAllPoints()
    line.selectedTexture:SetColorTexture(1, 0.82, 0, 0.18)
    line.bar = line:CreateTexture(nil, "BORDER")
    line.bar:SetPoint("TOPLEFT")
    line.bar:SetPoint("BOTTOMLEFT", 0, 1)
    line.bar:SetTexture(WHITE)
    line.right = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.right:SetPoint("RIGHT", -3, 0)
    line.right:SetJustifyH("RIGHT")
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(ICON_SIZE, ICON_SIZE)
    line.icon:SetPoint("LEFT", 0, 0)
    line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    line.left = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.left:SetPoint("LEFT", 3, 0)
    line.left:SetPoint("RIGHT", line.right, "LEFT", -6, 0)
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
    local visible = math.max(1, math.floor((PANE_HEIGHT - 4) / LINE_HEIGHT))
    pane.offset = math.max(0, math.min(pane.offset, #specs - visible))
    for index = 1, math.max(visible, #pane.lines) do
        local line = pane.lines[index] or (index <= visible and CreateLine(pane, index))
        local spec = index <= visible and specs[pane.offset + index]
        if line then
            line.spec = spec or nil
            if spec then
                local color = COLORS[spec.kind] or COLORS.text
                line.left:SetText(spec.text)
                line.left:SetTextColor(color[1], color[2], color[3])
                line.right:SetText(spec.right or "")
                line.right:SetTextColor(color[1], color[2], color[3])
                line.highlight:SetShown(spec.encounter ~= nil or spec.tooltip ~= nil)
                line.selectedTexture:SetShown(spec.selected == true)
                line.left:ClearAllPoints()
                line.left:SetPoint("LEFT", spec.kind == "bar" and ICON_SIZE + 4 or 3, 0)
                line.left:SetPoint("RIGHT", line.right, "LEFT", -6, 0)
                if spec.kind == "bar" then
                    line.icon:SetTexture(BarIcon(spec))
                    line.icon:Show()
                    local bar = barColors[spec.owner] or barColors.theirs
                    line.bar:SetWidth(math.max(1, (pane.width - 4) * spec.fraction))
                    line.bar:SetVertexColor(bar[1], bar[2], bar[3], 0.55)
                    line.bar:Show()
                else
                    line.icon:Hide()
                    line.bar:Hide()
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
    pane:SetPoint("TOPLEFT", window, "TOPLEFT", left, -(TITLE_HEIGHT + 5))
    pane:SetSize(width, PANE_HEIGHT)
    pane.width, pane.offset, pane.lines = width, 0, {}
    pane:EnableMouseWheel(true)
    pane:SetScript("OnMouseWheel", function(_, delta) Scroll(pane, delta) end)
    local background = pane:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(1, 1, 1, 0.03)
    panes[name] = pane
    return pane
end

local function CreateWindow()
    window = CreateFrame("Frame", "ForeverHitListDetail", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    addon.detailWindow = window
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    if window.SetBackdrop then
        window:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 1})
        window:SetBackdropColor(0.04, 0.04, 0.06, 0.94)
        window:SetBackdropBorderColor(0, 0, 0, 1)
    end
    -- Escape closes it, like other popup windows.
    if UISpecialFrames then table.insert(UISpecialFrames, "ForeverHitListDetail") end

    local title = CreateFrame("Frame", nil, window)
    title:SetPoint("TOPLEFT", 1, -1)
    title:SetPoint("TOPRIGHT", -1, -1)
    title:SetHeight(TITLE_HEIGHT)
    title:EnableMouse(true)
    title:RegisterForDrag("LeftButton")
    title:SetScript("OnDragStart", function() window:StartMoving() end)
    title:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
    local titleBackground = title:CreateTexture(nil, "BACKGROUND")
    titleBackground:SetAllPoints()
    titleBackground:SetColorTexture(0.35, 0.05, 0.05, 0.9)
    window.title = title:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    window.title:SetPoint("LEFT", 8, 0)
    window.record = title:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    window.record:SetPoint("LEFT", window.title, "RIGHT", 12, 0)

    local close = CreateFrame("Button", nil, title)
    close:SetSize(20, 18)
    close:SetPoint("RIGHT", -2, 0)
    close.text = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    close.text:SetPoint("CENTER")
    close.text:SetText("x")
    local closeHighlight = close:CreateTexture(nil, "HIGHLIGHT")
    closeHighlight:SetAllPoints()
    closeHighlight:SetColorTexture(1, 1, 1, 0.15)
    close:SetScript("OnClick", function() addon.HideDetail() end)
    window.close = close

    NewPane("list", 5, LIST_WIDTH)
    NewPane("main", LIST_WIDTH + 12, WIDTH - LIST_WIDTH - 17)
    local divider = window:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", window, "TOPLEFT", LIST_WIDTH + 8, -(TITLE_HEIGHT + 5))
    divider:SetSize(1, PANE_HEIGHT)
    divider:SetColorTexture(1, 1, 1, 0.12)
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
