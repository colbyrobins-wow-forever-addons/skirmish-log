-- Lines for the fight window: a player's fights, and one fight's damage bars.
-- Each line is {text, right, kind, encounter}; kind is "header", "text", "dim",
-- "spacer", or "bar", and `encounter` makes the line open that fight. No client API use.
local _, addon = ...

addon.AVOID_TEXT = {
    DODGE = "dodge", PARRY = "parry", MISS = "miss", BLOCK = "block", RESIST = "resist",
    ABSORB = "absorb", IMMUNE = "immune", EVADE = "evade", DEFLECT = "deflect", REFLECT = "reflect",
}

local function Add(lines, text, right, kind, encounter)
    lines[#lines + 1] = {text = text or "", right = right, kind = kind or "text", encounter = encounter}
end

local function Spacer(lines)
    Add(lines, "", nil, "spacer")
end

local function Number(value)
    return type(value) == "number" and value or 0
end

function addon.PlayerTitle(player)
    local parts = {addon.DisplayName(player), addon.FormatLevel(player.level)}
    if player.class then parts[#parts + 1] = player.class end
    return table.concat(parts, "  ")
end

function addon.RecordText(player)
    local record = "Record " .. addon.FormatRecord(player.wins, player.losses)
    if player.draws > 0 then record = record .. ", " .. player.draws .. " draws" end
    return record .. "   W/L " .. addon.FormatRatio(player.wins, player.losses)
end

-- The fight window's left pane: one clickable line per fight, newest first.
function addon.FightLines(player, selected)
    local lines = {}
    if #player.encounters == 0 then
        Add(lines, "No fights saved.", nil, "dim")
        return lines
    end
    for _, encounter in ipairs(player.encounters) do
        Add(lines, date("%m/%d %H:%M", encounter.ended or 0) .. "  " .. addon.OutcomeText(encounter.outcome),
            addon.FormatDuration(encounter.duration), "text", encounter)
        lines[#lines].selected = encounter == selected
        if addon.ValidLocation(encounter.where) then
            lines[#lines].tooltip = {"Right-click to share a map pin of where this fight was ("
                .. addon.FormatCoords(encounter.where.x, encounter.where.y) .. ")."}
        end
    end
    return lines
end

-- Damage breakdown ("parse") --------------------------------------------------

-- Without the combat log a hit carries no spell, so it is credited to that
-- side's cast from up to MATCH_BEFORE seconds earlier (spells in flight) or
-- MATCH_AFTER seconds later (same-frame events can arrive in either order).
addon.MATCH_BEFORE = 1.0
addon.MATCH_AFTER = 0.2

local function MatchCast(casts, t)
    local best
    for _, cast in ipairs(casts) do
        if cast.t >= t - addon.MATCH_BEFORE and cast.t <= t + addon.MATCH_AFTER then
            if not best or math.abs(cast.t - t) < math.abs(best.t - t) then best = cast end
        end
    end
    return best and best.spell
end

local function BuildSide(encounter, hitKind, castKind, fallback, totalField)
    local events = type(encounter.events) == "table" and encounter.events or {}
    local casts = {}
    for _, event in ipairs(events) do
        if event.kind == castKind and type(event.t) == "number" and event.spell then casts[#casts + 1] = event end
    end
    local buckets, list, sum, estimated = {}, {}, 0, false
    local function Bucket(name)
        local bucket = buckets[name]
        if not bucket then
            bucket = {name = name, amount = 0, hits = 0, crits = 0, biggest = 0}
            buckets[name] = bucket
            list[#list + 1] = bucket
        end
        return bucket
    end
    for _, event in ipairs(events) do
        if event.kind == hitKind and type(event.amount) == "number" then
            local name = event.spell
            if not name then
                estimated = true
                name = type(event.t) == "number" and MatchCast(casts, event.t) or fallback
            end
            local bucket = Bucket(name)
            bucket.amount = bucket.amount + event.amount
            bucket.hits = bucket.hits + 1
            if event.crit then bucket.crits = bucket.crits + 1 end
            bucket.biggest = math.max(bucket.biggest, event.amount)
            sum = sum + event.amount
        end
    end
    local total = math.max(Number(encounter[totalField]), sum)
    if total > sum then
        local rest = Bucket(#events == 0 and "No breakdown saved" or "Beyond timeline limit")
        rest.amount, rest.hits, rest.untracked = total - sum, nil, true
    end
    table.sort(list, function(a, b)
        if a.amount ~= b.amount then return a.amount > b.amount end
        return a.name < b.name
    end)
    for _, bucket in ipairs(list) do bucket.percent = total > 0 and bucket.amount / total * 100 or 0 end
    local duration = math.max(1, Number(encounter.duration))
    return {total = total, dps = total / duration, rows = list, estimated = estimated}
end

-- Client damage meter ------------------------------------------------------

-- Whether a name from the meter ("Stabby", "Stabby Brood", "Stabby-Realm")
-- is the player named `name`.
function addon.MeterNameMatches(text, name)
    if type(text) ~= "string" or type(name) ~= "string" or name == "" then return false end
    if text:sub(1, #name) ~= name then return false end
    local after = text:sub(#name + 1, #name + 1)
    return after == "" or after == " " or after == "-"
end

local function Collapse(spells, keep)
    local byName, list, sum = {}, {}, 0
    for _, spell in ipairs(spells) do
        local amount = type(spell.amount) == "number" and spell.amount or 0
        if amount > 0 and (keep == nil or keep(spell)) then
            local row = byName[spell.name]
            if not row then
                row = {name = spell.name, amount = 0, icon = spell.icon, id = spell.id}
                byName[spell.name] = row
                list[#list + 1] = row
            end
            row.amount = row.amount + amount
            sum = sum + amount
        end
    end
    return list, sum
end

-- Turns what was read from the client's meter into the saved form, keeping
-- only damage between you and that player. Damage to or from anyone else
-- is left out. Returns nil, "empty" if neither side was found.
--
-- The meter splits the enemy's damage taken by attacker, not by spell
-- (`unit` names the attacker), so your total on them comes from there. Your
-- own damage-done spells give the breakdown when they can be tied to them:
-- spells whose `unit` is that player, or all of them when your whole damage
-- that fight matches your damage on them. Otherwise (you also hit something
-- else) your spells minus those you cast only at other targets, scaled to
-- your exact total on them; or one "Your attacks" bar if none are left.
-- Damage taken keeps your damage-taken spells whose attacker is that player.
local TOLERANCE = 0.02

local function NameIs(name)
    return function(spell) return addon.MeterNameMatches(spell.unit, name) end
end

local function AnyUnit(spells)
    for _, spell in ipairs(spells) do
        if spell.unit ~= nil then return true end
    end
    return false
end

-- Your spells this fight without those cast only at other targets (spells
-- never cast, such as melee and procs, stay), scaled to add up to `total`.
local function ScaledSplit(spells, casts, total)
    local at = casts and casts.at or {}
    local elsewhere = casts and casts.elsewhere or {}
    local function Kept(spell)
        return not (spell.id and (elsewhere[spell.id] or 0) > 0 and (at[spell.id] or 0) == 0)
    end
    local kept, sum = Collapse(spells, Kept)
    if sum <= 0 then return {} end
    local scaled, given = {}, 0
    for index, spell in ipairs(kept) do
        local amount = index == #kept and math.max(0, total - given) or math.floor(spell.amount * total / sum + 0.5)
        given = given + amount
        scaled[#scaled + 1] = {name = spell.name, icon = spell.icon, amount = amount}
    end
    return scaled
end

local function DoneSide(raw, enemyName, myName, casts)
    if not raw.onThem.found then return nil end
    local total = raw.onThem.total
    if AnyUnit(raw.onThem.spells) then
        local _, sum = Collapse(raw.onThem.spells, NameIs(myName))
        total = sum
    end
    if total <= 0 then return nil end
    local spells = Collapse(raw.mine.spells, NameIs(enemyName))
    if #spells == 0 and raw.mine.found
        and math.abs(raw.mine.total - total) <= math.max(1, total * TOLERANCE) then
        spells = Collapse(raw.mine.spells)
    end
    local estimated = false
    if #spells == 0 and raw.mine.found then
        spells, estimated = ScaledSplit(raw.mine.spells, casts, total), true
    end
    if #spells == 0 then spells, estimated = {{name = "Your attacks", amount = total}}, false end
    return {total = total, spells = spells, estimated = estimated or nil}
end

function addon.MeterFight(raw, enemyName, myName, casts)
    local meter = {done = DoneSide(raw, enemyName, myName, casts)}
    local taken, takenSum = Collapse(raw.taken.spells, NameIs(enemyName))
    if #taken > 0 then meter.taken = {total = takenSum, spells = taken} end
    if not (meter.done or meter.taken) then return nil, "empty" end
    return meter
end

local function MeterSide(encounter, data)
    local list = {}
    for _, spell in ipairs(data.spells or {}) do
        list[#list + 1] = {name = spell.name, amount = spell.amount, icon = spell.icon, meter = true,
            split = data.estimated}
    end
    local total = math.max(Number(data.total), 0)
    table.sort(list, function(a, b)
        if a.amount ~= b.amount then return a.amount > b.amount end
        return a.name < b.name
    end)
    for _, row in ipairs(list) do row.percent = total > 0 and row.amount / total * 100 or 0 end
    local duration = math.max(1, Number(encounter.duration))
    return {total = total, dps = total / duration, rows = list, estimated = false}
end

-- Once the client's meter was read, only its damage between you and that
-- player is shown (a side it has nothing for is empty). Fights without meter
-- data use the estimate from the hits the addon saw.
function addon.BuildParse(encounter)
    local meter = encounter.meter
    if type(meter) == "table" then
        return {done = MeterSide(encounter, meter.done or {}), taken = MeterSide(encounter, meter.taken or {})}
    end
    return {
        done = BuildSide(encounter, "hit", "mycast", "Auto attack / other", "damageDone"),
        taken = BuildSide(encounter, "hitme", "cast", "Melee / other", "damageTaken"),
    }
end

local function BarTooltip(row)
    if row.split then
        return {"Total from the client's damage meter. You also hit other targets, so the split"
            .. " between spells is estimated from your spells this fight."}
    end
    if row.meter then return {"From the client's damage meter."} end
    if row.untracked then return {"Damage counted in the total but not in the saved timeline."} end
    local tooltip = {row.hits .. " hits, " .. row.crits .. " crits ("
        .. math.floor(row.crits / row.hits * 100 + 0.5) .. "%)"}
    tooltip[2] = "Average " .. addon.FormatNumber(row.amount / row.hits)
        .. ", biggest " .. addon.FormatNumber(row.biggest)
    return tooltip
end

local function SideLines(lines, label, side, owner)
    Add(lines, label, addon.FormatNumber(side.total) .. "  (" .. addon.FormatNumber(side.dps) .. " DPS)", "header")
    if #side.rows == 0 then
        Add(lines, "   No damage recorded", nil, "dim")
        return
    end
    local top = side.rows[1].amount
    for _, row in ipairs(side.rows) do
        lines[#lines + 1] = {
            text = row.name, kind = "bar", owner = owner, icon = row.icon,
            right = addon.FormatNumber(row.amount) .. "  " .. string.format("%.1f%%", row.percent),
            fraction = top > 0 and row.amount / top or 0,
            tooltip = BarTooltip(row),
        }
    end
end

-- "340 / 1520", with "?" for a value the client kept restricted.
local function Amounts(current, maximum)
    if current == nil and maximum == nil then return nil end
    local function Shown(value) return type(value) == "number" and tostring(value) or "?" end
    return Shown(current) .. " / " .. Shown(maximum)
end

-- "1520 / 1520  >  340 / 1520": at the start of the fight and at the end.
function addon.VitalsChange(side, field, maxField)
    local start = Amounts(side.start[field], side.start[maxField])
    local last = Amounts(side.last[field], side.last[maxField])
    if not (start or last) then return nil end
    return (start or "?") .. "  >  " .. (last or "?")
end

local POWER_NAMES = {MANA = "Mana", RAGE = "Rage", ENERGY = "Energy", FOCUS = "Focus", RUNIC_POWER = "Runic power"}

local function PowerName(side)
    local token = side.last.powerType or side.start.powerType
    return POWER_NAMES[token] or (token and (token:sub(1, 1) .. token:sub(2):lower():gsub("_", " "))) or "Power"
end

-- Health and mana (or other power) for each side, at the start and end.
local function VitalsLines(lines, vitals)
    if type(vitals) ~= "table" or not (vitals.them or vitals.me) then return end
    Spacer(lines)
    Add(lines, "Health and power", "start  >  end", "header")
    for _, entry in ipairs({{"Them", vitals.them}, {"You", vitals.me}}) do
        local who, side = entry[1], entry[2]
        if side then
            local health = addon.VitalsChange(side, "health", "healthMax")
            local power = addon.VitalsChange(side, "power", "powerMax")
            if health then Add(lines, who .. "  Health", health) end
            if power then Add(lines, who .. "  " .. PowerName(side), power) end
            if not (health or power) then Add(lines, who .. "  not readable", nil, "dim") end
        end
    end
end

-- Damage-meter view of one fight: damage dealt and taken, one bar per spell,
-- then both sides' health and power.
function addon.EncounterParseLines(encounter)
    local lines = {}
    local parse = addon.BuildParse(encounter)
    SideLines(lines, "Damage dealt", parse.done, "mine")
    Spacer(lines)
    SideLines(lines, "Damage taken", parse.taken, "theirs")
    VitalsLines(lines, encounter.vitals)
    return lines
end
