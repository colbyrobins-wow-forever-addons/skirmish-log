-- Saved data: encounters with enemy players, grouped by zone. No client API use.
local _, addon = ...

addon.MAX_ENCOUNTERS = 25
addon.UNKNOWN_ZONE = "Unknown zone"

local function Count(value)
    return type(value) == "number" and value >= 0 and math.floor(value) or 0
end

function addon.NormalizeDB(db)
    if type(db) ~= "table" then db = {} end
    if type(db.zones) ~= "table" then db.zones = {} end
    if type(db.window) ~= "table" then db.window = {} end
    if type(db.minimap) ~= "table" then db.minimap = {} end
    if type(db.minimap.angle) ~= "number" then db.minimap.angle = 200 end
    if db.alerts == nil then db.alerts = true end
    if db.alertSound == nil then db.alertSound = true end
    for zone, record in pairs(db.zones) do
        if type(zone) ~= "string" or type(record) ~= "table" then
            db.zones[zone] = nil
        else
            if type(record.players) ~= "table" then record.players = {} end
            for key, player in pairs(record.players) do
                if type(key) ~= "string" or type(player) ~= "table" then
                    record.players[key] = nil
                else
                    player.wins, player.losses, player.draws =
                        Count(player.wins), Count(player.losses), Count(player.draws)
                    if type(player.encounters) ~= "table" then player.encounters = {} end
                    if type(player.name) ~= "string" then player.name = key end
                    if type(player.last) ~= "number" then player.last = 0 end
                end
            end
        end
    end
    db.version = 1
    return db
end

function addon.ZoneName(zone)
    if type(zone) == "string" and zone ~= "" then return zone end
    return addon.UNKNOWN_ZONE
end

function addon.ZoneRecord(db, zone, create)
    zone = addon.ZoneName(zone)
    local record = db.zones[zone]
    if not record and create then
        record = {players = {}}
        db.zones[zone] = record
    end
    return record, zone
end

function addon.PlayerKey(name, realm)
    if type(realm) == "string" and realm ~= "" then return name .. "-" .. realm end
    return name
end

-- First name and, when known, the Forever surname: "Hyperion Brood".
function addon.DisplayName(player)
    if type(player.surname) == "string" and player.surname ~= "" then
        return player.name .. " " .. player.surname
    end
    return player.name
end

-- Copies readable identity fields onto a saved player, keeping older values
-- when the new sighting lacks them (for example, a hidden "??" level).
function addon.UpdateIdentity(player, enemy)
    for _, field in ipairs({"name", "surname", "realm", "class", "classFile", "race", "faction", "guid"}) do
        if type(enemy[field]) == "string" and enemy[field] ~= "" then
            player[field] = enemy[field]
        end
    end
    if type(enemy.level) == "number" and enemy.level > 0 then
        player.level = enemy.level
    end
end

-- Saves a finished encounter. `encounter.outcome` is "win", "loss", or "draw".
function addon.RecordEncounter(db, zone, enemy, encounter)
    local record = addon.ZoneRecord(db, zone, true)
    local player = record.players[enemy.key]
    if not player then
        player = {name = enemy.name, wins = 0, losses = 0, draws = 0, encounters = {}, last = 0}
        record.players[enemy.key] = player
    end
    addon.UpdateIdentity(player, enemy)
    if encounter.outcome == "win" then
        player.wins = player.wins + 1
    elseif encounter.outcome == "loss" then
        player.losses = player.losses + 1
    else
        encounter.outcome = "draw"
        player.draws = player.draws + 1
    end
    player.last = math.max(player.last or 0, encounter.ended or 0)
    table.insert(player.encounters, 1, encounter)
    for index = #player.encounters, addon.MAX_ENCOUNTERS + 1, -1 do
        player.encounters[index] = nil
    end
    return player
end

-- Saves damage read from the client's meter onto a recorded fight.
function addon.ApplyMeter(encounter, meter)
    encounter.meter = meter
    encounter.damageDone = meter.done and meter.done.total or 0
    encounter.damageTaken = meter.taken and meter.taken.total or 0
end

-- Players in a zone, most recent encounter first.
function addon.SortedPlayers(db, zone)
    local list = {}
    local record = addon.ZoneRecord(db, zone)
    if not record then return list end
    for key, player in pairs(record.players) do
        list[#list + 1] = {key = key, player = player}
    end
    table.sort(list, function(a, b)
        if a.player.last ~= b.player.last then return a.player.last > b.player.last end
        return a.key < b.key
    end)
    return list
end

function addon.ZoneTotals(db, zone)
    local totals = {players = 0, wins = 0, losses = 0, draws = 0}
    local record = addon.ZoneRecord(db, zone)
    if not record then return totals end
    for _, player in pairs(record.players) do
        totals.players = totals.players + 1
        totals.wins = totals.wins + player.wins
        totals.losses = totals.losses + player.losses
        totals.draws = totals.draws + player.draws
    end
    return totals
end

-- Zones with at least one recorded fight, most recent fight first, each with
-- {zone, players, wins, losses, draws, last}.
function addon.RecordedZones(db)
    local list = {}
    for zone, record in pairs(db.zones) do
        local entry = {zone = zone, players = 0, wins = 0, losses = 0, draws = 0, last = 0}
        for _, player in pairs(record.players) do
            if player.wins + player.losses + player.draws > 0 then
                entry.players = entry.players + 1
                entry.wins, entry.losses = entry.wins + player.wins, entry.losses + player.losses
                entry.draws = entry.draws + player.draws
                entry.last = math.max(entry.last, player.last)
            end
        end
        if entry.players > 0 then list[#list + 1] = entry end
    end
    table.sort(list, function(a, b)
        if a.last ~= b.last then return a.last > b.last end
        return a.zone < b.zone
    end)
    return list
end

-- Total record against one player across every zone.
function addon.RivalRecord(db, key)
    local found
    for _, record in pairs(db.zones) do
        local player = record.players[key]
        if player then
            found = found or {wins = 0, losses = 0, draws = 0, last = 0}
            found.wins = found.wins + player.wins
            found.losses = found.losses + player.losses
            found.draws = found.draws + player.draws
            if player.last >= found.last then found.last, found.player = player.last, player end
        end
    end
    return found
end

-- Adds a surname seen later to every saved record of that player.
-- Returns true when anything changed.
function addon.LearnSurname(db, key, surname)
    if type(surname) ~= "string" or surname == "" then return false end
    local changed = false
    for _, record in pairs(db.zones) do
        local player = record.players[key]
        if player and player.surname ~= surname then
            player.surname, changed = surname, true
        end
    end
    return changed
end

function addon.ClearZone(db, zone)
    db.zones[addon.ZoneName(zone)] = nil
end

function addon.ClearAll(db)
    db.zones = {}
end

-- A saved fight's location is {map = uiMapID, x = 0-1, y = 0-1}, or absent.
function addon.ValidLocation(where)
    return type(where) == "table" and type(where.map) == "number" and where.map > 0
        and type(where.x) == "number" and type(where.y) == "number"
        and where.x >= 0 and where.x <= 1 and where.y >= 0 and where.y <= 1
end

-- The newest fight with a player that has a saved location (any outcome),
-- and their newest fight.
function addon.LatestLocated(player)
    local encounters = player.encounters or {}
    for _, encounter in ipairs(encounters) do
        if addon.ValidLocation(encounter.where) then return encounter, encounters[1] end
    end
    return nil, encounters[1]
end
