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
function Tracker:Engage(enemy, now, zone)
    local encounter = self.active[enemy.key]
    local isNew = not encounter
    if isNew then
        encounter = {enemy = {}, started = now, zone = zone, damageTaken = 0,
            damageDone = 0, spells = {}, mySpells = {}}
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

local function Amount(value)
    return type(value) == "number" and value > 0 and value or nil
end

function Tracker:AddDamageTaken(amount, sourceKey)
    amount = Amount(amount)
    if not amount then return end
    local encounter = self.active[sourceKey] or self:Latest()
    if encounter then encounter.damageTaken = encounter.damageTaken + amount end
end

function Tracker:AddDamageDone(key, amount)
    amount = Amount(amount)
    local encounter = self.active[key]
    if amount and encounter then encounter.damageDone = encounter.damageDone + amount end
end

local function AddSpell(spells, name)
    if type(name) == "string" and name ~= "" then spells[name] = (spells[name] or 0) + 1 end
end

function Tracker:AddEnemySpell(key, name)
    local encounter = self.active[key]
    if encounter then AddSpell(encounter.spells, name) end
end

-- Your own casts are credited to every fight in progress.
function Tracker:AddMySpell(name)
    for _, encounter in pairs(self.active) do AddSpell(encounter.mySpells, name) end
end

local function Result(encounter, outcome, now, myLevel)
    return {
        enemy = encounter.enemy,
        zone = encounter.zone,
        encounter = {
            outcome = outcome,
            started = encounter.started,
            ended = now,
            duration = math.max(0, now - encounter.started),
            damageTaken = math.floor(encounter.damageTaken),
            damageDone = math.floor(encounter.damageDone),
            spells = encounter.spells,
            mySpells = encounter.mySpells,
            enemyLevel = encounter.enemy.level,
            myLevel = myLevel,
        },
    }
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
