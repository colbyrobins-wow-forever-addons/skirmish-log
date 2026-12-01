local addon = {}
assert(loadfile("SkirmishLog/Format.lua"))("SkirmishLog", addon)

assert(addon.FormatAgo(5) == "now" and addon.FormatAgo(125) == "2m")
assert(addon.FormatAgo(7200) == "2h" and addon.FormatAgo(200000) == "2d" and addon.FormatAgo(nil) == "?")
assert(addon.FormatDuration(42) == "42s" and addon.FormatDuration(125) == "2m 05s" and addon.FormatDuration(-1) == "0s")
assert(addon.FormatNumber(950) == "950" and addon.FormatNumber(1234) == "1.2k")
assert(addon.FormatNumber(25000) == "25k" and addon.FormatNumber(2500000) == "2.5m")
assert(addon.FormatLevel(60) == "60" and addon.FormatLevel(-1) == "??" and addon.FormatLevel(nil) == "??")
assert(addon.FormatRatio(0, 0) == "-" and addon.FormatRatio(3, 0) == "3.0")
assert(addon.FormatRatio(3, 2) == "1.5" and addon.FormatRatio(0, 4) == "0.0")
assert(addon.FormatRecord(3, 1) == "3-1" and addon.FormatRecord(nil, nil) == "0-0")
local r, g = addon.RecordColor(0, 2)
assert(r == 1 and g < 1)
r, g = addon.RecordColor(2, 0)
assert(g == 1 and r < 1)
assert(addon.OutcomeText("win"):find("Won") and addon.OutcomeText("loss"):find("Lost"))
assert(addon.OutcomeText("odd"):find("Draw"))

local spells = addon.TopSpells({
    {spells = {Fireball = 2, Blink = 1}},
    {spells = {Fireball = 1, Polymorph = 3, [5] = 1, Bad = "x"}},
    {},
}, "spells", 2)
assert(#spells == 2 and spells[1].name == "Fireball" and spells[1].count == 3 and spells[2].name == "Polymorph")
assert(addon.FormatSpells(spells) == "Fireball x3, Polymorph x3")
assert(#addon.TopSpells(nil, "spells") == 0)

local summary = addon.EncounterSummary({outcome = "loss", duration = 65, damageTaken = 1500, damageDone = 300})
assert(summary:find("Lost") and summary:find("1m 05s") and summary:find("taken 1.5k") and summary:find("dealt 300"))


-- Map pins: coordinates as the map shows them, and the shareable chat link.
assert(addon.FormatCoords(0.4523, 0.6789) == "45.2, 67.9")
local pinLink = addon.MapPinLink({map = 1431, x = 0.45234, y = 0.6789})
assert(pinLink:find("|Hworldmap:1431:4523:6789|h", 1, true) and pinLink:find("Map Pin Location", 1, true))
local share = addon.PinShareText("LINK", {name = "Stabby", level = 31, class = "Rogue", faction = "Alliance"}, "Horde")
assert(share == "LINK Ally Stabby Rogue (31).", share)
-- Fights saved before factions were kept: the side opposite yours.
assert(addon.PinShareText("LINK", {name = "Stabby", level = -1}, "Alliance") == "LINK Horde Stabby.")
assert(addon.PinShareText("LINK", {name = "Stabby"}, nil) == "LINK Stabby.")
print("format tests passed")
