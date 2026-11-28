local addon = {}
assert(loadfile("ForeverHitList/Store.lua"))("ForeverHitList", addon)
assert(loadfile("ForeverHitList/Tracker.lua"))("ForeverHitList", addon)

-- Engagement rule: an attack by one side is required.
local function Engaged(obs)
    obs.playerInCombat = obs.playerInCombat ~= false
    obs.unitInCombat = obs.unitInCombat ~= false
    return addon.IsEngaged(obs)
end
assert(Engaged({castAtMe = true}))
assert(not Engaged({castAtMe = true, playerInCombat = false}))
assert(not Engaged({castAtMe = true, unitInCombat = false}))
-- Regression: both in combat nearby, each fighting monsters, is not a fight.
assert(not Engaged({targetsMe = true}), "Being targeted alone is not a fight")
assert(not Engaged({iTargetThem = true, tookDamage = true}), "Their monster hitting them is not your fight")
assert(not Engaged({targetsMe = true, hitMe = true, monsterOnMe = true}), "A monster's hit is not theirs")
assert(not Engaged({iTargetThem = true, autoAttacking = true}), "Auto-attack with no damage seen")
assert(Engaged({targetsMe = true, hitMe = true}))
assert(Engaged({iCastHarmful = true}))
assert(not Engaged({iCastUnknown = true}))
assert(Engaged({iCastUnknown = true, tookDamage = true}))
assert(Engaged({iTargetThem = true, autoAttacking = true, tookDamage = true}))

local tracker = addon.Tracker.New()
local rogue = {key = "Stabby", name = "Stabby", classFile = "ROGUE", level = 30, guid = "Player-1"}
local warrior = {key = "Smash", name = "Smash", classFile = "WARRIOR", level = -1, guid = "Player-2"}
local encounter, isNew = tracker:Engage(rogue, 10, "Duskwood")
assert(isNew and encounter.started == 10 and encounter.zone == "Duskwood")
local again, againNew = tracker:Engage({key = "Stabby", name = "Stabby", level = 31}, 12, "Elsewhere")
assert(again == encounter and not againNew and encounter.zone == "Duskwood" and encounter.enemy.level == 31)
assert(tracker:KeyForGUID("Player-1") == "Stabby" and tracker:KeyForGUID("x") == nil)

tracker:Engage(warrior, 14, "Duskwood")
assert(tracker:Count() == 2)
assert(tracker:Get("Smash").enemy.level == nil, "Hidden level is not stored")

-- Damage without a source goes to the most recently active fight.
tracker:AddDamageTaken(100)
assert(tracker:Get("Smash").damageTaken == 100)
tracker:Touch("Stabby", 20)
tracker:AddDamageTaken(50)
tracker:AddDamageTaken(25, "Smash")
tracker:AddDamageTaken(-5)
tracker:AddDamageTaken("bad")
assert(tracker:Get("Stabby").damageTaken == 50 and tracker:Get("Smash").damageTaken == 125)
tracker:AddDamageDone("Stabby", 300)
tracker:AddDamageDone("Nobody", 300)
tracker:AddEnemySpell("Stabby", "Sinister Strike")
tracker:AddEnemySpell("Stabby", "Sinister Strike")
tracker:AddEnemySpell("Stabby", "")
tracker:AddMySpell("Frostbolt")
assert(tracker:Get("Stabby").spells["Sinister Strike"] == 2)
assert(tracker:Get("Stabby").mySpells.Frostbolt == 1 and tracker:Get("Smash").mySpells.Frostbolt == 1)

-- An enemy dying is a win for that fight only.
local win = tracker:EnemyDied("Stabby", 40, 32)
assert(win.encounter.outcome == "win" and win.encounter.duration == 30 and win.encounter.damageDone == 300)
assert(win.encounter.enemyLevel == 31 and win.encounter.myLevel == 32 and win.zone == "Duskwood")
assert(tracker:Count() == 1 and tracker:EnemyDied("Stabby", 41) == nil)

-- Dying loses every fight in progress.
tracker:Engage(rogue, 50, "Duskwood")
local losses = tracker:PlayerDied(60)
assert(#losses == 2 and losses[1].encounter.outcome == "loss" and losses[2].encounter.outcome == "loss")
assert(tracker:Count() == 0)

-- Combat ends with nobody dead: a draw; already dead: a loss.
tracker:Engage(rogue, 70, "Duskwood")
local draws = tracker:CombatEnded(80, false)
assert(#draws == 1 and draws[1].encounter.outcome == "draw")
tracker:Engage(rogue, 90, "Duskwood")
assert(tracker:CombatEnded(95, true)[1].encounter.outcome == "loss")
assert(#tracker:CombatEnded(99, false) == 0)

-- Timeline and hit statistics.
local timed = addon.Tracker.New()
timed:Engage(rogue, 100, "Duskwood", 50.0)
timed:AddEnemySpell("Stabby", "Cheap Shot", 50.25)
timed:AddDamageTaken(300, nil, {clock = 50.5, crit = true, spell = "Ambush"})
timed:AddDamageTaken(100, nil, {clock = 51})
timed:AddAvoid(nil, "DODGE", 51.5)
timed:AddMySpell("Frost Nova", 52)
timed:AddDamageDone("Stabby", 450, {clock = 52.3, crit = true})
timed:AddAvoid("Stabby", "PARRY", 53)
timed:AddAvoid("Nobody", "PARRY", 53)
timed:AddDamageTaken(50)
local done = timed:EnemyDied("Stabby", 105, 30).encounter
assert(done.hitsTaken == 3 and done.biggestTaken == 300 and done.critsTaken == 1 and done.damageTaken == 450)
assert(done.hitsDone == 1 and done.biggestDone == 450 and done.critsDone == 1)
local kinds = {}
for _, event in ipairs(done.events) do kinds[#kinds + 1] = event.kind end
assert(table.concat(kinds, ",") == "cast,hitme,hitme,avoidme,mycast,hit,avoid,hitme")
assert(done.events[1].t == 0.3 and done.events[1].spell == "Cheap Shot", "Times round to tenths")
assert(done.events[2].crit == true and done.events[2].spell == "Ambush" and done.events[2].amount == 300)
assert(done.events[3].crit == nil and done.events[8].t == nil, "Hits without a clock have no time")
assert(done.events[4].what == "DODGE" and done.eventsDropped == nil)

-- The timeline is capped; totals keep counting.
local long = addon.Tracker.New()
long:Engage(rogue, 1, "Duskwood", 0)
for index = 1, addon.MAX_EVENTS + 7 do long:AddDamageTaken(10, nil, {clock = index}) end
local capped = long:PlayerDied(9)[1].encounter
assert(#capped.events == addon.MAX_EVENTS and capped.eventsDropped == 7)
assert(capped.hitsTaken == addon.MAX_EVENTS + 7 and capped.damageTaken == (addon.MAX_EVENTS + 7) * 10)

-- Your casts are counted by target, for splitting the meter's damage.
local castTracker = addon.Tracker.New()
castTracker:Engage({key = "A", name = "A"}, 1, "Zone", 1)
castTracker:Engage({key = "B", name = "B"}, 1, "Zone", 1)
castTracker:AddMyCastTarget(116, "A")
castTracker:AddMyCastTarget(116, "A")
castTracker:AddMyCastTarget(133, nil)
castTracker:AddMyCastTarget("x", "A")
local castA = castTracker:Get("A")
assert(castA.castAt[116] == 2 and castA.castElsewhere[133] == 1 and castTracker:Get("B").castElsewhere[116] == 2)
local castResult = castTracker:Finish("A", "win", 5, 30)
assert(castResult.encounter.castAt[116] == 2, "Saved with the fight")


-- Health and power: the first reading is the start, the newest the end;
-- a reading missing a value keeps the earlier one.
local vitalTracker = addon.Tracker.New()
vitalTracker:Engage({key = "A", name = "A"}, 1, "Zone", 1)
vitalTracker:AddVitals("A", "them", {health = 1500, healthMax = 1500, power = 3000, powerMax = 3000})
vitalTracker:AddVitals("A", "them", nil)
vitalTracker:AddVitals("A", "them", {healthMax = 1500})
assert(vitalTracker:Get("A").vitals.them.last.health == nil and vitalTracker:Get("A").vitals.them.last.powerMax == 3000,
    "A restricted current value is unknown, not the older reading; maximums carry over")
vitalTracker:AddVitals("A", "them", {health = 340, healthMax = 1500, power = 200, powerMax = 3000})
vitalTracker:AddMyVitals({health = 900, healthMax = 1000})
vitalTracker:AddMyVitals({health = 0, healthMax = 1000})
vitalTracker:AddVitals("missing", "them", {health = 1})
local vitalResult = vitalTracker:Finish("A", "loss", 5, 30)
local saved = vitalResult.encounter.vitals
assert(saved.them.start.health == 1500 and saved.them.last.health == 340 and saved.them.last.power == 200)
assert(saved.me.start.health == 900 and saved.me.last.health == 0)
local plainTracker = addon.Tracker.New()
plainTracker:Engage({key = "B", name = "B"}, 1, "Zone", 1)
assert(plainTracker:Finish("B", "draw", 2, 30).encounter.vitals == nil, "No readings, nothing saved")
print("tracker tests passed")
