local addon = {}
date = os.date
assert(loadfile("ForeverHitList/Store.lua"))("ForeverHitList", addon)
assert(loadfile("ForeverHitList/Format.lua"))("ForeverHitList", addon)
assert(loadfile("ForeverHitList/Report.lua"))("ForeverHitList", addon)

local function Joined(lines)
    local parts = {}
    for _, line in ipairs(lines) do parts[#parts + 1] = line.text .. " | " .. (line.right or "") end
    return table.concat(parts, "\n")
end

local fight = {
    outcome = "loss", ended = 1700000000, duration = 14, myLevel = 30, enemyLevel = 32,
    damageTaken = 1500, damageDone = 640, hitsTaken = 6, biggestTaken = 410, critsTaken = 2,
    hitsDone = 3, biggestDone = 300, critsDone = 0,
    spells = {["Sinister Strike"] = 3, Kick = 1}, mySpells = {Frostbolt = 2},
    events = {
        {kind = "cast", spell = "Cheap Shot", t = 0},
        {kind = "hitme", amount = 410, crit = true, t = 0.4},
        {kind = "avoidme", what = "DODGE", t = 1.2},
        {kind = "mycast", spell = "Frostbolt", t = 2},
        {kind = "hit", amount = 300, t = 2.1},
        {kind = "avoid", what = "PARRY", t = 3},
    },
    eventsDropped = 4,
}
local older = {outcome = "win", ended = 1690000000, duration = 70, damageTaken = 100, damageDone = 2000}
local player = {name = "Stabby", level = 32, class = "Rogue", wins = 1, losses = 1, draws = 2,
    encounters = {fight, older}}

assert(addon.PlayerTitle(player) == "Stabby  32  Rogue")
assert(addon.PlayerTitle({name = "Who"}) == "Who  ??")
local named = {name = "Stabby", surname = "Brood", level = 32, class = "Rogue", wins = 0, losses = 0, draws = 0,
    encounters = {fight}}
assert(addon.PlayerTitle(named) == "Stabby Brood  32  Rogue", "Both names show")

assert(addon.RecordText(player) == "Record 1-1, 2 draws   W/L 1.0")
assert(addon.RecordText({wins = 2, losses = 0, draws = 0}) == "Record 2-0   W/L 2.0")

-- The fight window's left pane: one clickable line per fight, newest first,
-- with the open fight marked.
local list = addon.FightLines(player, older)
assert(#list == 2 and list[1].encounter == fight and list[2].encounter == older)
assert(list[1].text:find("Lost") and list[1].right == "14s" and not list[1].selected)
assert(list[2].text:find("Won") and list[2].right == "1m 10s" and list[2].selected)
local none = addon.FightLines({name = "X", wins = 0, losses = 0, draws = 0, encounters = {}})
assert(#none == 1 and none[1].text:find("No fights") and not none[1].encounter)

-- Damage breakdown: hits go to the nearest cast just before (or same moment).
local parseFight = {outcome = "win", ended = 1700000000, duration = 10, damageDone = 1000, damageTaken = 900,
    events = {
        {kind = "mycast", spell = "Frostbolt", t = 1.0},
        {kind = "hit", amount = 400, t = 1.8, crit = true},
        {kind = "cast", spell = "Sinister Strike", t = 2.0},
        {kind = "hitme", amount = 300, t = 2.0},
        {kind = "hit", amount = 100, t = 4.0},
        {kind = "hitme", amount = 150, t = 5.0},
        {kind = "hitme", amount = 50, t = 5.5, spell = "Ambush"},
        {kind = "hit", amount = 200, t = 6.0},
        {kind = "mycast", spell = "Fire Blast", t = 6.1},
    }}
local parse = addon.BuildParse(parseFight)
local function Row(side, name)
    for _, row in ipairs(side.rows) do if row.name == name then return row end end
end
local done, taken = parse.done, parse.taken
assert(done.total == 1000 and done.dps == 100 and done.estimated)
assert(done.rows[1].name == "Frostbolt" and done.rows[1].amount == 400 and done.rows[1].percent == 40)
assert(Row(done, "Frostbolt").crits == 1 and Row(done, "Frostbolt").biggest == 400)
assert(Row(done, "Fire Blast").amount == 200, "A cast reported just after its hit still matches")
assert(Row(done, "Auto attack / other").amount == 100, "A hit with no cast nearby is melee or other")
assert(Row(done, "Beyond timeline limit").amount == 300 and Row(done, "Beyond timeline limit").untracked)
assert(taken.total == 900 and Row(taken, "Sinister Strike").amount == 300)
assert(Row(taken, "Melee / other").amount == 150 and Row(taken, "Ambush").amount == 50)
assert(taken.rows[1].name == "Beyond timeline limit" and taken.rows[1].amount == 400)

-- Exact spells (combat log) are not estimates.
local exact = addon.BuildParse({duration = 0, damageTaken = 80,
    events = {{kind = "hitme", amount = 80, t = 1, spell = "Melee"}}})
assert(not exact.taken.estimated and exact.taken.dps == 80 and exact.taken.rows[1].name == "Melee")
assert(#exact.done.rows == 0 and exact.done.total == 0)

-- Old fights with totals only.
local oldParse = addon.BuildParse(older)
assert(oldParse.done.rows[1].name == "No breakdown saved" and oldParse.done.rows[1].amount == 2000)

-- The fight view is the damage meter and nothing else.
local parseLines = addon.EncounterParseLines(parseFight)
local parseText = Joined(parseLines)
assert(parseLines[1].text == "Damage dealt" and parseLines[1].right == "1.0k  (100 DPS)")
assert(parseText:find("Damage taken | 900  %(90 DPS%)"))
for _, line in ipairs(parseLines) do
    assert(line.kind == "bar" or line.kind == "header" or line.kind == "spacer", "Only bars: " .. line.text)
end
local frost
for _, line in ipairs(parseLines) do
    if line.text == "Frostbolt" then frost = line end
end
assert(frost.kind == "bar" and frost.owner == "mine" and frost.fraction == 1 and frost.right == "400  40.0%")
assert(frost.tooltip[1] == "1 hits, 1 crits (100%)" and frost.tooltip[2] == "Average 400, biggest 400")
local blast
for _, line in ipairs(parseLines) do if line.text == "Fire Blast" then blast = line end end
assert(blast.fraction == 0.5)
local strike
for _, line in ipairs(parseLines) do if line.text == "Sinister Strike" then strike = line end end
assert(strike.owner == "theirs")
local empty = Joined(addon.EncounterParseLines({duration = 5}))
assert(select(2, empty:gsub("No damage recorded", "")) == 2)

-- The client's damage meter.
assert(addon.MeterNameMatches("Stabby", "Stabby") and addon.MeterNameMatches("Stabby Brood", "Stabby"))
assert(addon.MeterNameMatches("Stabby-Realm", "Stabby") and not addon.MeterNameMatches("Stabbyx", "Stabby"))
assert(not addon.MeterNameMatches(nil, "Stabby") and not addon.MeterNameMatches("Stabby", nil))
local function Raw(found, total, spells) return {found = found, total = total, spells = spells or {}} end
-- The enemy's damage taken is split by attacker (spell 0); `unit` names who.
local function OnThem(entries)
    local spells, total = {}, 0
    for _, entry in ipairs(entries) do
        spells[#spells + 1] = {name = "Other", amount = entry[2], unit = entry[1]}
        total = total + entry[2]
    end
    return Raw(true, total, spells)
end
-- You also hit a nearby NPC: your total on them comes from their entry, and
-- your spells cannot be tied to them, so one bar; their hits on you only.
local npc = addon.MeterFight({onThem = OnThem({{"Me", 300}, {"Guard", 50}}),
    mine = Raw(true, 900, {{name = "Fireball", amount = 900}}),
    taken = Raw(true, 1100, {{name = "Bite", amount = 400, unit = "Wolf"},
        {name = "Sinister Strike", amount = 700, unit = "Stabby Brood"}})}, "Stabby", "Me")
assert(npc.done.total == 300 and #npc.done.spells == 1 and npc.done.spells[1].name == "Fireball" and npc.done.estimated)
-- You also hit an NPC: spells cast only at it are dropped, the rest scaled to the exact total.
local mixed = addon.MeterFight({onThem = OnThem({{"Me", 600}}),
    mine = Raw(true, 1500, {{id = 116, name = "Frostbolt", amount = 600}, {id = 133, name = "Fireball", amount = 600},
        {id = 6603, name = "Auto Attack", amount = 300}}),
    taken = Raw(false, 0)}, "Stabby", "Me", {at = {[116] = 2}, elsewhere = {[133] = 3, [116] = 1}})
assert(mixed.done.total == 600 and mixed.done.estimated and #mixed.done.spells == 2)
assert(mixed.done.spells[1].name == "Frostbolt" and mixed.done.spells[1].amount == 400)
assert(mixed.done.spells[2].name == "Auto Attack" and mixed.done.spells[2].amount == 200, "Melee is never cast; it stays")
local mixedLines = addon.EncounterParseLines({duration = 10, meter = mixed})
assert(mixedLines[2].tooltip[1]:find("estimated"))
-- Every spell went only to other targets: one bar with the exact total.
local elsewhere = addon.MeterFight({onThem = OnThem({{"Me", 100}}),
    mine = Raw(true, 900, {{id = 133, name = "Fireball", amount = 900}}), taken = Raw(false, 0)},
    "Stabby", "Me", {at = {}, elsewhere = {[133] = 1}})
assert(#elsewhere.done.spells == 1 and elsewhere.done.spells[1].name == "Your attacks" and not elsewhere.done.estimated)
assert(npc.taken.total == 700 and #npc.taken.spells == 1 and npc.taken.spells[1].name == "Sinister Strike")
-- All your damage went to them: your spells are the breakdown.
local solo = addon.MeterFight({onThem = OnThem({{"Me", 1000}}),
    mine = Raw(true, 1000, {{name = "Frostbolt", amount = 700}, {name = "Fire Blast", amount = 300}}),
    taken = Raw(false, 0)}, "Stabby", "Me")
assert(solo.done.total == 1000 and #solo.done.spells == 2 and solo.done.spells[1].name == "Frostbolt")
assert(solo.taken == nil)
-- Your spells name their target: only those on them.
local split = addon.MeterFight({onThem = OnThem({{"Me", 400}}),
    mine = Raw(true, 900, {{name = "Frostbolt", amount = 400, unit = "Stabby"}, {name = "Frostbolt", amount = 500, unit = "Ogre"}}),
    taken = Raw(false, 0)}, "Stabby", "Me")
assert(#split.done.spells == 1 and split.done.spells[1].amount == 400)
-- Only others hit them, and only an NPC hit you: nothing between you two.
local onlyNpc, onlyWhy = addon.MeterFight({onThem = OnThem({{"Guard", 500}}), mine = Raw(false, 0),
    taken = Raw(true, 400, {{name = "Bite", amount = 400, unit = "Wolf"}})}, "Stabby", "Me")
assert(onlyNpc == nil and onlyWhy == "empty", "No fallback to all damage")
local unnamed = addon.MeterFight({onThem = Raw(true, 500, {{name = "Other", amount = 500}}), mine = Raw(false, 0),
    taken = Raw(false, 0)}, "Stabby", "Me")
assert(unnamed.done.total == 500, "Without attacker names, all damage on that player counts")
local nothing, why = addon.MeterFight({onThem = Raw(false, 0), mine = Raw(false, 0), taken = Raw(false, 0)}, "S", "Me")
assert(nothing == nil and why == "empty")
local shared = {done = {total = 700, spells = {{name = "Fireball", amount = 700}}}}
-- Meter data replaces the estimate for that side only.
local metered = {duration = 10, damageDone = 900, events = {{kind = "hitme", amount = 50, t = 1}},
    meter = {done = shared.done}}
local meteredParse = addon.BuildParse(metered)
assert(meteredParse.done.total == 700 and meteredParse.done.dps == 70 and not meteredParse.done.estimated)
assert(meteredParse.done.rows[1].percent == 100)
assert(meteredParse.taken.total == 0 and #meteredParse.taken.rows == 0,
    "Once the meter was read, a side it has nothing for stays empty (no estimate)")
local emptyFight = {duration = 10, damageDone = 80, events = {{kind = "hit", amount = 80, t = 1}}}
addon.ApplyMeter(emptyFight, {})
assert(emptyFight.damageDone == 0 and addon.BuildParse(emptyFight).done.total == 0)
local meteredLines = addon.EncounterParseLines(metered)
assert(meteredLines[2].kind == "bar" and meteredLines[2].tooltip[1]:find("client's damage meter"))


-- Health and power show under the damage, start and end for each side.
local vitalFight = {outcome = "loss", duration = 10, events = {}, damageDone = 0, damageTaken = 0,
    vitals = {
        them = {start = {health = 1520, healthMax = 1520, power = 3000, powerMax = 3000, powerType = "MANA"},
            last = {health = 340, healthMax = 1520, power = 200, powerMax = 3000, powerType = "MANA"}},
        me = {start = {healthMax = 1000, powerType = "RAGE", power = 10, powerMax = 100},
            last = {health = 0, healthMax = 1000, powerType = "RAGE", power = 0, powerMax = 100}},
    }}
local vitalText = Joined(addon.EncounterParseLines(vitalFight))
assert(vitalText:find("Health and power | start  >  end", 1, true))
assert(vitalText:find("Them  Health | 1520 / 1520  >  340 / 1520", 1, true))
assert(vitalText:find("Them  Mana | 3000 / 3000  >  200 / 3000", 1, true))
assert(vitalText:find("You  Health | ? / 1000  >  0 / 1000", 1, true), "Restricted values show as ?")
assert(vitalText:find("You  Rage | 10 / 100  >  0 / 100", 1, true))
vitalFight.vitals = {them = {start = {powerType = "MANA"}, last = {powerType = "MANA"}}}
assert(Joined(addon.EncounterParseLines(vitalFight)):find("Them  not readable", 1, true))
vitalFight.vitals = nil
assert(not Joined(addon.EncounterParseLines(vitalFight)):find("Health and power"), "Older fights show nothing")
print("report tests passed")
