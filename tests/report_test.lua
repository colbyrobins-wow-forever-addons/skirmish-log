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
local namedText = Joined(addon.EncounterDetailLines(named, fight, false))
assert(namedText:find("Lost|r vs Stabby Brood", 1, true) and namedText:find("Stabby Brood|r casts Cheap Shot", 1, true))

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

-- One fight's combat data.
local detail = Joined(addon.EncounterDetailLines(player, fight, false))
assert(detail:find("Lost|r vs Stabby"))
assert(detail:find("Length | 14s") and detail:find("Levels | you 30, them 32"))
assert(detail:find("Damage taken | 1.5k") and detail:find("6 hits, biggest 410, 2 crits"))
assert(detail:find("Damage dealt | 640") and detail:find("3 hits, biggest 300, 0 crits"))
assert(detail:find("every source"), "Without a combat log the damage note is shown")
assert(detail:find("Sinister Strike | x3") and detail:find("Kick | x1") and detail:find("Frostbolt | x2"))
assert(detail:find("casts Cheap Shot | 0.0s") and detail:find("take |cffff6666410|r |cffffd100crit"))
assert(detail:find("Attack on |cff80ccffyou|r: dodge | 1.2s") and detail:find(": parry | 3.0s"))
assert(detail:find("takes |cff66ff66300") and detail:find("You|r cast Frostbolt | 2.0s"))
assert(detail:find("4 later events not kept"))
assert(not Joined(addon.EncounterDetailLines(player, fight, true)):find("every source"))

-- Fights saved before details existed still show their totals.
local old = Joined(addon.EncounterDetailLines(player, older, false))
assert(old:find("Won|r vs Stabby") and old:find("Damage dealt | 2.0k") and not old:find("hits, biggest"))
assert(old:find("Levels | you ??, them ??", 1, true) and old:find("Not recorded for this fight"))
assert(select(2, old:gsub("None seen", "")) == 2)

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

local parseLines = addon.EncounterParseLines(player, parseFight, false)
local parseText = Joined(parseLines)
assert(parseText:find("Damage dealt | 1.0k  %(100 DPS%)") and parseText:find("Damage taken | 900  %(90 DPS%)"))
assert(parseText:find("Spells estimated") and parseText:find("every source"))
local frost, link
for _, line in ipairs(parseLines) do
    if line.text == "Frostbolt" then frost = line end
    if line.mode then link = line end
end
assert(frost.kind == "bar" and frost.owner == "mine" and frost.fraction == 1 and frost.right == "400  40.0%")
assert(frost.tooltip[1] == "1 hits, 1 crits (100%)" and frost.tooltip[2] == "Average 400, biggest 400")
assert(link.mode == "timeline")
local blast
for _, line in ipairs(parseLines) do if line.text == "Fire Blast" then blast = line end end
assert(blast.fraction == 0.5)
local strike
for _, line in ipairs(parseLines) do if line.text == "Sinister Strike" then strike = line end end
assert(strike.owner == "theirs")
local timelineLink
for _, line in ipairs(addon.EncounterDetailLines(player, fight, false)) do
    if line.mode then timelineLink = line end
end
assert(timelineLink.mode == "parse", "The timeline links back to the breakdown")

print("report tests passed")
