local addon = {}
local secret = {}
issecretvalue = function(value) return value == secret end
assert(loadfile("ForeverHitList/Store.lua"))("ForeverHitList", addon)
assert(loadfile("ForeverHitList/Units.lua"))("ForeverHitList", addon)

-- Surname: the word right after the player's own name in displayed text.
assert(addon.SurnameFrom("Hyperion Brood", "Hyperion") == "Brood")
assert(addon.SurnameFrom("|cffff0000Hyperion Brood|r", "Hyperion") == "Brood", "Color codes are ignored")
assert(addon.SurnameFrom("Private Hyperion Brood", "Hyperion") == "Brood", "A title before the name is fine")
assert(addon.SurnameFrom("Hyperion Brood-OtherRealm", "Hyperion") == "Brood")
assert(addon.SurnameFrom("Hyperion O'Neil", "Hyperion") == "O'Neil")
assert(addon.SurnameFrom("Hyperion", "Hyperion") == nil)
assert(addon.SurnameFrom("Hyperion <Guild>", "Hyperion") == nil)
assert(addon.SurnameFrom("Hyperion-Realm", "Hyperion") == nil)
assert(addon.SurnameFrom("Xhyperion Brood", "hyperion") == nil, "Only the whole name counts")
assert(addon.SurnameFrom("Somebody Else", "Hyperion") == nil)
assert(addon.SurnameFrom("Hyperion 42", "Hyperion") == nil)
assert(addon.SurnameFrom(nil, "Hyperion") == nil and addon.SurnameFrom("Hyperion Brood", nil) == nil)
assert(addon.SurnameFrom("Hyperion " .. string.rep("x", 30), "Hyperion") == nil)

assert(addon.DisplayName({name = "Hyperion", surname = "Brood"}) == "Hyperion Brood")
assert(addon.DisplayName({name = "Hyperion"}) == "Hyperion" and addon.DisplayName({name = "A", surname = ""}) == "A")

-- Sources: tooltip data first, then the nameplate.
local tooltipText, plateText = nil, nil
C_TooltipInfo = {GetUnit = function() return {lines = {{leftText = tooltipText}}} end}
C_NamePlate = {GetNamePlateForUnit = function()
    return {UnitFrame = {name = {GetText = function() return plateText end}}}
end}
plateText = "Hyperion Brood"
assert(addon.ReadSurname("nameplate1", "Hyperion", "Hyperion") == "Brood")
plateText = nil
assert(addon.ReadSurname("target", "Hyperion", "Hyperion") == "Brood", "Remembered per player")
tooltipText = secret
plateText = secret
assert(addon.ReadSurname("target", "Other", "Other") == nil, "Restricted text is skipped")
tooltipText = "Other Name"
assert(addon.ReadSurname("target", "Other", "Other") == "Name")
C_TooltipInfo = {GetUnit = function() error("not allowed") end}
C_NamePlate = nil
assert(addon.ReadSurname("target", "Third", "Third") == nil, "Failing or missing APIs read as nothing")
local sources = addon.NameSources("target")
assert(#sources == 2 and sources[1][1] == "tooltip data" and sources[1][2] == nil)

-- The client's damage meter, when the client has one.
assert(not addon.MeterAvailable() and addon.LatestMeterSession() == 0)
assert(select(2, addon.ReadMeterFight(1, 1, {name = "X"})) == "unavailable")
Enum = {DamageMeterType = {DamageDone = 0, DamageTaken = 7}}
local asked = {}
C_DamageMeter = {
    GetAvailableCombatSessions = function() return {{sessionID = 2}, {sessionID = secret}, {sessionID = 9}} end,
    GetCombatSessionFromID = function(id) asked[#asked + 1] = id end,
    GetCombatSessionSourceFromID = function() end,
}
assert(addon.MeterAvailable() and addon.LatestMeterSession() == 9, "Restricted session IDs are skipped")
addon.MeterFight = function() return nil, "empty" end
assert(select(2, addon.ReadMeterFight(1, 9, {name = "X"})) == "empty")
assert(asked[1] == 4 and asked[#asked] == 9, "At most six sessions are read per fight")
C_DamageMeter.GetCombatSessionFromID = function() error("blocked") end
assert(select(2, addon.ReadMeterFight(9, 9, {name = "X"})) == "error")


-- Health and power: restricted values are left out, never guessed.
local vitalUnit = {}
UnitHealth = function() return vitalUnit.health end
UnitHealthMax = function() return vitalUnit.healthMax end
UnitPower = function() return vitalUnit.power end
UnitPowerMax = function() return vitalUnit.powerMax end
UnitPowerType = function() return 0, vitalUnit.token end
vitalUnit = {health = 340.4, healthMax = 1520, power = 200, powerMax = 3000, token = "MANA"}
local vitals = addon.ReadVitals("target")
assert(vitals.health == 340 and vitals.healthMax == 1520 and vitals.power == 200 and vitals.powerMax == 3000
    and vitals.powerType == "MANA")
vitalUnit = {health = secret, healthMax = 1520, power = secret, powerMax = 0, token = secret}
vitals = addon.ReadVitals("target")
assert(vitals.health == nil and vitals.healthMax == 1520 and vitals.power == nil and vitals.powerMax == nil
    and vitals.powerType == nil, "Restricted health and a unit with no power")
vitalUnit = {health = secret, healthMax = secret}
assert(addon.ReadVitals("target") == nil, "Nothing readable")
UnitHealth = function() error("blocked") end
assert(addon.ReadVitals("target") == nil)
print("units tests passed")
