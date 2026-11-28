-- Events: finds enemy players you fight, records how each fight ends.
local addonName, addon = ...

local SCAN_INTERVAL = 0.5
local FINISH_DELAY = 2
local DAMAGE_WINDOW = 4
local HIT_WINDOW = 2
local CAST_WINDOW = 4
local ALERT_INTERVAL = 300
local MAX_CAST_MEMORY = 200
local METER_RETRY = 1
local METER_WAIT = 60

local frame = CreateFrame("Frame")
local tracker = addon.Tracker.New()
addon.tracker = tracker
addon.seen = {}
addon.combatLog = false

local db
local inCombat = false
local finishIn
local sinceScan = 0
local damaged, alerted = {}, {}
local casts, castCount = {}, 0
local myCasts = {} -- enemy key -> {at = time, harmful = true/false/nil}
local lastHitMe
local monsterOnMe = false
local autoAttacking = false
local meterFrom = {} -- enemy key -> client meter session when the fight started
local pendingMeter = {} -- saved fights waiting for the client's meter
local sinceMeter = 0
local StartUpdates -- defined below

local Call, Readable = addon.Call, addon.Readable

local function Message(text)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555Skirmish Log|r: " .. text)
    end
end
addon.Message = Message

local function Refresh()
    if addon.RefreshUI then addon.RefreshUI() end
end

-- Queues a saved fight to read its damage from the client's meter, which
-- stays restricted until combat is over.
local function QueueMeter(result)
    local from = meterFrom[result.enemy.key]
    meterFrom[result.enemy.key] = nil
    if not (from and addon.MeterAvailable()) then return end
    local to = math.max(addon.LatestMeterSession(), from)
    pendingMeter[#pendingMeter + 1] = {encounter = result.encounter, enemy = result.enemy,
        from = from, to = to, giveUpAt = GetTime() + METER_WAIT}
    StartUpdates()
end

-- Each fight keeps where it ended; a loss is saved where you died.
local function Save(results)
    local where = #results > 0 and addon.PlayerLocation() or nil
    for _, result in ipairs(results) do
        result.encounter.where = where
        addon.RecordEncounter(db, result.zone, result.enemy, result.encounter)
        QueueMeter(result)
    end
    if #results > 0 then Refresh() end
end

function addon.ReadPendingMeter()
    local changed = false
    for index = #pendingMeter, 1, -1 do
        local pending = pendingMeter[index]
        local meter, problem = addon.ReadMeterFight(pending.from, pending.to, pending.enemy,
            {at = pending.encounter.castAt, elsewhere = pending.encounter.castElsewhere})
        if meter then
            addon.ApplyMeter(pending.encounter, meter)
            changed = true
            table.remove(pendingMeter, index)
        elseif problem == "empty" and GetTime() >= pending.giveUpAt then
            -- The meter was readable but had no damage between you and them.
            addon.ApplyMeter(pending.encounter, {})
            changed = true
            table.remove(pendingMeter, index)
        elseif problem == "unavailable" or problem == "error" or GetTime() >= pending.giveUpAt then
            table.remove(pendingMeter, index)
        end
    end
    if changed then Refresh() end
end

local function ForEachUnit(callback)
    for _, unit in ipairs(addon.SCAN_UNITS) do callback(unit) end
    for index = 1, addon.MAX_NAMEPLATES do callback("nameplate" .. index) end
end

local function OnUpdate(_, elapsed)
    sinceScan = sinceScan + elapsed
    if sinceScan >= SCAN_INTERVAL then
        sinceScan = 0
        addon.Scan()
    end
    if finishIn then
        finishIn = finishIn - elapsed
        if finishIn <= 0 then
            finishIn = nil
            addon.FinishCombat()
        end
    end
    if #pendingMeter > 0 and not inCombat then
        sinceMeter = sinceMeter + elapsed
        if sinceMeter >= METER_RETRY then
            sinceMeter = 0
            addon.ReadPendingMeter()
        end
    end
    if not (inCombat or finishIn or tracker:Count() > 0 or #pendingMeter > 0) then
        frame:SetScript("OnUpdate", nil)
    end
end

function StartUpdates()
    sinceScan = 0
    frame:SetScript("OnUpdate", OnUpdate)
end

-- Warns once in a while about a player who has beaten you before.
local function AlertRival(enemy)
    if not db.alerts then return end
    local now = time()
    if alerted[enemy.key] and now - alerted[enemy.key] < ALERT_INTERVAL then return end
    local rival = addon.RivalRecord(db, enemy.key)
    if not rival or rival.losses == 0 then return end
    alerted[enemy.key] = now
    local player = rival.player
    Message(string.format("|cffff4d4dWatch out:|r %s (level %s %s) has beaten you %d %s. Record %s, W/L %s.",
        addon.DisplayName({name = enemy.name, surname = enemy.surname or player.surname}),
        addon.FormatLevel(enemy.level or player.level), enemy.class or player.class or "",
        rival.losses, rival.losses == 1 and "time" or "times",
        addon.FormatRecord(rival.wins, rival.losses), addon.FormatRatio(rival.wins, rival.losses)))
    if db.alertSound and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
end

local function Recent(at, now, window)
    return at ~= nil and now - at <= window
end

-- Looks at one enemy player unit: ends a fight if they died, starts one if engaged.
local function Observe(unit, enemy, now, castAtMe)
    addon.seen[enemy.key] = now
    local active = tracker:Get(enemy.key)
    if active then
        tracker:AddVitals(enemy.key, "them", addon.ReadVitals(unit))
        if addon.UnitDead(unit) then
            if not addon.UnitDead("player") then
                Save({tracker:EnemyDied(enemy.key, now, addon.PlayerLevel())})
            end
        else
            addon.UpdateIdentity(active.enemy, enemy)
            if addon.SameUnit(unit .. "target", "player") then tracker:Touch(enemy.key, now) end
        end
        return
    end
    if addon.UnitDead(unit) then return end
    local myCast = myCasts[enemy.key]
    local castRecent = myCast and Recent(myCast.at, now, CAST_WINDOW)
    local engaged = addon.IsEngaged({
        playerInCombat = inCombat or addon.InCombat("player"),
        unitInCombat = addon.InCombat(unit),
        castAtMe = castAtMe,
        targetsMe = addon.SameUnit(unit .. "target", "player"),
        hitMe = Recent(lastHitMe, now, HIT_WINDOW),
        monsterOnMe = monsterOnMe,
        iTargetThem = addon.SameUnit("target", unit),
        autoAttacking = autoAttacking,
        iCastHarmful = castRecent and myCast.harmful == true,
        iCastUnknown = castRecent and myCast.harmful == nil,
        tookDamage = Recent(damaged[enemy.key], now, DAMAGE_WINDOW),
    })
    if engaged then
        local _, isNew = tracker:Engage(enemy, now, addon.currentZone, GetTime())
        if isNew then
            meterFrom[enemy.key] = math.max(1, addon.LatestMeterSession())
            tracker:AddVitals(enemy.key, "them", addon.ReadVitals(unit))
            tracker:AddVitals(enemy.key, "me", addon.ReadVitals("player"))
        end
        StartUpdates()
        Refresh()
    end
end

function addon.Scan()
    local now = time()
    local found, monster = {}, false
    ForEachUnit(function(unit)
        local enemy = addon.ReadEnemy(unit)
        if enemy then
            found[#found + 1] = {unit = unit, enemy = enemy}
        elseif not monster and addon.MonsterOnMe(unit) then
            monster = true
        end
    end)
    monsterOnMe = monster
    if tracker:Count() > 0 then tracker:AddMyVitals(addon.ReadVitals("player")) end
    for _, seen in ipairs(found) do Observe(seen.unit, seen.enemy, now) end
end

function addon.FinishCombat()
    if addon.InCombat("player") then return end
    tracker:AddMyVitals(addon.ReadVitals("player"))
    Save(tracker:CombatEnded(time(), addon.UnitDead("player"), addon.PlayerLevel()))
end

-- The same cast can arrive for several unit tokens (target and a nameplate).
local function FirstCast(castGUID, key, spellID)
    local id = Readable(castGUID) and castGUID or (key .. ":" .. tostring(spellID) .. ":" .. time())
    if casts[id] then return false end
    if castCount >= MAX_CAST_MEMORY then casts, castCount = {}, 0 end
    casts[id], castCount = true, castCount + 1
    return true
end

local function Learn(enemy, surname)
    if not surname then return end
    addon.surnames[enemy.key] = surname
    if addon.LearnSurname(db, enemy.key, surname) then Refresh() end
end

local function CheckUnit(unit)
    local enemy = addon.ReadEnemy(unit)
    if not enemy then return end
    Learn(enemy, enemy.surname)
    addon.seen[enemy.key] = time()
    AlertRival(enemy)
    if inCombat or tracker:Count() > 0 then Observe(unit, enemy, time()) end
end

local DAMAGE_EVENTS = {SWING_DAMAGE = true, RANGE_DAMAGE = true, SPELL_DAMAGE = true,
    SPELL_PERIODIC_DAMAGE = true}

-- Only used where the client exposes the combat log; Forever 1.60.1 does not.
local function HandleCombatLog()
    local info = {pcall(CombatLogGetCurrentEventInfo)}
    if not info[1] then return end
    local subevent, sourceGUID, destGUID = info[3], info[5], info[9]
    if not (Readable(subevent) and Readable(sourceGUID) and Readable(destGUID)) then return end
    local me = Call(UnitGUID, "player")
    -- info[1] is pcall's status, so payload fields sit one index later.
    if DAMAGE_EVENTS[subevent] then
        local swing = subevent == "SWING_DAMAGE"
        local amount, crit = info[swing and 13 or 16], info[swing and 19 or 22]
        if not Readable(amount) then return end
        local spell = swing and "Melee" or info[14]
        local detail = {clock = GetTime(), crit = Readable(crit) and crit and true or nil,
            spell = Readable(spell) and spell or nil}
        if destGUID == me then
            local key = tracker:KeyForGUID(sourceGUID)
            if key then tracker:AddDamageTaken(amount, key, detail) end
        elseif sourceGUID == me then
            tracker:AddDamageDone(tracker:KeyForGUID(destGUID), amount, detail)
        end
    elseif subevent == "SPELL_CAST_SUCCESS" then
        local key, spell = tracker:KeyForGUID(sourceGUID), info[14]
        if key and Readable(spell) then tracker:AddEnemySpell(key, spell, GetTime()) end
    elseif subevent == "UNIT_DIED" then
        local key = tracker:KeyForGUID(destGUID)
        if key and not addon.UnitDead("player") then
            Save({tracker:EnemyDied(key, time(), addon.PlayerLevel())})
        end
    end
end

local handlers = {}

function handlers.PLAYER_ENTERING_WORLD()
    addon.currentZone = addon.ZoneName(addon.ZoneText())
    inCombat = addon.InCombat("player")
    if addon.ResetView then addon.ResetView() end
end
handlers.ZONE_CHANGED_NEW_AREA = handlers.PLAYER_ENTERING_WORLD

function handlers.PLAYER_REGEN_DISABLED()
    inCombat, finishIn = true, nil
    StartUpdates()
    addon.Scan()
end

function handlers.PLAYER_REGEN_ENABLED()
    inCombat = false
    if tracker:Count() > 0 then
        finishIn = FINISH_DELAY
        StartUpdates()
    end
end

function handlers.PLAYER_DEAD()
    finishIn = nil
    tracker:AddMyVitals(addon.ReadVitals("player"))
    Save(tracker:PlayerDied(time(), addon.PlayerLevel()))
end

-- The same hit can be reported for several unit tokens (target and a nameplate).
local lastUnitHit = {}
local function FirstHit(key, action, amount, clock)
    local last = lastUnitHit[key]
    if last and last.clock == clock and last.action == action and last.amount == amount then return false end
    lastUnitHit[key] = {clock = clock, action = action, amount = amount}
    return true
end

function handlers.UNIT_COMBAT(unit, action, flag, amount)
    if not (Readable(unit) and Readable(action)) then return end
    local wound, avoid = action == "WOUND", addon.AVOID_TEXT[action] ~= nil
    if not (wound or avoid) then return end
    amount = Readable(amount) and amount or nil
    local clock = GetTime()
    local detail = {clock = clock, crit = Readable(flag) and flag == "CRITICAL" or nil}
    if unit == "player" then
        if wound then
            lastHitMe = time()
            if not addon.combatLog and amount then tracker:AddDamageTaken(amount, nil, detail) end
        elseif not addon.combatLog then
            tracker:AddAvoid(nil, action, clock)
        end
        return
    end
    local enemy = addon.ReadEnemy(unit)
    if not enemy or not FirstHit(enemy.key, action, amount, clock) then return end
    local now = time()
    if wound then damaged[enemy.key] = now end
    Observe(unit, enemy, now)
    if addon.combatLog then return end
    if wound then
        if amount then tracker:AddDamageDone(enemy.key, amount, detail) end
    else
        tracker:AddAvoid(enemy.key, action, clock)
    end
end

function handlers.UNIT_SPELLCAST_SUCCEEDED(unit, castGUID, spellID)
    if not Readable(unit) then return end
    spellID = Readable(spellID) and spellID or nil
    if unit == "player" then
        -- A cast while an enemy player is your target may be an attack on them.
        local target = addon.ReadEnemy("target")
        if target then
            myCasts[target.key] = {at = time(), harmful = addon.SpellHarmful(spellID)}
            Observe("target", target, time())
        end
        if tracker:Count() > 0 and spellID then
            tracker:AddMySpell(addon.SpellName(spellID), GetTime())
            tracker:AddMyCastTarget(spellID, target and target.key)
        end
        return
    end
    local enemy = addon.ReadEnemy(unit)
    if not enemy or not FirstCast(castGUID, enemy.key, spellID) then return end
    Observe(unit, enemy, time(), addon.SameUnit(unit .. "target", "player"))
    if not addon.combatLog and Readable(spellID) then
        tracker:AddEnemySpell(enemy.key, addon.SpellName(spellID), GetTime())
    end
end

function handlers.UNIT_HEALTH(unit)
    if tracker:Count() == 0 or not Readable(unit) or unit == "player" then return end
    local enemy = addon.ReadEnemy(unit)
    if enemy and tracker:Get(enemy.key) then Observe(unit, enemy, time()) end
end

-- Auto-attack (melee or wand/shoot) turning on and off.
function handlers.PLAYER_ENTER_COMBAT() autoAttacking = true end
function handlers.PLAYER_LEAVE_COMBAT() autoAttacking = false end

function handlers.PLAYER_TARGET_CHANGED() CheckUnit("target") end
function handlers.UPDATE_MOUSEOVER_UNIT() CheckUnit("mouseover") end
function handlers.NAME_PLATE_UNIT_ADDED(unit)
    if Readable(unit) then CheckUnit(unit) end
end

function handlers.COMBAT_LOG_EVENT_UNFILTERED()
    if addon.combatLog then HandleCombatLog() end
end

-- The mouseover tooltip's first line is the name as players see it.
local function TooltipUnitShown(tooltip)
    if tooltip ~= GameTooltip then return end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    if not ok or not Readable(unit) or type(unit) ~= "string" then return end
    local enemy = addon.ReadEnemy(unit)
    if not enemy then return end
    local line = GameTooltipTextLeft1
    local text = line and Call(line.GetText, line)
    Learn(enemy, enemy.surname or addon.SurnameFrom(text, enemy.name))
end

local function HookTooltip()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, TooltipUnitShown)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", TooltipUnitShown)
    end
end

-- Shows where the target's name can be read, to check surname support.
local function NameReport()
    local name, realm = Call(UnitName, "target")
    if type(name) ~= "string" then
        Message("Target a player, then type /fhl name.")
        return
    end
    Message("Name check for your target. UnitName: \"" .. name .. "\"")
    local function Shown(text)
        if text == nil then return "<none>" end
        if not Readable(text) then return "<restricted>" end
        return "\"" .. tostring(text) .. "\""
    end
    for _, source in ipairs(addon.NameSources("target")) do
        Message("  " .. source[1] .. ": " .. Shown(source[2]))
    end
    local line = GameTooltipTextLeft1
    if GameTooltip and GameTooltip:IsShown() and line then
        Message("  mouseover tooltip: " .. Shown(Call(line.GetText, line)))
    end
    local key = addon.PlayerKey(name, type(realm) == "string" and realm or nil)
    Message("  surname found: " .. (addon.surnames[key] or "none"))
end

local function SafeRegister(event)
    return pcall(frame.RegisterEvent, frame, event)
end

-- Shows what the client's damage meter holds for its newest fight.
local function MeterReport()
    if not addon.MeterAvailable() then
        Message("The client's damage meter (C_DamageMeter) is not available.")
        return
    end
    local latest = addon.LatestMeterSession()
    Message("Client damage meter: newest fight session " .. latest .. "; fights waiting for its data: "
        .. #pendingMeter .. ".")
    if latest == 0 then return end
    for _, line in ipairs(addon.MeterDescribe(latest)) do Message("  " .. line) end
end

local function Status()
    Message("combat log " .. (addon.combatLog and "available" or "not available (using unit events)")
        .. "; client damage meter " .. (addon.MeterAvailable() and "available" or "not available")
        .. "; fights in progress: " .. tracker:Count()
        .. "; alerts " .. (db.alerts and "on" or "off") .. ", sound " .. (db.alertSound and "on" or "off") .. ".")
end

local function Toggle(argument, field, label)
    if argument == "on" then db[field] = true elseif argument == "off" then db[field] = false
    else db[field] = not db[field] end
    Message(label .. " " .. (db[field] and "on" or "off") .. ".")
end

function addon.SlashCommand(input)
    local command, argument = string.match(string.lower(input or ""), "^%s*(%S*)%s*(%S*)")
    if command == "" then
        addon.SetShown(not addon.window:IsShown())
    elseif command == "show" or command == "hide" then
        addon.SetShown(command == "show")
    elseif command == "lock" or command == "unlock" then
        addon.SetLocked(command == "lock")
        Message("Window " .. command .. "ed.")
    elseif command == "reset" then
        addon.ResetWindow()
        Message("Window position and size reset.")
    elseif command == "alerts" then
        Toggle(argument, "alerts", "Rival alerts")
    elseif command == "sound" then
        Toggle(argument, "alertSound", "Alert sound")
    elseif command == "status" then
        Status()
    elseif command == "name" then
        NameReport()
    elseif command == "meter" then
        MeterReport()
    else
        Message("/fhl  show or hide the window")
        Message("/fhl lock | unlock | reset")
        Message("/fhl alerts on|off  - warn when a player who beat you is near")
        Message("/fhl sound on|off  - play a sound with that warning")
        Message("/fhl status  - what this client lets the addon see")
        Message("/fhl name  - check where your target's surname can be read")
        Message("/fhl meter  - show what the client's damage meter recorded last fight")
    end
end

local function Initialize()
    db = addon.NormalizeDB(ForeverHitListDB)
    ForeverHitListDB = db
    addon.db = db
    addon.currentZone = addon.ZoneName(addon.ZoneText())
    addon.CreateWindow(db)
    for event in pairs(handlers) do
        if event ~= "COMBAT_LOG_EVENT_UNFILTERED" then SafeRegister(event) end
    end
    if type(CombatLogGetCurrentEventInfo) == "function" then
        addon.combatLog = SafeRegister("COMBAT_LOG_EVENT_UNFILTERED")
    end
    HookTooltip()
    SLASH_FOREVERHITLIST1 = "/fhl"
    SLASH_FOREVERHITLIST2 = "/hitlist"
    SLASH_FOREVERHITLIST3 = "/skirmish"
    SlashCmdList.FOREVERHITLIST = addon.SlashCommand
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == addonName then
            frame:UnregisterEvent("ADDON_LOADED")
            Initialize()
        end
        return
    end
    local handler = handlers[event]
    if handler then handler(...) end
end)
frame:RegisterEvent("ADDON_LOADED")
