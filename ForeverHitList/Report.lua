-- Lines for the details panel: a player's fights, and one fight's combat data.
-- Each line is {text, right, kind, encounter}; kind is "header", "text", "dim",
-- or "spacer", and `encounter` makes the line open that fight. No client API use.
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
    local parts = {player.name, addon.FormatLevel(player.level)}
    if player.class then parts[#parts + 1] = player.class end
    return table.concat(parts, "  ")
end

function addon.EncounterListLines(player)
    local lines = {}
    local record = "Record " .. addon.FormatRecord(player.wins, player.losses)
    if player.draws > 0 then record = record .. ", " .. player.draws .. " draws" end
    Add(lines, record, "W/L " .. addon.FormatRatio(player.wins, player.losses), "header")
    if #player.encounters == 0 then
        Add(lines, "No fights saved.", nil, "dim")
        return lines
    end
    Add(lines, "Click a fight to see its combat data.", nil, "dim")
    for _, encounter in ipairs(player.encounters) do
        Add(lines, date("%m/%d %H:%M", encounter.ended or 0) .. "  " .. addon.OutcomeText(encounter.outcome),
            addon.FormatDuration(encounter.duration) .. "   taken " .. addon.FormatNumber(encounter.damageTaken)
                .. "  dealt " .. addon.FormatNumber(encounter.damageDone),
            "text", encounter)
    end
    return lines
end

local function Time(event)
    if type(event.t) ~= "number" then return "" end
    return string.format("%.1fs", event.t)
end

function addon.EventText(event, enemyName)
    local kind = event.kind
    if kind == "cast" then return "|cffff8080" .. enemyName .. "|r casts " .. (event.spell or "?") end
    if kind == "mycast" then return "|cff80ccffYou|r cast " .. (event.spell or "?") end
    local crit = event.crit and " |cffffd100crit|r" or ""
    local source = event.spell and " (" .. event.spell .. ")" or ""
    if kind == "hitme" then
        return "|cff80ccffYou|r take |cffff6666" .. addon.FormatNumber(event.amount) .. "|r" .. crit .. source
    end
    if kind == "hit" then
        return "|cffff8080" .. enemyName .. "|r takes |cff66ff66" .. addon.FormatNumber(event.amount) .. "|r"
            .. crit .. source
    end
    local what = addon.AVOID_TEXT[event.what] or string.lower(tostring(event.what or "avoid"))
    if kind == "avoidme" then return "Attack on |cff80ccffyou|r: " .. what end
    if kind == "avoid" then return "Attack on |cffff8080" .. enemyName .. "|r: " .. what end
    return tostring(kind)
end

local function DamageLines(lines, label, encounter, side)
    local total = Number(encounter["damage" .. side])
    Add(lines, label, addon.FormatNumber(total))
    local hits = encounter["hits" .. side]
    if type(hits) == "number" and hits > 0 then
        Add(lines, "   " .. hits .. " hits, biggest " .. addon.FormatNumber(encounter["biggest" .. side])
            .. ", " .. Number(encounter["crits" .. side]) .. " crits", nil, "dim")
    end
end

local function SpellLines(lines, label, encounter, field)
    Add(lines, label, nil, "header")
    local spells = addon.TopSpells({encounter}, field, 50)
    if #spells == 0 then Add(lines, "   None seen", nil, "dim") end
    for _, spell in ipairs(spells) do Add(lines, "   " .. spell.name, "x" .. spell.count) end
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

function addon.BuildParse(encounter)
    return {
        done = BuildSide(encounter, "hit", "mycast", "Auto attack / other", "damageDone"),
        taken = BuildSide(encounter, "hitme", "cast", "Melee / other", "damageTaken"),
    }
end

local function BarTooltip(row)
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

local function Header(lines, player, encounter)
    Add(lines, addon.OutcomeText(encounter.outcome) .. " vs " .. player.name,
        date("%Y-%m-%d %H:%M", encounter.ended or 0), "header")
end

local function Link(lines, text, mode)
    lines[#lines + 1] = {text = "|cff66ccff> " .. text .. "|r", kind = "text", mode = mode}
end

-- Details-style bars: damage dealt and taken by spell, with DPS.
function addon.EncounterParseLines(player, encounter, combatLog)
    local lines = {}
    local parse = addon.BuildParse(encounter)
    Header(lines, player, encounter)
    Add(lines, addon.FormatDuration(encounter.duration) .. "   you " .. addon.FormatLevel(encounter.myLevel)
        .. " vs " .. addon.FormatLevel(encounter.enemyLevel), nil, "dim")
    Link(lines, "Timeline and casts", "timeline")
    Spacer(lines)
    SideLines(lines, "Damage dealt", parse.done, "mine")
    Spacer(lines)
    SideLines(lines, "Damage taken", parse.taken, "theirs")
    Spacer(lines)
    if parse.done.estimated or parse.taken.estimated then
        Add(lines, "Spells estimated: each hit goes to the cast just before it.", nil, "dim")
    end
    if not combatLog then
        Add(lines, "Totals count every source during the fight.", nil, "dim")
    end
    return lines
end

-- Combat data for one fight. `combatLog` tells whether damage is exact.
function addon.EncounterDetailLines(player, encounter, combatLog)
    local lines = {}
    Header(lines, player, encounter)
    Link(lines, "Damage breakdown", "parse")
    Add(lines, "Length", addon.FormatDuration(encounter.duration))
    Add(lines, "Levels", "you " .. addon.FormatLevel(encounter.myLevel)
        .. ", them " .. addon.FormatLevel(encounter.enemyLevel))
    DamageLines(lines, "Damage taken", encounter, "Taken")
    DamageLines(lines, "Damage dealt", encounter, "Done")
    if not combatLog then
        Add(lines, "   Damage counts every source during the fight.", nil, "dim")
    end
    Spacer(lines)
    SpellLines(lines, "Their spells", encounter, "spells")
    SpellLines(lines, "Your spells", encounter, "mySpells")
    Spacer(lines)
    Add(lines, "Timeline", nil, "header")
    local events = type(encounter.events) == "table" and encounter.events or {}
    if #events == 0 then
        Add(lines, "   Not recorded for this fight.", nil, "dim")
    end
    for _, event in ipairs(events) do
        Add(lines, addon.EventText(event, player.name), Time(event))
    end
    if type(encounter.eventsDropped) == "number" and encounter.eventsDropped > 0 then
        Add(lines, "   " .. encounter.eventsDropped .. " later events not kept.", nil, "dim")
    end
    return lines
end
