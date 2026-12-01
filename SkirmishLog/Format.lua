-- Text for the window and tooltips. No client API use.
local _, addon = ...

function addon.FormatAgo(seconds)
    if type(seconds) ~= "number" or seconds < 0 then return "?" end
    if seconds < 60 then return "now" end
    if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
    if seconds < 86400 then return math.floor(seconds / 3600) .. "h" end
    return math.floor(seconds / 86400) .. "d"
end

function addon.FormatDuration(seconds)
    seconds = math.floor(type(seconds) == "number" and seconds > 0 and seconds or 0)
    if seconds < 60 then return seconds .. "s" end
    return string.format("%dm %02ds", math.floor(seconds / 60), seconds % 60)
end

function addon.FormatNumber(value)
    value = type(value) == "number" and value or 0
    if value >= 1000000 then return string.format("%.1fm", value / 1000000) end
    if value >= 10000 then return string.format("%.0fk", value / 1000) end
    if value >= 1000 then return string.format("%.1fk", value / 1000) end
    return tostring(math.floor(value))
end

function addon.FormatLevel(level)
    if type(level) == "number" and level > 0 then return tostring(level) end
    return "??"
end

-- Wins divided by losses; with no losses it equals the win count.
function addon.FormatRatio(wins, losses)
    wins, losses = wins or 0, losses or 0
    if wins == 0 and losses == 0 then return "-" end
    return string.format("%.1f", wins / math.max(losses, 1))
end

function addon.FormatRecord(wins, losses)
    return (wins or 0) .. "-" .. (losses or 0)
end

-- Red when they beat you more often, green when you win more.
function addon.RecordColor(wins, losses)
    wins, losses = wins or 0, losses or 0
    if losses > wins then return 1, 0.3, 0.3 end
    if wins > losses then return 0.3, 1, 0.3 end
    return 0.85, 0.85, 0.85
end

addon.OUTCOME_TEXT = {win = "Won", loss = "Lost", draw = "Draw"}
addon.OUTCOME_COLOR = {win = "ff4dff4d", loss = "ffff4d4d", draw = "ffcccccc"}

function addon.OutcomeText(outcome)
    local text = addon.OUTCOME_TEXT[outcome] or addon.OUTCOME_TEXT.draw
    return "|c" .. (addon.OUTCOME_COLOR[outcome] or addon.OUTCOME_COLOR.draw) .. text .. "|r"
end

-- Most-cast spells from a list of encounters, as {name, count}, highest first.
function addon.TopSpells(encounters, field, limit)
    local totals = {}
    for _, encounter in ipairs(encounters or {}) do
        for name, count in pairs(encounter[field] or {}) do
            if type(name) == "string" and type(count) == "number" then
                totals[name] = (totals[name] or 0) + count
            end
        end
    end
    local list = {}
    for name, count in pairs(totals) do list[#list + 1] = {name = name, count = count} end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    for index = #list, (limit or 5) + 1, -1 do list[index] = nil end
    return list
end

function addon.FormatSpells(list)
    local parts = {}
    for _, spell in ipairs(list) do parts[#parts + 1] = spell.name .. " x" .. spell.count end
    return table.concat(parts, ", ")
end

function addon.EncounterSummary(encounter)
    return addon.OutcomeText(encounter.outcome) .. "  "
        .. addon.FormatDuration(encounter.duration)
        .. "  taken " .. addon.FormatNumber(encounter.damageTaken)
        .. "  dealt " .. addon.FormatNumber(encounter.damageDone)
end

-- Map coordinates (0-1) as the map shows them: "45.2, 67.8".
function addon.FormatCoords(x, y)
    return string.format("%.1f, %.1f", (x or 0) * 100, (y or 0) * 100)
end

-- A chat link to a spot on the world map, the same as the client's map pin
-- link: clicking it opens the map there and lets the reader set the pin.
function addon.MapPinLink(where)
    return string.format("|cffffff00|Hworldmap:%d:%d:%d|h[|A:Waypoint-MapPin-ChatIcon:13:13:0:0|a Map Pin Location]|h|r",
        where.map, math.floor(where.x * 10000 + 0.5), math.floor(where.y * 10000 + 0.5))
end

-- What goes in the chat box with the pin, ready to send or edit:
-- "<pin> Horde Stabby Rogue (31)." Faction, class, and level are left out
-- when unknown. The faction is the player's own, saved when seen, or else the
-- opposite of yours (`myFaction`), the only side you can fight in the world.
local FACTION_LABEL = {Horde = "Horde", Alliance = "Ally"}
local OTHER_FACTION = {Horde = "Alliance", Alliance = "Horde"}

function addon.PinShareText(link, player, myFaction)
    local who = addon.DisplayName and addon.DisplayName(player) or player.name
    local faction = FACTION_LABEL[player.faction] or FACTION_LABEL[OTHER_FACTION[myFaction]]
    if faction then who = faction .. " " .. who end
    local class = player.class and (" " .. player.class) or ""
    local level = type(player.level) == "number" and player.level > 0 and (" (" .. player.level .. ")") or ""
    return link .. " " .. who .. class .. level .. "."
end
