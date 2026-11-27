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

-- Combat data for one fight. `combatLog` tells whether damage is exact.
function addon.EncounterDetailLines(player, encounter, combatLog)
    local lines = {}
    Add(lines, addon.OutcomeText(encounter.outcome) .. " vs " .. player.name,
        date("%Y-%m-%d %H:%M", encounter.ended or 0), "header")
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
