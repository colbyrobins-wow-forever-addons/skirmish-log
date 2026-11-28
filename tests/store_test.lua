local addon = {}
assert(loadfile("ForeverHitList/Store.lua"))("ForeverHitList", addon)

local db = addon.NormalizeDB(nil)
assert(type(db.zones) == "table" and db.alerts == true and db.alertSound == true)

-- Bad saved data is repaired, not trusted.
local repaired = addon.NormalizeDB({zones = {Duskwood = {players = {Bad = "x",
    Good = {wins = -3, losses = "2", encounters = 5}}}, [7] = {}}})
assert(repaired.zones[7] == nil and repaired.zones.Duskwood.players.Bad == nil)
local good = repaired.zones.Duskwood.players.Good
assert(good.wins == 0 and good.losses == 0 and good.name == "Good" and #good.encounters == 0)

assert(addon.PlayerKey("Gank", "Realm") == "Gank-Realm" and addon.PlayerKey("Gank", "") == "Gank")
assert(addon.ZoneName("") == addon.UNKNOWN_ZONE and addon.ZoneName("Elwynn Forest") == "Elwynn Forest")

local rogue = {key = "Stabby", name = "Stabby", class = "Rogue", classFile = "ROGUE", level = 30}
local mage = {key = "Frosty-Other", name = "Frosty", realm = "Other", class = "Mage", classFile = "MAGE", level = 32}
addon.RecordEncounter(db, "Duskwood", rogue, {outcome = "loss", ended = 100})
addon.RecordEncounter(db, "Duskwood", mage, {outcome = "win", ended = 200})
addon.RecordEncounter(db, "Duskwood", rogue, {outcome = "win", ended = 300})
addon.RecordEncounter(db, "Duskwood", {key = "Stabby", name = "Stabby", level = -1}, {outcome = "loss", ended = 50})
addon.RecordEncounter(db, "Westfall", rogue, {outcome = "something", ended = 400})

local stabby = db.zones.Duskwood.players.Stabby
assert(stabby.wins == 1 and stabby.losses == 2 and stabby.draws == 0)
assert(stabby.level == 30, "A hidden ?? level keeps the last known level")
assert(stabby.last == 300, "An older encounter does not move last-fought backwards")
assert(stabby.encounters[1].ended == 50, "Newest saved encounter is first")
assert(db.zones.Westfall.players.Stabby.draws == 1, "Unknown outcomes are draws")
assert(db.zones.Westfall.players.Stabby.encounters[1].outcome == "draw")

-- Most recent encounter on top.
local list = addon.SortedPlayers(db, "Duskwood")
assert(#list == 2 and list[1].key == "Stabby" and list[2].key == "Frosty-Other")
assert(#addon.SortedPlayers(db, "Nowhere") == 0)

local totals = addon.ZoneTotals(db, "Duskwood")
assert(totals.players == 2 and totals.wins == 2 and totals.losses == 2)

-- Only zones with recorded fights, most recent fight first.
db.zones["Empty Zone"] = {players = {}}
db.zones["Zero Fights"] = {players = {Nobody = {name = "Nobody", wins = 0, losses = 0, draws = 0, last = 0,
    encounters = {}}}}
local zones = addon.RecordedZones(db)
assert(#zones == 2 and zones[1].zone == "Westfall" and zones[2].zone == "Duskwood")
assert(zones[1].players == 1 and zones[1].draws == 1 and zones[1].last == 400)
assert(zones[2].players == 2 and zones[2].wins == 2 and zones[2].losses == 2 and zones[2].last == 300)
db.zones["Empty Zone"], db.zones["Zero Fights"] = nil, nil
assert(#addon.RecordedZones({zones = {}}) == 0)

local rival = addon.RivalRecord(db, "Stabby")
assert(rival.wins == 1 and rival.losses == 2 and rival.draws == 1 and rival.last == 400)
assert(addon.RivalRecord(db, "Nobody") == nil)

-- Encounter history is capped per player.
for index = 1, addon.MAX_ENCOUNTERS + 5 do
    addon.RecordEncounter(db, "Ashenvale", mage, {outcome = "win", ended = 1000 + index})
end
local frosty = db.zones.Ashenvale.players["Frosty-Other"]
assert(#frosty.encounters == addon.MAX_ENCOUNTERS and frosty.wins == addon.MAX_ENCOUNTERS + 5)
assert(frosty.encounters[1].ended == 1000 + addon.MAX_ENCOUNTERS + 5)

-- A surname seen later is added to every zone's record of that player.
assert(addon.LearnSurname(db, "Stabby", "Brood"))
assert(db.zones.Duskwood.players.Stabby.surname == "Brood" and db.zones.Westfall.players.Stabby.surname == "Brood")
assert(not addon.LearnSurname(db, "Stabby", "Brood"), "No change the second time")
assert(not addon.LearnSurname(db, "Stabby", "") and not addon.LearnSurname(db, "Nobody", "X"))
addon.RecordEncounter(db, "Duskwood", {key = "Stabby", name = "Stabby"}, {outcome = "win", ended = 500})
assert(db.zones.Duskwood.players.Stabby.surname == "Brood", "A sighting without the surname keeps it")

addon.ClearZone(db, "Duskwood")
assert(db.zones.Duskwood == nil and db.zones.Westfall ~= nil, "Clearing one zone keeps others")
addon.ClearAll(db)
assert(next(db.zones) == nil)


-- Locations and the newest fight to pin, whatever its outcome.
assert(addon.ValidLocation({map = 1431, x = 0.5, y = 0.25}))
assert(not addon.ValidLocation({map = 1431, x = 1.5, y = 0.25}) and not addon.ValidLocation({x = 0.5, y = 0.5}))
assert(not addon.ValidLocation(nil))
local here = {map = 1431, x = 0.5, y = 0.25}
local fights = {encounters = {{outcome = "loss"}, {outcome = "win", where = here}, {outcome = "loss", where = here}}}
local located, newest = addon.LatestLocated(fights)
assert(located == fights.encounters[2] and newest == fights.encounters[1],
    "The newest fight with a location is pinned, a win as well as a loss")
local draw = {encounters = {{outcome = "draw", where = here}}}
assert(addon.LatestLocated(draw) == draw.encounters[1], "A draw can be pinned")
local unlocated, only = addon.LatestLocated({encounters = {{outcome = "win"}}})
assert(unlocated == nil and only ~= nil)
assert(addon.LatestLocated({encounters = {}}) == nil)
print("store tests passed")
