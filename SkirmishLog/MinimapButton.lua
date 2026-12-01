-- Minimap button: left-click opens or closes Skirmish Log, right-click opens
-- its settings, and dragging moves it around the minimap's edge.
local _, addon = ...

local ICON = "Interface\\Icons\\Ability_DualWield"
local EDGE = 5 -- distance outside the minimap's edge

local button, settings

-- Offset from the minimap's center for an angle in degrees (0 = right,
-- counter-clockwise).
function addon.MinimapOffset(angle, radius)
    local radians = math.rad(angle)
    return math.cos(radians) * radius, math.sin(radians) * radius
end

local function Place()
    local x, y = addon.MinimapOffset(settings.angle, Minimap:GetWidth() / 2 + EDGE)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function FollowCursor()
    local centerX, centerY = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    settings.angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
    Place()
end

-- The minimap's standard round button: border, dark backing, icon.
function addon.CreateMinimapButton(db)
    settings = db.minimap
    button = CreateFrame("Button", "SkirmishLogMinimapButton", Minimap)
    addon.minimapButton = button
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexture(ICON)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            addon.OpenSettings(self)
        else
            addon.SetShown(not addon.window:IsShown())
        end
    end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Skirmish Log", 1, 0.82, 0)
        GameTooltip:AddLine("Left-click: open or close", 1, 1, 1)
        GameTooltip:AddLine("Right-click: settings", 1, 1, 1)
        GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    Place()
    button:SetShown(not settings.hide)
end

function addon.SetMinimapButtonShown(shown)
    settings.hide = not shown
    button:SetShown(shown)
end
