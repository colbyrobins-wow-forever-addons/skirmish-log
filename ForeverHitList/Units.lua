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
    return {
        key = addon.PlayerKey(name, realm),
        name = name,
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
