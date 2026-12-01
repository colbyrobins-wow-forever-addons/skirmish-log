-- The look of the game's built-in damage meter (DamageMeterSessionWindow), shared
-- by every Skirmish Log window. Atlases, fonts, button sizes, and anchors were
-- read from the client's own meter window. The client keeps row size and text
-- insets secret, so those were measured from a screenshot.
local _, addon = ...

local Skin = {
    HEADER = 32, ROW = 16, GAP = 2, ICON_WIDTH = 24,
    TITLE_FONT = "GameFontNormalMed1", BAR_FONT = "NumberFontNormal",
}
addon.Skin = Skin

local function AtlasTexture(parent, layer, atlas, sublevel)
    local texture = parent:CreateTexture(nil, layer, nil, sublevel)
    texture:SetAtlas(atlas)
    return texture
end

local function ShowTooltip(owner, text)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(type(text) == "function" and text() or text, 1, 1, 1, 1, true)
    GameTooltip:Show()
end

local function HideTooltip()
    GameTooltip:Hide()
end

-- `text` may be a function, read each time the tooltip opens.
function Skin.Tooltip(button, text)
    button:SetScript("OnEnter", function(self) ShowTooltip(self, text) end)
    button:SetScript("OnLeave", HideTooltip)
end

local function NewButton(parent, width, height, tooltip, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", onClick)
    Skin.Tooltip(button, tooltip)
    return button
end

-- The meter's translucent window background.
function Skin.Background(frame)
    local background = AtlasTexture(frame, "BACKGROUND", "damagemeters-background")
    background:SetAllPoints()
    background:SetAlpha(0.5)
    return background
end

-- The header bar across the top; dragging it moves the window.
function Skin.Header(frame, onDragStart, onDragStop)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(Skin.HEADER)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", onDragStart)
    header:SetScript("OnDragStop", onDragStop)
    header.art = AtlasTexture(header, "BACKGROUND", "ui-damagemeters-header-bar")
    header.art:SetAllPoints()
    return header
end

-- The red button at the header's right end.
function Skin.RedButton(header, tooltip, onClick)
    local button = NewButton(header, 18, 19, tooltip, onClick)
    button:SetPoint("TOPRIGHT", -3, -5)
    button.art = AtlasTexture(button, "ARTWORK", "UI-QuestTrackerButton-Collapse-All")
    button.art:SetAllPoints()
    local highlight = AtlasTexture(button, "HIGHLIGHT", "UI-QuestTrackerButton-Red-Highlight")
    highlight:SetAllPoints()
    highlight:SetBlendMode("ADD")
    return button
end

function Skin.GearButton(header, tooltip, onClick)
    local button = NewButton(header, 27, 27, tooltip, onClick)
    AtlasTexture(button, "ARTWORK", "common-dropdown-a-button-settings-shadowless"):SetAllPoints()
    local highlight = AtlasTexture(button, "HIGHLIGHT", "common-dropdown-a-button-settings-shadowless")
    highlight:SetAllPoints()
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.4)
    return button
end

-- The meter's round lettered button (its "C" session button).
function Skin.LetterButton(header, letter, tooltip, onClick)
    local button = NewButton(header, 18, 18, tooltip, onClick)
    local art = AtlasTexture(button, "BACKGROUND", "common-dropdown-c-button")
    art:SetPoint("TOPLEFT", -7, 7)
    art:SetPoint("BOTTOMRIGHT", 7, -7)
    local hover = AtlasTexture(button, "OVERLAY", "common-dropdown-c-button-hover-arrow")
    hover:SetSize(12, 5)
    hover:SetPoint("BOTTOM", 0, -5)
    hover:Hide()
    button.text = button:CreateFontString(nil, "OVERLAY", Skin.TITLE_FONT)
    button.text:SetAllPoints()
    button.text:SetText(letter)
    button:SetScript("OnEnter", function(self)
        hover:Show()
        ShowTooltip(self, tooltip)
    end)
    button:SetScript("OnLeave", function()
        hover:Hide()
        HideTooltip()
    end)
    return button
end

-- The meter's dropdown: gold arrow, then the title text. Anchor its right edge.
-- Dragging it moves the window like the rest of the header.
function Skin.Dropdown(header, tooltip, onClick)
    local button = NewButton(header, 25, 25, tooltip, onClick)
    button:SetPoint("TOPLEFT", 2, -3)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", header:GetScript("OnDragStart"))
    button:SetScript("OnDragStop", header:GetScript("OnDragStop"))
    local arrow = AtlasTexture(button, "OVERLAY", "common-dropdown-a-button-shadowless")
    arrow:SetSize(27, 27)
    arrow:SetPoint("CENTER", button, "LEFT", 12.5, -2)
    button.text = button:CreateFontString(nil, "OVERLAY", Skin.TITLE_FONT)
    button.text:SetPoint("LEFT", arrow, "RIGHT", 0, 3)
    button.text:SetPoint("RIGHT")
    button.text:SetJustifyH("LEFT")
    button.text:SetWordWrap(false)
    return button
end

-- A meter bar: status bar on a shadowed track, name on the left, value on the
-- right, in the meter's outlined number font. Fill it with SetMinMaxValues,
-- SetValue, and SetStatusBarColor.
function Skin.Bar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:GetStatusBarTexture():SetAtlas("UI-HUD-CoolDownManager-Bar")
    bar.background = AtlasTexture(bar, "BACKGROUND", "ui-damagemeters-bar-shadowbg")
    bar.background:SetAllPoints()
    bar.edge = AtlasTexture(bar, "OVERLAY", "ui-damagemeters-bar-shadowedge", -1)
    bar.edge:SetAllPoints()
    bar.value = bar:CreateFontString(nil, "OVERLAY", Skin.BAR_FONT)
    bar.value:SetDrawLayer("OVERLAY", 1)
    bar.value:SetPoint("RIGHT", -5, 0)
    bar.value:SetJustifyH("RIGHT")
    bar.name = bar:CreateFontString(nil, "OVERLAY", Skin.BAR_FONT)
    bar.name:SetDrawLayer("OVERLAY", 1)
    bar.name:SetPoint("LEFT", 3, 0)
    bar.name:SetPoint("RIGHT", bar.value, "LEFT", -4, 0)
    bar.name:SetJustifyH("LEFT")
    bar.name:SetWordWrap(false)
    return bar
end

-- The meter's corner resize handle, placed in `parent`, sizing `frame`. It is
-- invisible until shown with SetAlpha.
function Skin.ResizeHandle(parent, frame, onDone)
    local grip = CreateFrame("Button", nil, parent)
    grip:SetSize(60, 60)
    grip:SetPoint("BOTTOMRIGHT", 9, -8)
    grip:SetHitRectInsets(38, 0, 38, 0)
    AtlasTexture(grip, "ARTWORK", "damagemeters-scalehandle"):SetAllPoints()
    AtlasTexture(grip, "HIGHLIGHT", "damagemeters-scalehandle-hover"):SetAllPoints()
    grip:SetAlpha(0)
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        onDone()
    end)
    return grip
end

-- Class icon cropped to the meter's 24x16 icon slot: the client's class icon
-- atlas, else the character-creation icon sheet, else a question mark.
function Skin.SetClassIcon(icon, classFile)
    local left, right, top, bottom = 0.08, 0.92, 0.08, 0.92
    local atlas = classFile and C_Texture.GetAtlasInfo("classicon-" .. string.lower(classFile))
    local coords = classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
    if atlas then
        icon:SetTexture(atlas.file or atlas.filename)
        left, right, top, bottom = atlas.leftTexCoord, atlas.rightTexCoord, atlas.topTexCoord, atlas.bottomTexCoord
    elseif coords then
        icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        left, right, top, bottom = coords[1], coords[2], coords[3], coords[4]
    else
        icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    local cut = (bottom - top) / 6
    icon:SetTexCoord(left, right, top + cut, bottom - cut)
end
