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
                row = {name = spell.name, amount = 0}
                byName[spell.name] = row
                list[#list + 1] = row
            end
            row.amount = row.amount + amount
            sum = sum + amount
        end
    end
    return list, sum
end

-- Turns what was read from the client's meter into the saved form:
-- done = damage on that player (else all your damage), taken = damage on you
-- from that player (else from every source). Returns nil, "empty" if neither.
function addon.MeterFight(raw, enemyName, myName)
    local meter = {}
    if raw.onThem.found then
        local function Mine(spell) return addon.MeterNameMatches(spell.from, myName) end
        local spells = Collapse(raw.onThem.spells, Mine)
        if #spells == 0 then spells = Collapse(raw.onThem.spells) end
        meter.done = {total = raw.onThem.total, spells = spells, source = "them"}
    elseif raw.mine.found then
        meter.done = {total = raw.mine.total, spells = (Collapse(raw.mine.spells)), source = "you"}
    end
    if raw.taken.found then
        local function Theirs(spell) return addon.MeterNameMatches(spell.from, enemyName) end
        local spells, sum = Collapse(raw.taken.spells, Theirs)
        if #spells > 0 then
            meter.taken = {total = sum, spells = spells, source = "them"}
        else
            meter.taken = {total = raw.taken.total, spells = (Collapse(raw.taken.spells)), source = "all"}
        end
    end
    if not (meter.done or meter.taken) then return nil, "empty" end
    return meter
end

local function MeterSide(encounter, data)
    local list = {}
    for _, spell in ipairs(data.spells or {}) do
        list[#list + 1] = {name = spell.name, amount = spell.amount, meter = true}
    end
    local total = math.max(Number(data.total), 0)
    table.sort(list, function(a, b)
        if a.amount ~= b.amount then return a.amount > b.amount end
        return a.name < b.name
    end)
    for _, row in ipairs(list) do row.percent = total > 0 and row.amount / total * 100 or 0 end
    local duration = math.max(1, Number(encounter.duration))
    return {total = total, dps = total / duration, rows = list, estimated = false, source = data.source}
end

-- Uses the client's meter for a side when it was read, else the estimate.
function addon.BuildParse(encounter)
    local meter = type(encounter.meter) == "table" and encounter.meter or {}
    return {
        done = meter.done and MeterSide(encounter, meter.done)
            or BuildSide(encounter, "hit", "mycast", "Auto attack / other", "damageDone"),
        taken = meter.taken and MeterSide(encounter, meter.taken)
            or BuildSide(encounter, "hitme", "cast", "Melee / other", "damageTaken"),
    }
end

local function BarTooltip(row)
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
            text = row.name, kind = "bar", owner = owner,
            right = addon.FormatNumber(row.amount) .. "  " .. string.format("%.1f%%", row.percent),
            fraction = top > 0 and row.amount / top or 0,
            tooltip = BarTooltip(row),
        }
    end
end

-- Damage-meter view of one fight: damage dealt and taken, one bar per spell.
function addon.EncounterParseLines(encounter)
    local lines = {}
    local parse = addon.BuildParse(encounter)
    SideLines(lines, "Damage dealt", parse.done, "mine")
    Spacer(lines)
    SideLines(lines, "Damage taken", parse.taken, "theirs")
    return lines
end
