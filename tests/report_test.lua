local addon = {}
date = os.date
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

-- The list: one clickable line per fight, newest first.
local list = addon.EncounterListLines(player)
assert(list[1].kind == "header" and list[1].text:find("1%-1, 2 draws") and list[1].right == "W/L 1.0")
assert(list[3].encounter == fight and list[4].encounter == older and #list == 4)
assert(list[3].text:find("Lost") and list[3].right:find("14s") and list[3].right:find("taken 1.5k"))
assert(list[4].text:find("Won") and list[4].right:find("1m 10s") and list[4].right:find("dealt 2.0k"))
local none = addon.EncounterListLines({name = "X", wins = 0, losses = 0, draws = 0, encounters = {}})
assert(#none == 2 and none[2].text:find("No fights"))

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

print("report tests passed")
