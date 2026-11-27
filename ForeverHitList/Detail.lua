-- The details panel beside the Hit List: a player's fights, then one fight.
local _, addon = ...

local LINE_HEIGHT = 15
local TITLE_HEIGHT = 20
local WIDTH, HEIGHT = 340, 300
local WHITE = "Interface\\Buttons\\WHITE8X8"

local panel
local lines = {}
local state = {offset = 0}
addon.detail, addon.detailLines = state, lines

local function CurrentPlayer()
    local record = addon.db and addon.ZoneRecord(addon.db, state.zone)
    return record and record.players[state.key]
end

-- The fight is kept by reference, so new fights shifting the list do not
-- change which one is open.
local function CurrentEncounter(player)
    if not state.encounter then return nil end
    for _, encounter in ipairs(player.encounters) do
        if encounter == state.encounter then return encounter end
    end
    state.encounter = nil
end

local function Scroll(_, delta)
    state.offset = math.max(0, state.offset - delta * 3)
    addon.RenderDetail()
end

local function LineClicked(line)
    if line.spec and line.spec.encounter then
        state.encounter, state.offset = line.spec.encounter, 0
        addon.RenderDetail()
    end
end

local function CreateLine(index)
    local line = CreateFrame("Button", nil, panel)
    line:SetHeight(LINE_HEIGHT)
    line:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -(TITLE_HEIGHT + 4 + (index - 1) * LINE_HEIGHT))
    line:SetPoint("RIGHT", panel, "RIGHT", -4, 0)
    line.right = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.right:SetPoint("RIGHT", -2, 0)
    line.right:SetJustifyH("RIGHT")
    line.left = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.left:SetPoint("LEFT", 2, 0)
    line.left:SetPoint("RIGHT", line.right, "LEFT", -6, 0)
    line.left:SetJustifyH("LEFT")
    line.left:SetWordWrap(false)
    line.highlight = line:CreateTexture(nil, "HIGHLIGHT")
    line.highlight:SetAllPoints()
    line.highlight:SetColorTexture(1, 1, 1, 0.12)
    line:RegisterForClicks("LeftButtonUp")
    line:SetScript("OnClick", LineClicked)
    line:EnableMouseWheel(true)
    line:SetScript("OnMouseWheel", Scroll)
    lines[index] = line
    return line
end

local COLORS = {header = {1, 0.82, 0}, text = {1, 1, 1}, dim = {0.6, 0.6, 0.6}, spacer = {1, 1, 1}}

local function TitleButton(label, tooltip, onClick)
    local button = CreateFrame("Button", nil, panel)
    button:SetSize(18, 16)
    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.text:SetPoint("CENTER")
    button.text:SetText(label)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.15)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tooltip, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

local function CreatePanel()
    panel = CreateFrame("Frame", "ForeverHitListDetail", addon.window,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    addon.detailPanel = panel
    panel:SetSize(WIDTH, HEIGHT)
    panel:SetPoint("TOPLEFT", addon.window, "TOPRIGHT", 2, 0)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel", Scroll)
    if panel.SetBackdrop then
        panel:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 1})
        panel:SetBackdropColor(0.04, 0.04, 0.06, 0.9)
        panel:SetBackdropBorderColor(0, 0, 0, 1)
    end
    local title = panel:CreateTexture(nil, "BACKGROUND")
    title:SetPoint("TOPLEFT", 1, -1)
    title:SetPoint("TOPRIGHT", -1, -1)
    title:SetHeight(TITLE_HEIGHT)
    title:SetColorTexture(0.35, 0.05, 0.05, 0.9)
    panel.back = TitleButton("<", "Back to the list of fights", function()
        state.encounter, state.offset = nil, 0
        addon.RenderDetail()
    end)
    panel.back:SetPoint("TOPLEFT", 3, -3)
    panel.close = TitleButton("x", "Close", function() addon.HideDetail() end)
    panel.close:SetPoint("TOPRIGHT", -3, -3)
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.title:SetPoint("TOPLEFT", 24, -(TITLE_HEIGHT - 12) / 2 - 1)
    panel.title:SetPoint("RIGHT", panel.close, "LEFT", -4, 0)
    panel.title:SetJustifyH("LEFT")
    panel.title:SetWordWrap(false)
    panel:Hide()
end

function addon.RenderDetail()
    if not panel or not panel:IsShown() then return end
    local player = CurrentPlayer()
    if not player then
        panel:Hide()
        return
    end
    local encounter = CurrentEncounter(player)
    local specs = encounter and addon.EncounterDetailLines(player, encounter, addon.combatLog)
        or addon.EncounterListLines(player)
    local r, g, b = addon.ClassColor(player.classFile)
    panel.title:SetText(addon.PlayerTitle(player))
    panel.title:SetTextColor(r, g, b)
    panel.back:SetShown(encounter ~= nil)

    local visible = math.max(1, math.floor((panel:GetHeight() - TITLE_HEIGHT - 8) / LINE_HEIGHT))
    state.offset = math.max(0, math.min(state.offset, #specs - visible))
    for index = 1, math.max(visible, #lines) do
        local line = lines[index] or (index <= visible and CreateLine(index))
        local spec = index <= visible and specs[state.offset + index]
        if line then
            line.spec = spec or nil
            if spec then
                local color = COLORS[spec.kind] or COLORS.text
                line.left:SetText(spec.text)
                line.left:SetTextColor(color[1], color[2], color[3])
                line.right:SetText(spec.right or "")
                line.right:SetTextColor(color[1], color[2], color[3])
                line.highlight:SetShown(spec.encounter ~= nil)
                line:Show()
            else
                line:Hide()
            end
        end
    end
end

-- Opens a player's fights. Clicking the same player again closes the panel.
function addon.ShowPlayerDetail(zone, key)
    if not panel then CreatePanel() end
    if panel:IsShown() and state.zone == zone and state.key == key and not state.encounter then
        addon.HideDetail()
        return
    end
    state.zone, state.key, state.encounter, state.offset = zone, key, nil, 0
    panel:Show()
    addon.RenderDetail()
end

function addon.HideDetail()
    if panel then panel:Hide() end
end
