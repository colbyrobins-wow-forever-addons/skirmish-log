-- Guarded reads of unit information. Restricted (secret) values and failing
-- calls read as nil, so nothing restricted is compared, saved, or used as a key.
local _, addon = ...

function addon.Readable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function Public(value)
    if addon.Readable(value) then return value end
end

function addon.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return nil end
    return Public(a), Public(b), Public(c), Public(d)
end

local Call = addon.Call

function addon.IsTrue(value)
    return addon.Readable(value) and value and true or false
end

local IsTrue = addon.IsTrue

local function Text(value)
    if type(value) == "string" and value ~= "" then return value end
end

-- Forever shows a surname ("Hyperion Brood") that UnitName leaves out. Takes
-- the word right after the player's name in displayed text, or nil.
function addon.SurnameFrom(text, name)
    if type(text) ~= "string" or type(name) ~= "string" or name == "" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local first, last = text:find(name, 1, true)
    if not first then return nil end
    if first > 1 and text:sub(first - 1, first - 1) ~= " " then return nil end
    local surname = text:sub(last + 1):match("^ ([%a\128-\255][%a\128-\255']*)")
    if surname and #surname <= 24 then return surname end
end

-- Where a unit's displayed name can be read, as {label, text} pairs.
function addon.NameSources(unit)
    local sources = {}
    local ok, data = pcall(function()
        return C_TooltipInfo and C_TooltipInfo.GetUnit and C_TooltipInfo.GetUnit(unit)
    end)
    local lines = ok and addon.Readable(data) and type(data) == "table" and data.lines
    local line = addon.Readable(lines) and type(lines) == "table" and lines[1]
    sources[#sources + 1] = {"tooltip data", type(line) == "table" and line.leftText or nil}
    local plateOk, plateText = pcall(function()
        local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
        local frame = plate and plate.UnitFrame
        return frame and frame.name and frame.name:GetText()
    end)
    sources[#sources + 1] = {"nameplate", plateOk and plateText or nil}
    return sources
end

addon.surnames = {}

-- The unit's surname from any readable source; remembered per player key.
function addon.ReadSurname(unit, name, key)
    if key and addon.surnames[key] then return addon.surnames[key] end
    for _, source in ipairs(addon.NameSources(unit)) do
        local text = source[2]
        local surname = addon.Readable(text) and addon.SurnameFrom(text, name)
        if surname then
            if key then addon.surnames[key] = surname end
            return surname
        end
    end
end

-- Units checked for enemy players, besides nameplates.
addon.SCAN_UNITS = {"target", "focus", "mouseover", "softenemy"}
addon.MAX_NAMEPLATES = 40

-- Identity of a hostile player unit, or nil for anything else.
function addon.ReadEnemy(unit)
    if not IsTrue(Call(UnitExists, unit)) or not IsTrue(Call(UnitIsPlayer, unit)) then return nil end
    if not IsTrue(Call(UnitCanAttack, "player", unit)) then return nil end
    local name, realm = Call(UnitName, unit)
    name, realm = Text(name), Text(realm)
    if not name or name == UNKNOWNOBJECT then return nil end
    local className, classFile = Call(UnitClass, unit)
    local level = Call(UnitLevel, unit)
    local key = addon.PlayerKey(name, realm)
    return {
        key = key,
        name = name,
        surname = addon.ReadSurname(unit, name, key),
        realm = realm,
        class = Text(className),
        classFile = Text(classFile),
        race = Text((Call(UnitRace, unit))),
        level = type(level) == "number" and level or nil,
        guid = Text((Call(UnitGUID, unit))),
    }
end

function addon.UnitDead(unit)
    return IsTrue(Call(UnitIsDeadOrGhost, unit))
end

function addon.SameUnit(a, b)
    return IsTrue(Call(UnitIsUnit, a, b))
end

function addon.InCombat(unit)
    return IsTrue(Call(UnitAffectingCombat, unit))
end

function addon.PlayerLevel()
    local level = Call(UnitLevel, "player")
    return type(level) == "number" and level or nil
end

function addon.SpellName(spellID)
    if type(spellID) ~= "number" then return nil end
    if C_Spell and C_Spell.GetSpellName then return Text((Call(C_Spell.GetSpellName, spellID))) end
    return Text((Call(GetSpellInfo, spellID)))
end

-- True or false when the client says whether a spell is harmful, else nil.
function addon.SpellHarmful(spellID)
    if type(spellID) ~= "number" then return nil end
    local harmful
    if C_Spell and C_Spell.IsSpellHarmful then
        harmful = Call(C_Spell.IsSpellHarmful, spellID)
    elseif IsHarmfulSpell then
        local name = addon.SpellName(spellID)
        harmful = name and Call(IsHarmfulSpell, name)
    end
    if harmful == nil then return nil end
    return harmful and true or false
end

-- A monster (not a player) that is in combat and targeting you.
function addon.MonsterOnMe(unit)
    if not IsTrue(Call(UnitExists, unit)) or IsTrue(Call(UnitIsPlayer, unit)) then return false end
    return IsTrue(Call(UnitCanAttack, "player", unit)) and addon.InCombat(unit)
        and addon.SameUnit(unit .. "target", "player")
end

function addon.ZoneText()
    return Text((Call(GetRealZoneText))) or Text((Call(GetZoneText)))
end

function addon.ClassColor(classFile)
    local colors = CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS
    local color = classFile and colors and colors[classFile]
    if color then return color.r, color.g, color.b end
    return 0.75, 0.75, 0.75
end
