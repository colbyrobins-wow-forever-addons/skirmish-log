-- Guarded reads of unit information. Restricted (secret) values and failing
-- calls read as nil, so nothing restricted is compared, saved, or used as a key.
local _, addon = ...

function addon.Readable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

local function Public(value)
    if addon.Readable(value) then return value end
end

function addon.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return nil end
    return Public(a), Public(b), Public(c), Public(d)
end

local Call = addon.Call

function addon.IsTrue(value)
    return addon.Readable(value) and value and true or false
end

local IsTrue = addon.IsTrue

local function Text(value)
    if type(value) == "string" and value ~= "" then return value end
end

-- Forever shows a surname ("Hyperion Brood") that UnitName leaves out. Takes
-- the word right after the player's name in displayed text, or nil.
function addon.SurnameFrom(text, name)
    if type(text) ~= "string" or type(name) ~= "string" or name == "" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local first, last = text:find(name, 1, true)
    if not first then return nil end
    if first > 1 and text:sub(first - 1, first - 1) ~= " " then return nil end
    local surname = text:sub(last + 1):match("^ ([%a\128-\255][%a\128-\255']*)")
    if surname and #surname <= 24 then return surname end
end

-- Where a unit's displayed name can be read, as {label, text} pairs.
function addon.NameSources(unit)
    local sources = {}
    local ok, data = pcall(function()
        return C_TooltipInfo and C_TooltipInfo.GetUnit and C_TooltipInfo.GetUnit(unit)
    end)
    local lines = ok and addon.Readable(data) and type(data) == "table" and data.lines
    local line = addon.Readable(lines) and type(lines) == "table" and lines[1]
    sources[#sources + 1] = {"tooltip data", type(line) == "table" and line.leftText or nil}
    local plateOk, plateText = pcall(function()
        local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
        local frame = plate and plate.UnitFrame
        return frame and frame.name and frame.name:GetText()
    end)
    sources[#sources + 1] = {"nameplate", plateOk and plateText or nil}
    return sources
end

addon.surnames = {}

-- The unit's surname from any readable source; remembered per player key.
function addon.ReadSurname(unit, name, key)
    if key and addon.surnames[key] then return addon.surnames[key] end
    for _, source in ipairs(addon.NameSources(unit)) do
        local text = source[2]
        local surname = addon.Readable(text) and addon.SurnameFrom(text, name)
        if surname then
            if key then addon.surnames[key] = surname end
            return surname
        end
    end
end

-- Units checked for enemy players, besides nameplates.
addon.SCAN_UNITS = {"target", "focus", "mouseover", "softenemy"}
addon.MAX_NAMEPLATES = 40

-- Identity of a hostile player unit, or nil for anything else.
function addon.ReadEnemy(unit)
    if not IsTrue(Call(UnitExists, unit)) or not IsTrue(Call(UnitIsPlayer, unit)) then return nil end
    if not IsTrue(Call(UnitCanAttack, "player", unit)) then return nil end
    local name, realm = Call(UnitName, unit)
    name, realm = Text(name), Text(realm)
    if not name or name == UNKNOWNOBJECT then return nil end
    local className, classFile = Call(UnitClass, unit)
    local level = Call(UnitLevel, unit)
    local key = addon.PlayerKey(name, realm)
    return {
        key = key,
        name = name,
        surname = addon.ReadSurname(unit, name, key),
        realm = realm,
        class = Text(className),
        classFile = Text(classFile),
        race = Text((Call(UnitRace, unit))),
        level = type(level) == "number" and level or nil,
        guid = Text((Call(UnitGUID, unit))),
    }
end

function addon.UnitDead(unit)
    return IsTrue(Call(UnitIsDeadOrGhost, unit))
end

function addon.SameUnit(a, b)
    return IsTrue(Call(UnitIsUnit, a, b))
end

function addon.InCombat(unit)
    return IsTrue(Call(UnitAffectingCombat, unit))
end

function addon.PlayerLevel()
    local level = Call(UnitLevel, "player")
    return type(level) == "number" and level or nil
end

function addon.SpellName(spellID)
    if type(spellID) ~= "number" then return nil end
    if C_Spell and C_Spell.GetSpellName then return Text((Call(C_Spell.GetSpellName, spellID))) end
    return Text((Call(GetSpellInfo, spellID)))
end

-- A spell's icon from its ID or name, or nil.
function addon.SpellIcon(spell)
    if spell == nil then return nil end
    local icon
    if C_Spell and C_Spell.GetSpellTexture then
        icon = Call(C_Spell.GetSpellTexture, spell)
    elseif GetSpellTexture then
        icon = Call(GetSpellTexture, spell)
    end
    if type(icon) == "number" or (type(icon) == "string" and icon ~= "") then return icon end
end

-- True or false when the client says whether a spell is harmful, else nil.
function addon.SpellHarmful(spellID)
    if type(spellID) ~= "number" then return nil end
    local harmful
    if C_Spell and C_Spell.IsSpellHarmful then
        harmful = Call(C_Spell.IsSpellHarmful, spellID)
    elseif IsHarmfulSpell then
        local name = addon.SpellName(spellID)
        harmful = name and Call(IsHarmfulSpell, name)
    end
    if harmful == nil then return nil end
    return harmful and true or false
end

-- A monster (not a player) that is in combat and targeting you.
function addon.MonsterOnMe(unit)
    if not IsTrue(Call(UnitExists, unit)) or IsTrue(Call(UnitIsPlayer, unit)) then return false end
    return IsTrue(Call(UnitCanAttack, "player", unit)) and addon.InCombat(unit)
        and addon.SameUnit(unit .. "target", "player")
end

function addon.ZoneText()
    return Text((Call(GetRealZoneText))) or Text((Call(GetZoneText)))
end

-- Where you are on the map: {map = uiMapID, x, y} with x and y from 0 to 1,
-- or nil where the client hides your position (such as in instances).
function addon.PlayerLocation()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local map = Call(C_Map.GetBestMapForUnit, "player")
    if type(map) ~= "number" then return nil end
    local position = Call(C_Map.GetPlayerMapPosition, map, "player")
    if type(position) ~= "table" then return nil end
    local x, y = Call(position.GetXY, position)
    local where = {map = map, x = x, y = y}
    if not addon.ValidLocation(where) or (x == 0 and y == 0) then return nil end
    where.x = math.floor(x * 10000 + 0.5) / 10000
    where.y = math.floor(y * 10000 + 0.5) / 10000
    return where
end

-- Your faction ("Horde" or "Alliance"), or nil where the client won't say.
function addon.PlayerFaction()
    local faction = Call(UnitFactionGroup, "player")
    return type(faction) == "string" and addon.Readable(faction) and faction or nil
end

-- Sets the client's map pin (shown on the map, minimap, and screen) and
-- returns its chat link. Builds the link itself where the client cannot.
function addon.SetMapPin(where)
    local pinned = false
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local allowed = not C_Map.CanSetUserWaypointOnMap or Call(C_Map.CanSetUserWaypointOnMap, where.map)
        local point = allowed and Call(UiMapPoint.CreateFromCoordinates, where.map, where.x, where.y)
        if point and pcall(C_Map.SetUserWaypoint, point) then
            pinned = true
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
        end
    end
    local link = pinned and C_Map.GetUserWaypointHyperlink and Call(C_Map.GetUserWaypointHyperlink)
    if type(link) ~= "string" or link == "" then link = addon.MapPinLink(where) end
    return link, pinned
end

-- Opens the chat box with `text` in it, or adds it to the chat box already
-- open. Nothing is sent. Returns false where the client has no way to do it.
function addon.PutInChat(text)
    local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
    if type(insert) == "function" then
        local ok, inserted = pcall(insert, text)
        if ok and inserted then return true end
    end
    local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
    return type(open) == "function" and pcall(open, text) or false
end

-- The number of the General channel you are in (usually 1), or nil.
-- GetChannelList returns id, name, disabled for each channel.
function addon.GeneralChannel()
    if type(GetChannelList) ~= "function" then return nil end
    local ok, list = pcall(function() return {GetChannelList()} end)
    if not ok then return nil end
    for index = 1, #list - 1, 3 do
        local id, name = list[index], list[index + 1]
        if addon.Readable(id) and type(id) == "number" and addon.Readable(name) and type(name) == "string"
            and name:match("^General") then
            return id
        end
    end
end

-- Opens the chat box set to General chat with `text` in it, ready for you to
-- press Enter. Nothing is sent. Returns true when the box is on General;
-- otherwise falls back to the plain chat box (see PutInChat) and returns
-- false and "not-joined" (no General channel) or "no-api" (could not set it).
function addon.PutInGeneralChat(text)
    local channel = addon.GeneralChannel()
    local choose = (ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend) or ChatEdit_ChooseBoxForSend
    local activate = (ChatFrameUtil and ChatFrameUtil.ActivateChat) or ChatEdit_ActivateChat
    if channel and type(choose) == "function" and type(activate) == "function" then
        local ok = pcall(function()
            local editBox = choose()
            activate(editBox)
            editBox:SetAttribute("chatType", "CHANNEL")
            editBox:SetAttribute("channelTarget", channel)
            if editBox.UpdateHeader then
                editBox:UpdateHeader()
            elseif ChatEdit_UpdateHeader then
                ChatEdit_UpdateHeader(editBox)
            end
            editBox:SetText(text)
        end)
        if ok then return true end
    end
    addon.PutInChat(text)
    return false, channel and "no-api" or "not-joined"
end

function addon.ClassColor(classFile)
    local colors = CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS
    local color = classFile and colors and colors[classFile]
    if color then return color.r, color.g, color.b end
    return 0.75, 0.75, 0.75
end

-- Client damage meter --------------------------------------------------------
-- The client's own damage meter (C_DamageMeter), which Details reads on
-- clients without a combat log. It keeps one session per fight; its values
-- are restricted during combat and readable a moment after.

local Readable = addon.Readable
local RESTRICTED = {}
local MAX_SESSIONS = 6

local function MeterTypes()
    return Enum and Enum.DamageMeterType
end

function addon.MeterAvailable()
    return type(C_DamageMeter) == "table" and type(MeterTypes()) == "table"
        and type(C_DamageMeter.GetAvailableCombatSessions) == "function"
        and type(C_DamageMeter.GetCombatSessionFromID) == "function"
        and type(C_DamageMeter.GetCombatSessionSourceFromID) == "function"
end

-- The newest session ID the client has, or 0.
function addon.LatestMeterSession()
    if not addon.MeterAvailable() then return 0 end
    local sessions = Call(C_DamageMeter.GetAvailableCombatSessions)
    local latest = 0
    if type(sessions) ~= "table" then return 0 end
    for _, session in ipairs(sessions) do
        local id = type(session) == "table" and session.sessionID
        if Readable(id) and type(id) == "number" and id > latest then latest = id end
    end
    return latest
end

-- Stops the read when any value is still restricted, so it is tried again later.
local function Open(value)
    if value ~= nil and issecretvalue and issecretvalue(value) then error(RESTRICTED, 0) end
    return value
end

local function Sources(sessionID, meterType)
    if meterType == nil then return {} end
    local session = C_DamageMeter.GetCombatSessionFromID(sessionID, meterType)
    local sources = type(session) == "table" and Open(session.combatSources)
    return type(sources) == "table" and sources or {}
end

local function Find(sources, test)
    for _, source in ipairs(sources) do
        if type(source) == "table" and test(source) then return source end
    end
end

local function Spells(sessionID, meterType, source)
    local data = C_DamageMeter.GetCombatSessionSourceFromID(sessionID, meterType,
        Open(source.sourceGUID), Open(source.sourceCreatureID))
    local list = {}
    local spells = type(data) == "table" and Open(data.combatSpells)
    if type(spells) ~= "table" then return list end
    for _, spell in ipairs(spells) do
        local id = Open(spell.spellID)
        if id == 0 then id = nil end
        -- `unit` is the other side of each entry (the attacker on damage
        -- taken); `creatureName` names a pet or guardian, as Details reads them.
        local details = Open(spell.combatSpellDetails)
        details = type(details) == "table" and details or {}
        list[#list + 1] = {
            id = id,
            name = addon.SpellName(id) or (id and ("Spell " .. tostring(id))) or "Other",
            icon = addon.SpellIcon(id),
            amount = Open(spell.totalAmount),
            unit = Text(Open(details.unitName)), -- blank when the meter has no name
            pet = Text(Open(spell.creatureName)),
        }
    end
    return list
end

local function Collect(into, sessionID, meterType, source)
    into.found = true
    local total = Open(source.totalAmount)
    if type(total) == "number" then into.total = into.total + total end
    for _, spell in ipairs(Spells(sessionID, meterType, source)) do into.spells[#into.spells + 1] = spell end
end

local function ReadSession(sessionID, enemy, me, raw)
    local types = MeterTypes()
    local function IsMe(source)
        return Open(source.isLocalPlayer) == true or (me ~= nil and Open(source.sourceGUID) == me)
    end
    local target = Find(Sources(sessionID, types.EnemyDamageTaken), function(source)
        local guid = Open(source.sourceGUID)
        return (enemy.guid ~= nil and guid == enemy.guid) or addon.MeterNameMatches(Open(source.name), enemy.name)
    end)
    if target then Collect(raw.onThem, sessionID, types.EnemyDamageTaken, target) end
    local mine = Find(Sources(sessionID, types.DamageDone), IsMe)
    if mine then Collect(raw.mine, sessionID, types.DamageDone, mine) end
    local hurt = Find(Sources(sessionID, types.DamageTaken), IsMe)
    if hurt then Collect(raw.taken, sessionID, types.DamageTaken, hurt) end
end

-- Reads one fight's damage from sessions `first`..`last`. Returns the meter
-- data, or nil and "restricted" (try again), "empty", "unavailable", or "error".
function addon.ReadMeterFight(first, last, enemy, casts)
    if not addon.MeterAvailable() then return nil, "unavailable" end
    first = math.max(1, first or 1, (last or 0) - MAX_SESSIONS + 1)
    local function Empty() return {found = false, total = 0, spells = {}} end
    local raw = {onThem = Empty(), mine = Empty(), taken = Empty()}
    local me = Call(UnitGUID, "player")
    local ok, problem = pcall(function()
        for id = first, last or 0 do ReadSession(id, enemy, me, raw) end
    end)
    if not ok then return nil, problem == RESTRICTED and "restricted" or "error" end
    return addon.MeterFight(raw, enemy.name, (Call(UnitName, "player")), casts)
end

local function Shown(value)
    if value == nil then return "-" end
    if not Readable(value) then return "<restricted>" end
    return tostring(value)
end

-- Plain-text lines describing what the client's meter holds for one session.
function addon.MeterDescribe(sessionID)
    local lines = {}
    local types = MeterTypes()
    for _, label in ipairs({"DamageDone", "DamageTaken", "EnemyDamageTaken"}) do
        local meterType = types[label]
        local ok, session = pcall(C_DamageMeter.GetCombatSessionFromID, sessionID, meterType)
        local sources = ok and type(session) == "table" and session.combatSources
        if meterType == nil then
            lines[#lines + 1] = label .. ": not on this client"
        elseif type(sources) ~= "table" then
            lines[#lines + 1] = label .. ": no data"
        else
            lines[#lines + 1] = label .. ": " .. #sources .. " sources"
            for index = 1, math.min(5, #sources) do
                local source = sources[index]
                local isMe = Readable(source.isLocalPlayer) and source.isLocalPlayer == true
                lines[#lines + 1] = "   " .. Shown(source.name) .. "  " .. Shown(source.totalAmount)
                    .. (isMe and "  (you)" or "") .. "  " .. Shown(source.classFilename)
                local got, data = pcall(C_DamageMeter.GetCombatSessionSourceFromID, sessionID, meterType,
                    source.sourceGUID, source.sourceCreatureID)
                local spells = got and type(data) == "table" and data.combatSpells
                for spellIndex = 1, math.min(4, type(spells) == "table" and #spells or 0) do
                    local spell = spells[spellIndex]
                    local details = type(spell.combatSpellDetails) == "table" and spell.combatSpellDetails or {}
                    lines[#lines + 1] = "      spell " .. Shown(spell.spellID) .. "  " .. Shown(spell.totalAmount)
                        .. "  unit " .. Shown(details.unitName) .. "  pet " .. Shown(spell.creatureName)
                end
            end
        end
    end
    return lines
end
