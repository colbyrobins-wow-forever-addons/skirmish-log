-- Lint addon code; tests intentionally stub the client API.
std = "lua51"
max_line_length = false
ignore = { "212/self", "431" }
globals = { "ForeverHitListDB", "SLASH_FOREVERHITLIST1", "SLASH_FOREVERHITLIST2", "SLASH_FOREVERHITLIST3", "SlashCmdList" }
read_globals = {
    "CreateFrame", "UIParent", "GameTooltip", "DEFAULT_CHAT_FRAME", "BackdropTemplateMixin",
    "issecretvalue", "time", "date", "GetTime", "IsShiftKeyDown", "PlaySound", "SOUNDKIT",
    "UnitExists", "UnitIsPlayer", "UnitCanAttack", "UnitName", "UnitClass", "UnitLevel",
    "UnitRace", "UnitGUID", "UnitIsDeadOrGhost", "UnitIsUnit", "UnitAffectingCombat",
    "UNKNOWNOBJECT", "C_Spell", "GetSpellInfo", "GetSpellTexture", "IsHarmfulSpell", "GetRealZoneText", "GetZoneText",
    "RAID_CLASS_COLORS", "CUSTOM_CLASS_COLORS", "CombatLogGetCurrentEventInfo", "UISpecialFrames",
    "C_TooltipInfo", "C_NamePlate", "TooltipDataProcessor", "Enum", "GameTooltipTextLeft1", "C_DamageMeter",
    "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitPowerType",
    "C_Map", "UiMapPoint", "C_SuperTrack", "ChatFrameUtil", "ChatEdit_InsertLink", "ChatFrame_OpenChat",
}
