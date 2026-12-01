-- Plays fights through the real event handlers against a stubbed client.
local addon = {}
local clock = 1000
local secret = setmetatable({}, {__tostring = function() return "secret" end})
local messages, sounds = {}, 0

local Widget = {}
local function noop() end
local meta = {__index = function(_, key)
    if Widget[key] then return Widget[key] end
    if type(key) == "string" and key:match("^%u") then return noop end
end}
local function NewWidget()
    return setmetatable({scripts = {}, shown = true, width = 260, height = 200, events = {}}, meta)
end
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:GetScript(name) return self.scripts[name] end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(shown) self.shown = shown and true or false end
function Widget:IsShown() return self.shown end
function Widget:SetText(text) self.text = text end
function Widget:SetTexture(texture) self.texture = texture end
function Widget:SetAtlas(atlas) self.atlas = atlas end
function Widget:SetValue(value) self.barValue = value end
function Widget:SetMinMaxValues(low, high) self.barMin, self.barMax = low, high end
function Widget:GetStatusBarTexture() self.fill = self.fill or NewWidget(); return self.fill end
function Widget:GetFrameLevel() return 1 end
function Widget:GetCenter() return 0, 0 end
function Widget:GetEffectiveScale() return 1 end
function Widget:GetText() return self.text end
function Widget:SetSize(width, height) self.width, self.height = width, height end
function Widget:SetWidth(width) self.width = width end
function Widget:SetHeight(height) self.height = height end
function Widget:GetWidth() return self.width end
function Widget:GetHeight() return self.height end
function Widget:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Widget:RegisterEvent(event) self.events[event] = true end
function Widget:UnregisterEvent(event) self.events[event] = nil end
function Widget:CreateFontString() return NewWidget() end
function Widget:CreateTexture() return NewWidget() end
function Widget:AddLine(text) self.lines = self.lines or {}; self.lines[#self.lines + 1] = text end
function Widget:AddDoubleLine(left, right) self:AddLine(left .. " | " .. right) end

local frames = {}
CreateFrame = function()
    local widget = NewWidget()
    frames[#frames + 1] = widget
    return widget
end
UIParent = NewWidget()
Minimap = NewWidget()
local cursorX, cursorY = 0, 0
GetCursorPosition = function() return cursorX, cursorY end
GameTooltip = NewWidget()
DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) messages[#messages + 1] = text end}
SlashCmdList = {}
UISpecialFrames = {}
SOUNDKIT = {RAID_WARNING = 1}
C_Texture = {GetAtlasInfo = function() end}
-- The game's dropdown menu: keeps the last menu's owner and items.
local menuOwner, menuItems
MenuUtil = {CreateContextMenu = function(owner, build)
    menuOwner, menuItems = owner, {}
    local root = {SetScrollMode = function() end}
    local function Add(kind)
        return function(_, text, isSelected, setSelected)
            if kind == "button" then isSelected, setSelected = nil, isSelected end
            menuItems[#menuItems + 1] = {kind = kind, text = text or "", isSelected = isSelected, setSelected = setSelected}
        end
    end
    root.CreateTitle, root.CreateRadio, root.CreateCheckbox, root.CreateButton, root.CreateDivider =
        Add("title"), Add("radio"), Add("checkbox"), Add("button"), Add("divider")
    build(owner, root)
end}
local function MenuItem(pattern)
    for _, item in ipairs(menuItems) do
        if item.text:find(pattern, 1, true) then return item end
    end
end
PlaySound = function() sounds = sounds + 1 end
RAID_CLASS_COLORS = {ROGUE = {r = 1, g = 0.96, b = 0.41}}
UNKNOWNOBJECT = "Unknown"
time = function() return math.floor(clock) end
GetTime = function() return clock end
date = os.date
local shift = false
IsShiftKeyDown = function() return shift end
local zone = "Duskwood"
GetRealZoneText = function() return zone end
local secretValues = true
issecretvalue = function(value) return secretValues and value == secret end
local spellNames = {[1752] = "Sinister Strike", [116] = "Frostbolt", [133] = "Fireball", [1459] = "Arcane Intellect"}
local harmful = {[133] = true, [1752] = true, [1459] = false}
C_Spell = {
    GetSpellName = function(id) return spellNames[id] end,
    IsSpellHarmful = function(id) if id == 116 then return nil end return harmful[id] == true end,
}

-- units[token] describes what that unit token shows; `target` is the token
-- (or "player") that unit is targeting.
local units = {}
local playerState = {combat = false, dead = false, level = 30}
local function Lookup(token)
    if token == "player" then return playerState end
    return units[token]
end
local function Resolve(token)
    if token == "player" then return "player" end
    local base = token:match("^(.-)target$")
    if base and base ~= "" then
        local unit = Lookup(base)
        return unit and unit.target
    end
    local unit = units[token]
    return unit and unit.id
end
UnitExists = function(token) return Lookup(token) ~= nil end
UnitIsPlayer = function(token) local unit = Lookup(token); return unit and unit.isPlayer ~= false end
UnitCanAttack = function(_, token) local unit = units[token]; return unit and unit.hostile end
UnitName = function(token) local unit = Lookup(token); if unit then return unit.name, unit.realm end end
UnitClass = function(token) local unit = units[token]; if unit then return unit.class, unit.classFile end end
UnitLevel = function(token) local unit = Lookup(token); return unit and unit.level end
UnitFactionGroup = function(token)
    if token == "player" then return "Alliance" end
    local unit = units[token]; return unit and unit.faction
end
UnitRace = function(token) local unit = units[token]; return unit and unit.race end
UnitGUID = function(token) local unit = units[token]; return unit and unit.id end
UnitIsDeadOrGhost = function(token) local unit = Lookup(token); return unit and unit.dead end
UnitAffectingCombat = function(token) local unit = Lookup(token); return unit and unit.combat end
UnitIsUnit = function(a, b) local left = Resolve(a); return left ~= nil and left == Resolve(b) end
-- Forever surnames: tooltip data shows "Stabby Brood" while UnitName says "Stabby".
C_TooltipInfo = {GetUnit = function(token)
    local unit = units[token]
    return unit and unit.display and {lines = {{leftText = unit.display}}}
end}
local tooltipHook, tooltipUnit, tooltipLine
TooltipDataProcessor = {AddTooltipPostCall = function(_, callback) tooltipHook = callback end}
Enum = {TooltipDataType = {Unit = 2}}
function GameTooltip.GetUnit() return "name", tooltipUnit end
GameTooltipTextLeft1 = {GetText = function() return tooltipLine end}

for _, file in ipairs({"Store", "Tracker", "Format", "Units", "Report", "Skin", "UI", "Detail", "MinimapButton", "Core"}) do
    assert(loadfile("SkirmishLog/" .. file .. ".lua"))("SkirmishLog", addon)
end
local events = frames[1]
assert(events.events.ADDON_LOADED)
local function Fire(event, ...) events.scripts.OnEvent(events, event, ...) end
local function Tick(seconds)
    clock = clock + seconds
    local update = events.scripts.OnUpdate
    if update then update(events, seconds) end
end
local function Find(pattern)
    for _, text in ipairs(messages) do
        if text:find(pattern) then return true end
    end
    return false
end

SkirmishLogDB = nil
Fire("ADDON_LOADED", "Other")
assert(addon.db == nil, "Other addons' load events are ignored")
Fire("ADDON_LOADED", "SkirmishLog")
local db = SkirmishLogDB
assert(db and addon.db == db and SlashCmdList.SKIRMISHLOG and SLASH_SKIRMISHLOG1 == "/skirmish"
    and SLASH_SKIRMISHLOG2 == nil, "/skirmish is the only command")
assert(events.events.UNIT_COMBAT and events.events.PLAYER_DEAD and events.events.NAME_PLATE_UNIT_ADDED)
assert(addon.combatLog == false and not events.events.COMBAT_LOG_EVENT_UNFILTERED,
    "No combat log on this client; the unit-event path is used")
Fire("PLAYER_ENTERING_WORLD")
assert(addon.currentZone == "Duskwood")

local function Rogue()
    return {id = "Player-1", name = "Stabby", display = "Stabby Brood", class = "Rogue", classFile = "ROGUE", race = "Undead",
        faction = "Horde", level = 31, hostile = true, combat = true, target = "player"}
end

-- 0. Regression: questing next to an enemy player, each fighting monsters, is
-- not a fight, even when they target you and you target them.
playerState.combat = true
units.target = Rogue()
units.target.target = "Creature-2"
units.nameplate1 = Rogue()
units.nameplate5 = {id = "Creature-1", name = "Wolf", isPlayer = false, hostile = true, combat = true,
    target = "player"}
Fire("PLAYER_REGEN_DISABLED")
Fire("UNIT_COMBAT", "player", "WOUND", "", 40, 1)
Fire("UNIT_COMBAT", "target", "WOUND", "", 60, 1)
Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-0", 1752)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-00", 1459) -- a buff, not an attack
Tick(1)
assert(addon.tracker:Count() == 0, "Nearby enemy busy with their own monster is not a fight")
playerState.combat = false
Fire("PLAYER_REGEN_ENABLED")
Tick(3)
assert(db.zones.Duskwood == nil, "No draw is recorded for someone you never fought")
units = {}
Tick(30)

-- 1. Ganked while questing: a loss, with damage and spells recorded.
playerState.combat = true
units.target = Rogue()
units.nameplate1 = units.target
units.mouseover = {id = "Creature-1", name = "Wolf", isPlayer = false, hostile = true, combat = true, target = "player"}
units.focus = {id = "Player-9", name = "Friend", hostile = false, combat = true, target = "player"}
Fire("PLAYER_REGEN_DISABLED")
assert(addon.tracker:Count() == 0, "Being targeted by them is not yet a fight")
Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-1", 1752)
assert(addon.tracker:Count() == 1 and addon.tracker:Get("Stabby"), "Their cast at you starts the fight")
Fire("UNIT_COMBAT", "player", "WOUND", "", 120, 1)
Fire("UNIT_COMBAT", "player", "WOUND", "", secret, 1)
Fire("UNIT_COMBAT", "player", "HEAL", "", 500, 1)
Fire("UNIT_COMBAT", "target", "WOUND", "", 80, 1)
Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "cast-1", 1752)
Fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "cast-2", secret)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 116)
Tick(10)
playerState.dead = true
Fire("PLAYER_DEAD")
local stabby = db.zones.Duskwood.players.Stabby
assert(stabby and stabby.losses == 1 and stabby.wins == 0, "Dying records a loss")
assert(stabby.class == "Rogue" and stabby.classFile == "ROGUE" and stabby.level == 31 and stabby.race == "Undead"
    and stabby.faction == "Horde")
local fight = stabby.encounters[1]
assert(fight.outcome == "loss" and fight.damageTaken == 120 and fight.damageDone == 80)
assert(fight.spells["Sinister Strike"] == 1, "A cast seen on two unit tokens counts once")
assert(fight.mySpells.Frostbolt == 1 and fight.duration == 10 and fight.zone == nil)
assert(addon.tracker:Count() == 0)
assert(db.zones.Duskwood.players.Wolf == nil and db.zones.Duskwood.players.Friend == nil)

-- Combat drop after death adds nothing more.
playerState.combat = false
Fire("PLAYER_REGEN_ENABLED")
Tick(3)
assert(stabby.losses == 1 and stabby.draws == 0)
playerState.dead = false
units = {}

-- 2. Seeing them again warns once, with sound, then stays quiet for a while.
messages = {}
units.nameplate3 = Rogue()
units.nameplate3.combat = false
Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(Find("Watch out") and Find("Stabby") and Find("1 time") and sounds == 1)
messages = {}
Fire("PLAYER_TARGET_CHANGED")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(#messages == 0 and sounds == 1)
assert(addon.tracker:Count() == 0, "Seeing them out of combat is not a fight")
assert(addon.seen.Stabby == time())

-- 3. You attack them first and kill them: a win.
playerState.combat = true
units.target = Rogue()
units.target.target = "Player-77"
Fire("PLAYER_REGEN_DISABLED")
assert(addon.tracker:Count() == 0, "Targeting a player fighting someone else is not a fight yet")
Fire("UNIT_COMBAT", "target", "WOUND", "", 200, 1)
assert(addon.tracker:Count() == 0, "Damage to your target from someone else is not your fight")
Fire("PLAYER_ENTER_COMBAT")
Fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assert(addon.tracker:Get("Stabby"), "Auto-attacking your damaged target starts the fight")
Fire("PLAYER_LEAVE_COMBAT")
Tick(0.5)
units.target.dead = true
Fire("UNIT_HEALTH", "target")
assert(stabby.wins == 1 and stabby.losses == 1 and stabby.encounters[1].outcome == "win")
assert(addon.tracker:Count() == 0)
playerState.combat = false
Fire("PLAYER_REGEN_ENABLED")
units = {}

-- 3b. A harmful spell at an enemy player starts the fight at once.
playerState.combat = true
units.target = Rogue()
units.target.target = "Player-77"
Fire("PLAYER_REGEN_DISABLED")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-20", 133)
assert(addon.tracker:Get("Stabby"), "Fireball at them is an attack")
assert(addon.tracker:Get("Stabby").mySpells.Fireball == 1, "The opening spell is recorded")
Fire("PLAYER_DEAD")
assert(stabby.losses == 2)
playerState.combat = false
units = {}

-- 4. Nobody dies: a draw once combat has been over for a moment.
playerState.combat = true
units.nameplate2 = Rogue()
Fire("UNIT_COMBAT", "player", "WOUND", "", 30, 1)
Fire("PLAYER_REGEN_DISABLED")
assert(addon.tracker:Count() == 1, "Hit while they target you, no monster on you")
assert(addon.tracker:Count() == 1)
units = {}
Tick(5)
playerState.combat = false
Fire("PLAYER_REGEN_ENABLED")
Tick(1)
assert(addon.tracker:Count() == 1, "Waits briefly in case a death follows")
Tick(1.5)
assert(stabby.draws == 1 and addon.tracker:Count() == 0)
assert(events.scripts.OnUpdate == nil, "Updates stop once nothing is tracked")

-- 5. Combat resumes before the wait ends: the fight continues.
playerState.combat = true
units.nameplate2 = Rogue()
Fire("UNIT_COMBAT", "player", "WOUND", "", 30, 1)
Fire("PLAYER_REGEN_DISABLED")
playerState.combat = false
Fire("PLAYER_REGEN_ENABLED")
playerState.combat = true
Fire("PLAYER_REGEN_DISABLED")
Tick(3)
assert(addon.tracker:Count() == 1)
Fire("PLAYER_DEAD")
assert(stabby.losses == 3)
playerState.combat = false
units = {}

-- 6. Restricted values are skipped without errors.
playerState.combat = true
units.target = Rogue()
units.target.name = secret
Fire("PLAYER_REGEN_DISABLED")
Fire("UNIT_COMBAT", "target", "WOUND", "", 10, 1)
Fire("UNIT_SPELLCAST_SUCCEEDED", "target", secret, 1752)
Fire("NAME_PLATE_UNIT_ADDED", secret)
Fire("UNIT_COMBAT", secret, "WOUND", "", 10, 1)
assert(addon.tracker:Count() == 0, "A secret name is never used as a key")
playerState.combat = false
Fire("PLAYER_REGEN_ENABLED")
units = {}

-- 7. Records stay per zone; a new zone starts empty and keeps the old one.
zone = "Westfall"
Fire("ZONE_CHANGED_NEW_AREA")
assert(addon.ViewedZone() == "Westfall" and #addon.SortedPlayers(db, "Westfall") == 0)
local emptyEntries = addon.ZoneMenuEntries()
assert(#emptyEntries == 1 and emptyEntries[1].zone == "Duskwood", "The zone menu lists only zones with fights")
assert(db.zones.Duskwood.players.Stabby.losses == 3)

-- The window lists the most recent fight first.
playerState.combat = true
units.target = {id = "Player-2", name = "Frosty", realm = "Other", class = "Mage", classFile = "MAGE",
    level = -1, hostile = true, combat = true, target = "player"}
Fire("UNIT_COMBAT", "player", "WOUND", "", 30, 1)
Fire("PLAYER_REGEN_DISABLED")
Tick(5)
Fire("PLAYER_DEAD")
Tick(60)
units.target = Rogue()
units.nameplate4 = units.target
Fire("UNIT_COMBAT", "player", "WOUND", "", 30, 1)
Fire("PLAYER_REGEN_DISABLED")
clock = clock + 0.4
Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 250, 1)
Fire("UNIT_COMBAT", "nameplate4", "WOUND", "CRITICAL", 250, 1)
clock = clock + 0.4
Fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1)
Fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
Tick(5)
units.target.dead = true
Fire("UNIT_HEALTH", "target")
playerState.combat = false
units = {}
local list = addon.SortedPlayers(db, "Westfall")
assert(#list == 2 and list[1].key == "Stabby" and list[2].key == "Frosty-Other")
addon.RefreshUI()
assert(addon.rows[1].shown and addon.rows[1].left.text:find("Stabby"))
assert(addon.rows[1].right.text:find("1%-0"), "Row shows this zone's record")
assert(addon.rows[2].left.text:find("%?%?  Frosty"), "Hidden level shows as ??")
assert(not addon.rows[3].shown)
assert(addon.window.totalsText:find("2 players"))
assert(addon.rows[1].left.text:find("Stabby Brood", 1, true), "Both names show in the list")
assert(db.zones.Westfall.players.Stabby.surname == "Brood")
assert(db.zones.Duskwood.players.Stabby.surname == "Brood")

-- A surname seen on the mouseover tooltip is learned for existing records.
assert(tooltipHook, "The unit tooltip is hooked")
units.mouseover = {id = "Player-2", name = "Frosty", realm = "Other", class = "Mage", classFile = "MAGE",
    level = 33, hostile = true, combat = false}
tooltipUnit, tooltipLine = "mouseover", "Frosty Winterborn"
tooltipHook(GameTooltip)
assert(db.zones.Westfall.players["Frosty-Other"].surname == "Winterborn")
assert(addon.rows[2].left.text:find("Frosty Winterborn", 1, true))
tooltipHook({})
units = {}

-- Hovering a row shows fight details.
GameTooltip.lines = {}
addon.rows[1].scripts.OnEnter(addon.rows[1])
local tooltip = table.concat(GameTooltip.lines, "\n")
assert(tooltip:find("Stabby") and tooltip:find("W/L ratio") and tooltip:find("Won"))
assert(tooltip:find("Click to open every fight"))

-- Clicking a player opens the fight window: fights on the left, the chosen
-- fight's attacks and damage on the right.
local westFight = db.zones.Westfall.players.Stabby.encounters[1]
assert(westFight.damageDone == 250 and westFight.hitsDone == 1, "A hit seen on two unit tokens counts once")
assert(westFight.critsDone == 1 and westFight.events[1].t == 0.4)
local function PaneText(pane)
    local parts = {}
    for _, line in ipairs(pane.lines) do
        if line.shown and line.spec then parts[#parts + 1] = line.left.text .. " | " .. line.right.text end
    end
    return table.concat(parts, "\n")
end
local function PaneLine(pane, test)
    for _, line in ipairs(pane.lines) do
        if line.shown and line.spec and test(line.spec) then return line end
    end
end
addon.rows[1].scripts.OnClick(addon.rows[1])
local detail = addon.detailWindow
local listPane, mainPane = addon.detailPanes.list, addon.detailPanes.main
assert(detail and detail.shown and detail.title.text:find("Stabby"))
assert(detail.record.text:find("Record 1%-0") and detail.record.text:find("Westfall"))
assert(UISpecialFrames[#UISpecialFrames] == "SkirmishLogDetail", "Escape closes the fight window")
local firstFight = listPane.lines[1]
assert(firstFight.spec.encounter == westFight and firstFight.selectedTexture.shown, "Newest fight opens first")
-- The main pane lists attacks with damage per attack, as class-colored bars.
local parseText = PaneText(mainPane)
assert(parseText:find("Damage dealt | 250  %(") and parseText:find("Auto attack / other | 250  100.0%%"))
local barLine = PaneLine(mainPane, function(spec) return spec.kind == "bar" end)
assert(barLine and barLine.bar.shown and barLine.bar.barValue > 0.9 and barLine.icon.shown)
GameTooltip.lines = {}
barLine.scripts.OnEnter(barLine)
assert(table.concat(GameTooltip.lines, "\n"):find("1 hits, 1 crits"))
assert(mainPane.lines[1].spec.text == "Damage dealt", "The fight view starts with the damage meter")
assert(not parseText:find("Won") and not parseText:find("Timeline"), "Nothing but damage in the fight view")

-- With several fights, clicking one in the left pane opens it.
addon.ShowPlayerDetail("Duskwood", "Stabby")
local dusk = db.zones.Duskwood.players.Stabby.encounters
assert(#dusk >= 3 and listPane.lines[1].spec.encounter == dusk[1] and detail.record.text:find("Duskwood"))
local second = listPane.lines[2]
second.scripts.OnClick(second)
assert(second.selectedTexture.shown and not listPane.lines[1].selectedTexture.shown)
local secondDone = addon.FormatNumber(addon.BuildParse(dusk[2]).done.total)
assert(mainPane.lines[1].spec.right:find(secondDone, 1, true), "The chosen fight's damage shows")
detail.close.scripts.OnClick(detail.close)
assert(not detail.shown)
addon.rows[1].scripts.OnClick(addon.rows[1])
assert(detail.shown and detail.record.text:find("Westfall"), "Clicking a row switches the window to that player")

-- Clicking the zone name opens a menu of zones with recorded fights.
local zoneButton = addon.window.zoneButton
zoneButton.scripts.OnClick(zoneButton)
assert(menuOwner == zoneButton and #menuItems == 2, "One item per zone")
assert(menuItems[1].text:find("Westfall", 1, true) and menuItems[2].text:find("Duskwood", 1, true),
    "Most recent zone first")
assert(menuItems[1].text:find("(here)", 1, true) and menuItems[1].isSelected())
assert(menuItems[1].text:find("2 players  1%-1") and menuItems[2].text:find("1 player  "))
menuItems[2].setSelected()
assert(addon.ViewedZone() == "Duskwood")
assert(addon.window.zone.text:find("(viewing)", 1, true) and addon.window.zone.text:find("Duskwood"))
assert(addon.rows[1].entry.key == "Stabby" and addon.rows[1].right.text:find("1%-3"), "Shows Duskwood's history")
zoneButton.scripts.OnClick(zoneButton)
assert(menuItems[1].kind == "button" and menuItems[1].text:find("Back to Westfall"))
assert(menuItems[3].text:find("Duskwood", 1, true) and menuItems[3].isSelected())
menuItems[1].setSelected()
assert(addon.ViewedZone() == "Westfall" and addon.view.zone == nil, "Back returns to the current zone")

-- 8. Clear needs a second click; the first click alone keeps everything.
local clear = addon.window.clear
clear.scripts.OnClick(clear)
assert(db.zones.Westfall and clear.text.text:find("?", 1, true))
clock = clock + 10
clear.scripts.OnClick(clear)
assert(db.zones.Westfall, "A slow second click only asks again")
clear.scripts.OnClick(clear)
assert(db.zones.Westfall == nil and db.zones.Duskwood, "Clear removes only the viewed zone")
assert(not detail.shown, "The fight window closes when its player is cleared")
assert(clear.text.text == "C" and Find("Cleared records for Westfall"))
shift = true
clear.scripts.OnClick(clear)
clear.scripts.OnClick(clear)
assert(next(db.zones) == nil, "Shift-click twice clears every zone")
shift = false

-- 8b. The client's damage meter fills in a fight's damage once combat is over.
assert(not addon.MeterAvailable(), "No meter in the earlier scenarios")
Enum.DamageMeterType = {DamageDone = 0, DamageTaken = 7, EnemyDamageTaken = 10}
local meterSessions, meterData, meterSpells = {{sessionID = 3}}, {}, {}
C_DamageMeter = {
    GetAvailableCombatSessions = function() return meterSessions end,
    GetCombatSessionFromID = function(id, meterType) return meterData[id .. ":" .. meterType] end,
    GetCombatSessionSourceFromID = function(id, meterType, guid)
        return meterSpells[id .. ":" .. meterType .. ":" .. tostring(guid)]
    end,
}
spellNames[6603] = "Auto Attack"
local spellIcons = {[116] = 135846, [1752] = 132292, [6603] = 135274}
C_Spell.GetSpellTexture = function(spell)
    if type(spell) == "number" then return spellIcons[spell] end
    for id, name in pairs(spellNames) do if name == spell then return spellIcons[id] end end
end
assert(addon.MeterAvailable())
playerState.name = "Me"
zone = "Duskwood"
Fire("ZONE_CHANGED_NEW_AREA")
playerState.combat = true
units.target = Rogue()
Fire("PLAYER_REGEN_DISABLED")
meterSessions[2] = {sessionID = 4}
Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-m1", 1752)
assert(addon.tracker:Get("Stabby"))
-- During combat the meter's values are restricted.
meterData["4:10"] = {combatSources = {{name = secret, sourceGUID = secret, totalAmount = secret}}}
Tick(5)
playerState.dead = true
Fire("PLAYER_DEAD")
local meterFight = db.zones.Duskwood.players.Stabby.encounters[1]
assert(meterFight.outcome == "loss" and meterFight.meter == nil)
playerState.combat, playerState.dead = false, false
Fire("PLAYER_REGEN_ENABLED")
Tick(1)
Tick(1)
assert(meterFight.meter == nil, "Restricted values are not read; the read is tried again")
-- After combat the meter can be read.
meterData["4:10"] = {combatSources = {{name = "Ogre", sourceGUID = "Creature-5", totalAmount = 900},
    {name = "Stabby", sourceGUID = "Player-1", totalAmount = 1300}}}
-- The enemy's damage taken is split by attacker; spell IDs are 0 there.
meterSpells["4:10:Player-1"] = {combatSpells = {{spellID = 0, totalAmount = 1300, combatSpellDetails = {unitName = "Me"}}}}
meterData["4:0"] = {combatSources = {{name = "Me", sourceGUID = "Player-0", totalAmount = 1300, isLocalPlayer = true}}}
meterSpells["4:0:Player-0"] = {combatSpells = {{spellID = 116, totalAmount = 1000, combatSpellDetails = {unitName = "Stabby"}},
    {spellID = 6603, totalAmount = 300, combatSpellDetails = {unitName = "Stabby"}}}}
meterData["4:7"] = {combatSources = {{name = "Me", sourceGUID = "Player-0", totalAmount = 1500, isLocalPlayer = true}}}
-- On this client your damage-done spells come with a blank target name.
for _, spell in ipairs(meterSpells["4:0:Player-0"].combatSpells) do spell.combatSpellDetails.unitName = "" end
meterSpells["4:7:Player-0"] = {combatSpells = {
    {spellID = 1752, totalAmount = 700, combatSpellDetails = {unitName = "Stabby"}},
    {spellID = 6603, totalAmount = 500, combatSpellDetails = {unitName = "Ogre"}},
    {spellID = 6603, totalAmount = 300, combatSpellDetails = {unitName = "Stabby"}}}}
messages = {}
SlashCmdList.SKIRMISHLOG("meter")
assert(Find("newest fight session 4") and Find("fights waiting for its data: 1"))
assert(Find("EnemyDamageTaken: 2 sources") and Find("Stabby  1300") and Find("Me  1300  %(you%)"))
assert(Find("spell 0  1300  unit Me") and Find("spell 1752  700  unit Stabby"))
Tick(1)
assert(meterFight.meter and meterFight.meter.done, "Damage on them comes from the meter")
assert(meterFight.damageDone == 1300 and meterFight.damageTaken == 1000, "Only their hits on you count")
local meterParse = addon.BuildParse(meterFight)
assert(meterParse.done.rows[1].name == "Frostbolt" and meterParse.done.rows[1].amount == 1000)
assert(meterParse.taken.rows[1].name == "Sinister Strike" and meterParse.taken.rows[2].amount == 300)
-- Each attack bar shows its spell icon; headers have none.
assert(meterFight.meter.done.spells[1].icon == 135846, "The meter's spell icon is saved")
addon.ShowPlayerDetail("Duskwood", "Stabby")
local mainLines = addon.detailPanes.main.lines
assert(mainLines[1].spec.kind == "header" and not mainLines[1].icon.shown)
assert(mainLines[2].spec.text == "Frostbolt" and mainLines[2].icon.shown and mainLines[2].icon.texture == 135846)
assert(mainLines[3].spec.text == "Auto Attack" and mainLines[3].icon.texture == 135274)
-- Estimated bars look the icon up by name; melee uses Auto Attack; else a question mark.
local olderFight = {outcome = "draw", ended = time(), duration = 5, damageDone = 150, damageTaken = 90,
    events = {{kind = "hit", amount = 100, t = 0.5}, {kind = "mycast", spell = "Arcane Intellect", t = 2},
        {kind = "hit", amount = 50, t = 2.1}, {kind = "cast", spell = "Sinister Strike", t = 3},
        {kind = "hitme", amount = 60, t = 3.1}, {kind = "hitme", amount = 30, t = 4.5}}}
table.insert(db.zones.Duskwood.players.Stabby.encounters, olderFight)
addon.detail.encounter = olderFight
addon.RenderDetail()
for _, line in ipairs(mainLines) do
    if line.shown and line.spec and line.spec.kind == "bar" then
        local expected = ({["Melee / other"] = 135274, ["Auto attack / other"] = 135274,
            ["Sinister Strike"] = 132292})[line.spec.text] or "Interface\\Icons\\INV_Misc_QuestionMark"
        assert(line.icon.texture == expected, line.spec.text)
    end
end
addon.HideDetail()
messages = {}
SlashCmdList.SKIRMISHLOG("meter")
assert(Find("fights waiting for its data: 0"))
units = {}
C_DamageMeter, Enum.DamageMeterType = nil, nil
playerState.name = nil

-- 8c. A loss saves where you died; right-click shares a map pin of it.
local pinSet, superTracked, chatText
C_Map = {
    GetBestMapForUnit = function() return 1431 end,
    GetPlayerMapPosition = function() return {GetXY = function() return 0.45234, 0.6789 end} end,
    CanSetUserWaypointOnMap = function() return true end,
    SetUserWaypoint = function(point) pinSet = point end,
    GetUserWaypointHyperlink = function() return "PINLINK:" .. pinSet.map end,
}
UiMapPoint = {CreateFromCoordinates = function(map, x, y) return {map = map, x = x, y = y} end}
C_SuperTrack = {SetSuperTrackedUserWaypoint = function(on) superTracked = on end}
-- The chat box: pins go to General chat, with Enter left to the player.
local plainChat
ChatFrame_OpenChat = function(text) plainChat = text end
local editBox = {attributes = {}, headerUpdates = 0}
function editBox:SetAttribute(key, value) self.attributes[key] = value end
function editBox:UpdateHeader() self.headerUpdates = self.headerUpdates + 1 end
function editBox:SetText(text) chatText = text end
ChatEdit_ChooseBoxForSend = function() return editBox end
ChatEdit_ActivateChat = function(box) box.active = true end
local channels = {1, "General", false, 2, "Trade", false}
GetChannelList = function() return unpack(channels) end
zone = "Stranglethorn Vale"
Fire("PLAYER_ENTERING_WORLD")
playerState.combat, playerState.dead = true, false
units.target = Rogue()
Fire("PLAYER_REGEN_DISABLED")
Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-pin", 1752)
Tick(5)
playerState.dead = true
Fire("PLAYER_DEAD")
local pinFight = db.zones["Stranglethorn Vale"].players.Stabby.encounters[1]
assert(pinFight.outcome == "loss" and pinFight.where.map == 1431 and pinFight.where.x == 0.4523
    and pinFight.where.y == 0.6789, "A loss keeps where it happened")
playerState.dead, playerState.combat = false, false
units = {}
GameTooltip.lines = {}
addon.rows[1].scripts.OnEnter(addon.rows[1])
assert(table.concat(GameTooltip.lines, "\n"):find("Right%-click to share a map pin"))
messages = {}
addon.rows[1].scripts.OnClick(addon.rows[1], "RightButton")
assert(pinSet and pinSet.map == 1431 and pinSet.x == 0.4523 and superTracked == true, "Right-click sets the map pin")
assert(chatText == "PINLINK:1431 Horde Stabby Brood Rogue (31).", chatText)
assert(editBox.active and editBox.attributes.chatType == "CHANNEL" and editBox.attributes.channelTarget == 1
    and editBox.headerUpdates == 1 and plainChat == nil, "The chat box opens on General chat")
assert(Find("Map pin set at 45%.2, 67%.9") and Find("Press Enter to post it in General chat"))
-- General is found by name, whatever its number.
channels = {1, "LookingForGroup", false, 4, "General - Stranglethorn Vale", false}
editBox.attributes = {}
addon.rows[1].scripts.OnClick(addon.rows[1], "RightButton")
assert(editBox.attributes.channelTarget == 4)
-- Not in General: the plain chat box opens instead, and the message says why.
channels, messages, chatText = {2, "Trade", false}, {}, nil
addon.rows[1].scripts.OnClick(addon.rows[1], "RightButton")
assert(chatText == nil and plainChat and plainChat:find(" Horde Stabby Brood Rogue (31).", 1, true) and Find("not in General chat"))
-- In General, but the chat box cannot be switched: plain chat box, different message.
channels, messages, plainChat = {1, "General", false}, {}, nil
ChatEdit_ActivateChat = function() error("blocked") end
addon.rows[1].scripts.OnClick(addon.rows[1], "RightButton")
assert(plainChat and Find("Could not switch the chat box to General"))
ChatEdit_ActivateChat = function(box) box.active = true end
assert(not (addon.detailWindow and addon.detailWindow.shown and addon.detail.zone == "Stranglethorn Vale"),
    "Right-click does not open the fight window")
-- Without the client's pin API the link is built by hand and still goes to chat.
C_Map.SetUserWaypoint, chatText = nil, nil
addon.rows[1].scripts.OnClick(addon.rows[1], "RightButton")
assert(chatText and chatText:find("|Hworldmap:1431:4523:6789|h", 1, true))
-- Right-click a fight in the fight window's list pins that fight.
addon.rows[1].scripts.OnClick(addon.rows[1], "LeftButton")
local pinLine = addon.detailPanes.list.lines[1]
assert(pinLine.spec.encounter == pinFight and pinLine.spec.tooltip[1]:find("45%.2, 67%.9"))
chatText = nil
pinLine.scripts.OnClick(pinLine, "RightButton")
assert(chatText and chatText:find(" Horde Stabby Brood Rogue (31).", 1, true) and pinLine.selectedTexture.shown)
-- Wins and draws can be pinned from the player row too.
pinFight.outcome, chatText = "draw", nil
addon.rows[1].scripts.OnClick(addon.rows[1], "RightButton")
assert(chatText and chatText:find(" Horde Stabby Brood Rogue (31).", 1, true), chatText)
GameTooltip.lines = {}
addon.rows[1].scripts.OnEnter(addon.rows[1])
assert(table.concat(GameTooltip.lines, "\n"):find("where you last fought"))
pinFight.outcome = "loss"
-- A fight saved without a location says so instead of pinning.
pinFight.where, chatText, messages = nil, nil, {}
addon.rows[1].scripts.OnClick(addon.rows[1], "RightButton")
assert(chatText == nil and Find("No location was saved"))
addon.HideDetail()
C_Map, UiMapPoint, C_SuperTrack, ChatFrame_OpenChat = nil, nil, nil, nil
ChatEdit_ChooseBoxForSend, ChatEdit_ActivateChat, GetChannelList = nil, nil, nil

-- 9. Slash commands.
SlashCmdList.SKIRMISHLOG("")
assert(not addon.window.shown and db.window.hidden)
SlashCmdList.SKIRMISHLOG("show")
assert(addon.window.shown and not db.window.hidden)
SlashCmdList.SKIRMISHLOG("alerts off")
assert(db.alerts == false)
SlashCmdList.SKIRMISHLOG("lock")
assert(db.window.locked and not addon.window.grip.shown)
-- The window copies the client's damage meter: header, background, icon, bars.
local window = addon.window
local row = addon.rows[1]
assert(row.entry and row.height == 16 and row.left == row.bar.name and row.right == row.bar.value)
assert(row.left.text:find("^1%. "), "Rows are numbered")
assert(row.bar.barMax >= row.bar.barValue and row.bar.barValue > 0)
assert(row.bar.background.atlas == "ui-damagemeters-bar-shadowbg" and row.bar.edge.atlas == "ui-damagemeters-bar-shadowedge")
assert(window.background.atlas == "damagemeters-background" and window.header.art.atlas == "ui-damagemeters-header-bar")
assert(window.zone.text:find(addon.ViewedZone(), 1, true), "The header title is the zone")
assert(row.icon.texture:find("QuestionMark"), "No class icon data: a question mark")
CLASS_ICON_TCOORDS = {ROGUE = {0.5, 0.73, 0, 0.25}, MAGE = {0.25, 0.49, 0, 0.25}}
addon.RefreshUI()
assert(row.icon.texture:find("Classes"), "Class icon from CLASS_ICON_TCOORDS")
local noAtlas = C_Texture.GetAtlasInfo
C_Texture.GetAtlasInfo = function(name)
    if name:find("^classicon%-") then
        return {file = "atlas-file", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1}
    end
end
addon.RefreshUI()
assert(row.icon.texture == "atlas-file", "The client's class icon atlas comes first")
C_Texture.GetAtlasInfo, CLASS_ICON_TCOORDS = noAtlas, nil
assert(row.bar.fill.atlas == "UI-HUD-CoolDownManager-Bar", "The meter's bar fill")
-- The gear opens a settings menu.
window.settings.scripts.OnClick(window.settings)
assert(menuOwner == window.settings and MenuItem("Lock window").isSelected())
local sound = db.alertSound
MenuItem("Alert sound").setSelected()
assert(db.alertSound == not sound)
MenuItem("Alert sound").setSelected()
MenuItem("Lock window").setSelected()
assert(not db.window.locked and window.grip.shown)
MenuItem("Lock window").setSelected()
assert(db.window.locked and not window.grip.shown)
-- The red button collapses the window to its header and back, keeping its open height.
local openHeight = window.height
window.collapse.scripts.OnClick(window.collapse)
assert(db.window.collapsed and not window.body.shown and window.height == addon.Skin.HEADER)
assert(db.window.height == openHeight and window.collapse.art.atlas == "UI-QuestTrackerButton-Expand-All")
window.collapse.scripts.OnClick(window.collapse)
assert(not db.window.collapsed and window.body.shown and window.height == openHeight)
assert(window.collapse.art.atlas == "UI-QuestTrackerButton-Collapse-All")
-- The minimap button opens and closes the addon, opens settings, and moves by dragging.
local minimapButton = addon.minimapButton
assert(minimapButton.shown and db.minimap.angle == 200)
minimapButton.scripts.OnClick(minimapButton, "LeftButton")
assert(not window.shown and db.window.hidden)
minimapButton.scripts.OnClick(minimapButton, "LeftButton")
assert(window.shown and not db.window.hidden)
minimapButton.scripts.OnClick(minimapButton, "RightButton")
assert(menuOwner == minimapButton and MenuItem("Minimap button").isSelected())
MenuItem("Minimap button").setSelected()
assert(db.minimap.hide and not minimapButton.shown)
SlashCmdList.SKIRMISHLOG("minimap")
assert(not db.minimap.hide and minimapButton.shown)
MenuItem("Close Skirmish Log").setSelected()
assert(not window.shown and db.window.hidden)
SlashCmdList.SKIRMISHLOG("show")
cursorX, cursorY = 0, 50
minimapButton.scripts.OnDragStart(minimapButton)
minimapButton.scripts.OnUpdate(minimapButton)
minimapButton.scripts.OnDragStop(minimapButton)
assert(math.abs(db.minimap.angle - 90) < 1e-9 and minimapButton.scripts.OnUpdate == nil, "Dragging sets the angle")
local offsetX, offsetY = addon.MinimapOffset(90, 80)
assert(math.abs(offsetX) < 1e-9 and math.abs(offsetY - 80) < 1e-9)
messages = {}
SlashCmdList.SKIRMISHLOG("name")
assert(Find("Target a player"))
units.target = Rogue()
messages = {}
SlashCmdList.SKIRMISHLOG("name")
assert(Find('UnitName: "Stabby"') and Find('tooltip data: "Stabby Brood"') and Find("nameplate: <none>"))
assert(Find("surname found: Brood"))
units = {}
messages = {}
SlashCmdList.SKIRMISHLOG("status")
assert(Find("combat log not available"))

-- Saved data reloads cleanly.
local reloaded = addon.NormalizeDB(db)
assert(reloaded.alerts == false and reloaded.window.locked and reloaded.minimap.angle == 90)
secretValues = false

print("core tests passed")
