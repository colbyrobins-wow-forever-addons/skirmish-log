-- Live encounters with enemy players and how they end. No client API use.
local _, addon = ...

local Tracker = {}
Tracker.__index = Tracker
addon.Tracker = Tracker

-- Without the combat log, a fight needs a sign that one of you attacked the
-- other. Being in combat near each other, or targeting each other, is not one.
--   They attack you: they cast while targeting you, or you are hit while
--   they target you and no monster is attacking you.
--   You attack them: a harmful spell at them, or a spell of unknown kind or
--   auto-attack on them while they take damage.
function addon.IsEngaged(obs)
    if not (obs.playerInCombat and obs.unitInCombat) then return false end
    if obs.castAtMe or obs.iCastHarmful then return true end
    if obs.targetsMe and obs.hitMe and not obs.monsterOnMe then return true end
    local iAttacked = obs.iCastUnknown or (obs.iTargetThem and obs.autoAttacking)
    return iAttacked and obs.tookDamage and true or false
end

function Tracker.New()
    return setmetatable({active = {}}, Tracker)
end

function Tracker:Count()
    local count = 0
    for _ in pairs(self.active) do count = count + 1 end
    return count
end

function Tracker:Get(key)
    return key and self.active[key]
end

function Tracker:KeyForGUID(guid)
    if not guid then return nil end
    for key, encounter in pairs(self.active) do
        if encounter.enemy.guid == guid then return key end
    end
end

-- Starts or refreshes an encounter. Returns it and whether it is new.
-- `clock` (GetTime) times the fight's timeline; `now` (time) dates it.
function Tracker:Engage(enemy, now, zone, clock)
    local encounter = self.active[enemy.key]
    local isNew = not encounter
    if isNew then
        encounter = {enemy = {}, started = now, zone = zone, clock = clock,
            damageTaken = 0, damageDone = 0, hitsTaken = 0, hitsDone = 0,
            biggestTaken = 0, biggestDone = 0, critsTaken = 0, critsDone = 0,
            spells = {}, mySpells = {}, events = {}, eventsDropped = 0, castAt = {}, castElsewhere = {},
            vitals = {}}
        self.active[enemy.key] = encounter
    end
    addon.UpdateIdentity(encounter.enemy, enemy)
    encounter.enemy.key = enemy.key
    encounter.lastActive = now
    return encounter, isNew
end

function Tracker:Touch(key, now)
    local encounter = self.active[key]
    if encounter then encounter.lastActive = now end
end

-- The encounter most recently active, used when damage has no known source.
function Tracker:Latest()
    local latest
    for _, encounter in pairs(self.active) do
        if not latest or encounter.lastActive > latest.lastActive then latest = encounter end
    end
    return latest
end

addon.MAX_EVENTS = 150

-- Adds a timeline entry, timed in tenths of a second from the fight's start.
local function AddEvent(encounter, event, clock)
    if #encounter.events >= addon.MAX_EVENTS then
        encounter.eventsDropped = encounter.eventsDropped + 1
        return
    end
    if type(clock) == "number" and type(encounter.clock) == "number" then
        event.t = math.floor((clock - encounter.clock) * 10 + 0.5) / 10
    end
    encounter.events[#encounter.events + 1] = event
end

local function Amount(value)
    return type(value) == "number" and value > 0 and value or nil
end

local function Text(value)
    if type(value) == "string" and value ~= "" then return value end
end

-- `detail` is optional: {clock = GetTime(), crit = true, spell = "Name"}.
local function AddHit(encounter, side, amount, detail, kind)
    detail = detail or {}
    encounter["damage" .. side] = encounter["damage" .. side] + amount
    encounter["hits" .. side] = encounter["hits" .. side] + 1
    encounter["biggest" .. side] = math.max(encounter["biggest" .. side], math.floor(amount))
    if detail.crit then encounter["crits" .. side] = encounter["crits" .. side] + 1 end
    AddEvent(encounter, {kind = kind, amount = math.floor(amount), crit = detail.crit and true or nil,
        spell = Text(detail.spell)}, detail.clock)
end

function Tracker:AddDamageTaken(amount, sourceKey, detail)
    amount = Amount(amount)
    if not amount then return end
    local encounter = self.active[sourceKey] or self:Latest()
    if encounter then AddHit(encounter, "Taken", amount, detail, "hitme") end
end

function Tracker:AddDamageDone(key, amount, detail)
    amount = Amount(amount)
    local encounter = self.active[key]
    if amount and encounter then AddHit(encounter, "Done", amount, detail, "hit") end
end

-- A dodge, parry, miss, and so on. With no key, it was an attack on you.
function Tracker:AddAvoid(key, what, clock)
    local encounter = key and self.active[key] or (not key and self:Latest())
    if encounter and Text(what) then
        AddEvent(encounter, {kind = key and "avoid" or "avoidme", what = what}, clock)
    end
end

local function AddSpell(encounter, field, kind, name, clock)
    name = Text(name)
    if not name then return end
    encounter[field][name] = (encounter[field][name] or 0) + 1
    AddEvent(encounter, {kind = kind, spell = name}, clock)
end

function Tracker:AddEnemySpell(key, name, clock)
    local encounter = self.active[key]
    if encounter then AddSpell(encounter, "spells", "cast", name, clock) end
end

-- Your own casts are credited to every fight in progress.
function Tracker:AddMySpell(name, clock)
    for _, encounter in pairs(self.active) do AddSpell(encounter, "mySpells", "mycast", name, clock) end
end

-- Counts each spell you cast by what you were targeting: at this fight's
-- enemy (`castAt`) or at anything else (`castElsewhere`). `targetKey` is the
-- enemy player key of your target, or nil.
function Tracker:AddMyCastTarget(spellID, targetKey)
    if type(spellID) ~= "number" then return end
    for key, encounter in pairs(self.active) do
        local field = key == targetKey and "castAt" or "castElsewhere"
        encounter[field][spellID] = (encounter[field][spellID] or 0) + 1
    end
end

-- Health and power for one side of a fight ("them" or "me"): the first
-- reading is `start`, the newest `last`. A current value missing from the
-- newest reading (restricted) stays unknown rather than showing an older
-- one; maximums and the power type carry over, since they do not change.
local CARRIED = {"healthMax", "powerMax", "powerType"}

local function AddVitals(encounter, side, vitals)
    if type(vitals) ~= "table" then return end
    local saved = encounter.vitals[side]
    if not saved then
        saved = {start = {}}
        encounter.vitals[side] = saved
    end
    local last = {}
    for field, value in pairs(vitals) do
        if saved.start[field] == nil then saved.start[field] = value end
        last[field] = value
    end
    for _, field in ipairs(CARRIED) do
        if last[field] == nil and saved.last then last[field] = saved.last[field] end
    end
    saved.last = last
end

function Tracker:AddVitals(key, side, vitals)
    local encounter = self.active[key]
    if encounter then AddVitals(encounter, side, vitals) end
end

-- Your own health and power, for every fight in progress.
function Tracker:AddMyVitals(vitals)
    for _, encounter in pairs(self.active) do AddVitals(encounter, "me", vitals) end
end

local FIELDS = {"hitsTaken", "hitsDone", "biggestTaken", "biggestDone", "critsTaken", "critsDone"}

local function Result(encounter, outcome, now, myLevel)
    local saved = {
        outcome = outcome,
        started = encounter.started,
        ended = now,
        duration = math.max(0, now - encounter.started),
        damageTaken = math.floor(encounter.damageTaken),
        damageDone = math.floor(encounter.damageDone),
        spells = encounter.spells,
        mySpells = encounter.mySpells,
        castAt = encounter.castAt,
        castElsewhere = encounter.castElsewhere,
        vitals = next(encounter.vitals) and encounter.vitals or nil,
        events = encounter.events,
        eventsDropped = encounter.eventsDropped > 0 and encounter.eventsDropped or nil,
        enemyLevel = encounter.enemy.level,
        myLevel = myLevel,
    }
    for _, field in ipairs(FIELDS) do saved[field] = encounter[field] end
    return {enemy = encounter.enemy, zone = encounter.zone, encounter = saved}
end

function Tracker:Finish(key, outcome, now, myLevel)
    local encounter = self.active[key]
    if not encounter then return nil end
    self.active[key] = nil
    return Result(encounter, outcome, now, myLevel)
end

function Tracker:FinishAll(outcome, now, myLevel)
    local results, keys = {}, {}
    for key in pairs(self.active) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do results[#results + 1] = self:Finish(key, outcome, now, myLevel) end
    return results
end

-- An enemy you were fighting died while you are alive: a win.
function Tracker:EnemyDied(key, now, myLevel)
    return self:Finish(key, "win", now, myLevel)
end

-- You died: every fight in progress is a loss.
function Tracker:PlayerDied(now, myLevel)
    return self:FinishAll("loss", now, myLevel)
end

-- Combat ended with no death seen: a loss if you are dead, else a draw.
function Tracker:CombatEnded(now, playerDead, myLevel)
    return self:FinishAll(playerDead and "loss" or "draw", now, myLevel)
end
