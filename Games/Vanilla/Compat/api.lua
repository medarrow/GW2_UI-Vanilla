---@class GW2
local GW = select(2, ...)

-- Vanilla 1.12.1 + ClassicAPI flavor.
-- The shared code base is written against the Classic Era (1.15) API. ClassicAPI backports a large part of
-- that API to the 1.12 client; this file fills the gaps that matter to GW2 UI with real implementations.
-- Everything that is still missing afterwards gets an inert stub from generated.lua.
-- Every definition is guarded, so a future ClassicAPI release that adds the real function always wins.

GW.Vanilla = true

local _G = getfenv(0)

-- 1.12's GetBuildInfo returns version, build and date only; every modern addon (oUF, LibStub users, GW2 UI
-- itself) reads the interface number as the 4th value.
do
    local version, build, date, toc = GetBuildInfo()
    if toc == nil then
        local original = GetBuildInfo
        GetBuildInfo = function()
            local v, b, d = original()
            return v, b, d, 11200
        end
    end
end

---------------------------------------------------------------------------------------------------
-- error visibility
-- GW2 UI replaces the error handler, and ClassicAPI's Lua error window stays closed once an addon does that.
-- While the port is young every GW2 UI error is therefore echoed to chat (each distinct error once, capped) and
-- kept in GW.VanillaErrors for /gw2vanilla. Installed first, so errors while the files load are caught too.
---------------------------------------------------------------------------------------------------
GW.VanillaErrors = {}
do
    local seen, count, MAX = {}, 0, 25
    local function record(msg)
        msg = tostring(msg)
        if seen[msg] or not string.find(msg, "GW2_UI", 1, true) then return end
        seen[msg] = true
        count = count + 1
        if count > MAX then return end
        local stack = debugstack and debugstack(3, 5, 0) or ""
        table.insert(GW.VanillaErrors, msg .. "\n" .. stack)
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffffedbaGW2 UI|r |cffff4040error " .. count .. "|r: " .. msg)
        end
    end
    GW.VanillaRecordError = record

    if geterrorhandler and seterrorhandler then
        local previous = geterrorhandler()
        seterrorhandler(function(msg, a, b)
            pcall(record, msg)
            if previous then return previous(msg, a, b) end
        end)
    end
    if type(_ERRORMESSAGE) == "function" then
        local previous = _ERRORMESSAGE
        _ERRORMESSAGE = function(msg, a, b)
            pcall(record, msg)
            return previous(msg, a, b)
        end
    end
end

local function def(name, value)
    if _G[name] == nil then
        _G[name] = value
    end
end

local function ns(name)
    local t = _G[name]
    if type(t) ~= "table" then
        t = {}
        _G[name] = t
    end
    return t
end

local function member(tbl, name, value)
    if tbl[name] == nil then
        tbl[name] = value
    end
end

local function noop() end

-- namespace whose unknown members resolve to an inert function (Era has these tables, 1.12 has no data for them)
local function inertNamespace(name)
    local t = ns(name)
    if not getmetatable(t) then
        setmetatable(t, { __index = function() return noop end })
    end
    return t
end

---------------------------------------------------------------------------------------------------
-- project / flavor constants
---------------------------------------------------------------------------------------------------
def("WOW_PROJECT_MAINLINE", 1)
def("WOW_PROJECT_CLASSIC", 2)
def("WOW_PROJECT_BURNING_CRUSADE_CLASSIC", 5)
def("WOW_PROJECT_WRATH_CLASSIC", 11)
def("WOW_PROJECT_CATACLYSM_CLASSIC", 14)
def("WOW_PROJECT_MISTS_CLASSIC", 19)
def("WOW_PROJECT_CAMELOT", 99)
def("WOW_PROJECT_ID", WOW_PROJECT_CLASSIC)

def("GAME_LOCALE", GetLocale())
def("BACKPACK_CONTAINER", 0)
def("NUM_TOTAL_EQUIPPED_BAG_SLOTS", NUM_BAG_SLOTS or 4)
def("MAX_RAID_GROUPS", 8)
def("MAX_NUM_SOCKETS", 0)
def("NUM_POSSESS_SLOTS", 0)
def("NUM_MULTI_CAST_PAGES", 0)
def("NUM_MULTI_CAST_BUTTONS_PER_PAGE", 0)
def("ATTACHMENTS_MAX_SEND", 1)
def("ATTACHMENTS_PER_ROW_SEND", 1)
def("FRIENDS_FRIENDS_TO_DISPLAY", 11)
def("FRIEND_TAB_COUNT", 4)
def("FRIEND_TAB_RAID", 4)
def("LE_PARTY_CATEGORY_HOME", 1)
def("LE_PARTY_CATEGORY_INSTANCE", 2)
def("LE_REALM_RELATION_SAME", 1)
def("LE_REALM_RELATION_COALESCED", 2)
def("LE_REALM_RELATION_VIRTUAL", 3)
def("LE_QUEST_FREQUENCY_DAILY", 2)
def("LE_QUEST_FREQUENCY_WEEKLY", 3)
def("LE_BAG_FILTER_FLAG_IGNORE_CLEANUP", 1)
def("LE_GAME_ERR_NOT_ENOUGH_MONEY", -1)
def("LE_GAME_ERR_GUILD_NOT_ENOUGH_MONEY", -2)
def("MINIMAP_ZOOM", MINIMAP_ZOOM or "Zoom")
def("COMBATLOG", ChatFrame2)
def("FRIENDS_TEXTURE_ONLINE", "Interface\\FriendsFrame\\StatusIcon-Online")
def("FRIENDS_TEXTURE_AFK", "Interface\\FriendsFrame\\StatusIcon-Away")
def("FRIENDS_TEXTURE_DND", "Interface\\FriendsFrame\\StatusIcon-DnD")
def("FRIENDS_TEXTURE_OFFLINE", "Interface\\FriendsFrame\\StatusIcon-Offline")
def("BNET_CLIENT_WOW", "WoW")
def("HIGHLIGHT_FONT_COLOR_CODE", "|cffffffff")
def("RED_FONT_COLOR_CODE", "|cffff2020")
def("GREEN_FONT_COLOR_CODE", "|cff20ff20")
def("STANDARD_TEXT_FONT", "Fonts\\FRIZQT__.TTF")
def("UNIT_NAME_FONT", "Fonts\\FRIZQT__.TTF")
def("DAMAGE_TEXT_FONT", "Fonts\\FRIZQT__.TTF")

---------------------------------------------------------------------------------------------------
-- colors (1.12 ships some of them as plain r/g/b tables without the ColorMixin methods)
---------------------------------------------------------------------------------------------------
do
    local function color(name, r, g, b)
        local c = _G[name]
        if type(c) ~= "table" then
            c = CreateColor and CreateColor(r, g, b, 1) or { r = r, g = g, b = b, a = 1 }
            _G[name] = c
        elseif not c.GetRGB and ColorMixin and Mixin then
            Mixin(c, ColorMixin)
        end
    end
    color("NORMAL_FONT_COLOR", 1.0, 0.82, 0.0)
    color("HIGHLIGHT_FONT_COLOR", 1.0, 1.0, 1.0)
    color("WHITE_FONT_COLOR", 1.0, 1.0, 1.0)
    color("RED_FONT_COLOR", 1.0, 0.1, 0.1)
    color("DIM_RED_FONT_COLOR", 0.8, 0.1, 0.1)
    color("GREEN_FONT_COLOR", 0.1, 1.0, 0.1)
    color("GRAY_FONT_COLOR", 0.5, 0.5, 0.5)
    color("DISABLED_FONT_COLOR", 0.5, 0.5, 0.5)
    color("YELLOW_FONT_COLOR", 1.0, 1.0, 0.0)
    color("ORANGE_FONT_COLOR", 1.0, 0.5, 0.25)
    color("BLUE_FONT_COLOR", 0.0, 0.5, 1.0)
    color("LIGHTYELLOW_FONT_COLOR", 1.0, 1.0, 0.6)
    color("BATTLENET_FONT_COLOR", 0.51, 0.773, 1.0)
    color("FRIENDS_BNET_BACKGROUND_COLOR", 0, 0.694, 0.941)
end

if PowerBarColor == nil then
    PowerBarColor = {
        MANA = { r = 0.00, g = 0.00, b = 1.00 },
        RAGE = { r = 1.00, g = 0.00, b = 0.00 },
        FOCUS = { r = 1.00, g = 0.50, b = 0.25 },
        ENERGY = { r = 1.00, g = 1.00, b = 0.00 },
        HAPPINESS = { r = 0.00, g = 1.00, b = 1.00 },
    }
    PowerBarColor[0] = PowerBarColor.MANA
    PowerBarColor[1] = PowerBarColor.RAGE
    PowerBarColor[2] = PowerBarColor.FOCUS
    PowerBarColor[3] = PowerBarColor.ENERGY
    PowerBarColor[4] = PowerBarColor.HAPPINESS
end

if CLASS_ICON_TCOORDS == nil then
    CLASS_ICON_TCOORDS = {
        WARRIOR = { 0, 0.25, 0, 0.25 },
        MAGE = { 0.25, 0.49609375, 0, 0.25 },
        ROGUE = { 0.49609375, 0.7421875, 0, 0.25 },
        DRUID = { 0.7421875, 0.98828125, 0, 0.25 },
        HUNTER = { 0, 0.25, 0.25, 0.5 },
        SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
        PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 },
        WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
        PALADIN = { 0, 0.25, 0.5, 0.75 },
    }
end

if QuestDifficultyColors == nil then
    QuestDifficultyColors = {
        impossible = { r = 1.00, g = 0.10, b = 0.10 },
        verydifficult = { r = 1.00, g = 0.50, b = 0.25 },
        difficult = { r = 1.00, g = 0.82, b = 0.00 },
        standard = { r = 0.25, g = 0.75, b = 0.25 },
        trivial = { r = 0.50, g = 0.50, b = 0.50 },
        header = { r = 0.70, g = 0.70, b = 0.70 },
    }
end

---------------------------------------------------------------------------------------------------
-- secret values (Midnight) / taint: neither exists on this client
---------------------------------------------------------------------------------------------------
def("issecretvalue", function() return false end)
def("issecrettable", function() return false end)
def("canaccessvalue", function() return true end)
def("scrubsecretvalues", function(...) return ... end)
def("issecurevariable", function() return true, nil end)
def("IsSecureCmd", function() return false end)

---------------------------------------------------------------------------------------------------
-- units / group
---------------------------------------------------------------------------------------------------
def("UnitGroupRolesAssigned", function() return "NONE" end)
def("UnitEffectiveLevel", UnitLevel)
def("UnitNameUnmodified", UnitName)
def("UnitFullName", function(unit)
    local name, realm = UnitName(unit)
    if name and (not realm or realm == "") and UnitIsUnit(unit, "player") then
        realm = GetRealmName()
    end
    return name, realm
end)
def("Ambiguate", function(name) return name end)
def("GetNormalizedRealmName", function()
    local realm = GetRealmName()
    return realm and (string.gsub(realm, "[%s%-]", "")) or nil
end)
def("UnitHasVehicleUI", function() return false end)
def("UnitInVehicle", function() return false end)
def("UnitInBattleground", function() return nil end)
def("UnitThreatSituation", function() return nil end)
def("UnitDetailedThreatSituation", function() return nil end)
def("GetThreatStatusColor", function() return 1, 1, 1 end)
def("UnitRealmRelationship", function() return LE_REALM_RELATION_SAME end)
def("UnitInPhase", function() return true end)
def("UnitIsGameObject", function() return false end)
def("UnitInPartyIsAI", function() return false end)
def("UnitIsMercenary", function() return false end)
def("UnitHealthPercent", function(unit)
    local m = UnitHealthMax(unit)
    return (m and m > 0) and (UnitHealth(unit) / m * 100) or 0
end)
def("UnitPowerPercent", function(unit)
    local m = UnitPowerMax and UnitPowerMax(unit) or UnitManaMax(unit)
    local v = UnitPower and UnitPower(unit) or UnitMana(unit)
    return (m and m > 0) and (v / m * 100) or 0
end)
def("UnitGetIncomingHeals", function() return 0 end)
def("UnitGetTotalHealAbsorbs", function() return 0 end)
def("UnitStagger", function() return 0 end)
def("UnitPartialPower", function() return 0 end)
def("UnitPowerDisplayMod", function() return 1 end)
def("UnitHonor", function() return 0 end)
def("UnitHonorMax", function() return 0 end)

def("GetNumSubgroupMembers", function()
    return GetNumPartyMembers()
end)
def("GetNumGroupMembers", function()
    local raid = GetNumRaidMembers()
    if raid > 0 then
        return raid
    end
    local party = GetNumPartyMembers()
    return party > 0 and party + 1 or 0
end)

local function raidRank(unit)
    for i = 1, GetNumRaidMembers() do
        if UnitIsUnit("raid" .. i, unit) then
            local _, rank = GetRaidRosterInfo(i)
            return rank or 0
        end
    end
    return 0
end
def("UnitIsGroupLeader", function(unit)
    if not unit or not UnitExists(unit) then return false end
    if GetNumRaidMembers() > 0 then
        return raidRank(unit) == 2
    end
    return UnitIsPartyLeader(unit) and true or false
end)
def("UnitIsGroupAssistant", function(unit)
    if not unit or not UnitExists(unit) then return false end
    return GetNumRaidMembers() > 0 and raidRank(unit) == 1
end)
def("GetReadyCheckStatus", function() return nil end)
def("GetPartyAssignment", function() return false end)
def("IsPartyLFG", function() return false end)
def("ToggleRaidFrame", function()
    if ToggleFriendsFrame then ToggleFriendsFrame(4) end
end)

---------------------------------------------------------------------------------------------------
-- casting / auras / spells
---------------------------------------------------------------------------------------------------
if C_Spell then
    def("UnitCastingInfo", C_Spell.UnitCastingInfo)
    def("UnitChannelInfo", C_Spell.UnitChannelInfo)
    def("CastingInfo", C_Spell.CastingInfo)
    def("ChannelInfo", C_Spell.ChannelInfo)
end
def("UnitCastingInfo", noop)
def("UnitChannelInfo", noop)
if C_UnitAuras then
    def("UnitAura", C_UnitAuras.UnitAura)
end
def("GetSpellSubtext", function(spell)
    local _, rank = GetSpellInfo(spell)
    return rank
end)
def("IsSpellHidden", function() return false end)
def("IsTalentSpell", function() return false end)
def("GetManaRegen", function()
    if UnitManaRegen then
        return UnitManaRegen("player")
    end
    return 0, 0
end)
def("GetPowerRegen", function() return 0, 0 end)
def("GetSpellCritChance", function() return 0 end)
def("GetHitModifier", function() return 0 end)
def("GetSpellHitModifier", function() return 0 end)
def("GetShieldBlock", function() return 0 end)
-- one talent group, and none for pets: 1.12 hunter pets train skills, they have no talents
def("GetNumTalentGroups", function(_, isPet) if isPet then return 0 end return 1 end)
def("GetActiveTalentGroup", function() return 1 end)
def("GetUnspentTalentPoints", function()
    local points = UnitCharacterPoints("player")
    return points or 0
end)
def("GetNumSpecializations", function() return 0 end)
def("GetNumTitles", function() return 0 end)
def("GetCurrentTitle", function() return 0 end)
def("IsXPUserDisabled", function() return false end)
def("IsWatchingHonorAsXP", function() return false end)
def("GetMaxLevelForPlayerExpansion", function() return (GetMaxPlayerLevel and GetMaxPlayerLevel()) or MAX_PLAYER_LEVEL or 60 end)
def("GetMaxBattlefieldID", function() return MAX_BATTLEFIELD_QUEUES or 3 end)

---------------------------------------------------------------------------------------------------
-- quests
---------------------------------------------------------------------------------------------------
def("GetQuestDifficultyColor", function(level)
    local c = GetDifficultyColor(level)
    return c, c
end)
def("GetCreatureDifficultyColor", function(level)
    return GetDifficultyColor(level)
end)
def("GetRelativeDifficultyColor", function(unitLevel, challengeLevel)
    local diff = challengeLevel - unitLevel
    if diff >= 5 then return QuestDifficultyColors.impossible
    elseif diff >= 3 then return QuestDifficultyColors.verydifficult
    elseif diff >= -2 then return QuestDifficultyColors.difficult
    elseif -diff <= (GetQuestGreenRange and GetQuestGreenRange() or 8) then return QuestDifficultyColors.standard
    end
    return QuestDifficultyColors.trivial
end)
def("GetQuestLogIndexByID", function(questID)
    -- ClassicAPI (since 2026-11-24) errors on a missing id; Era returns nil
    if type(questID) == "number" and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        return C_QuestLog.GetLogIndexForQuestID(questID)
    end
    return nil
end)
def("GetQuestIDFromLogIndex", function(index)
    if C_QuestLog and C_QuestLog.GetQuestIDForLogIndex then
        return C_QuestLog.GetQuestIDForLogIndex(index)
    end
    return nil
end)
def("GetQuestID", function() return 0 end)
def("GetQuestLogRewardXP", function() return 0 end)
def("GetRewardXP", function() return 0 end)
def("GetNumQuestCurrencies", function() return 0 end)
def("GetNumQuestItemDrops", function() return 0 end)
def("GetNumAutoQuestPopUps", function() return 0 end)
def("CanAbandonQuest", function() return true end)
def("IsQuestItemHidden", function() return false end)
def("HaveQuestRewardData", function() return true end)
def("GetQuestLogSpecialItemInfo", noop)
def("GetQuestTagInfo", noop)
def("OpenQuestLog", function() if QuestLogFrame and ShowUIPanel then ShowUIPanel(QuestLogFrame) end end)

---------------------------------------------------------------------------------------------------
-- misc globals
---------------------------------------------------------------------------------------------------
def("GetTimePreciseSec", GetTime)
def("GetCurrentRegion", function() return 1 end)
def("GetCurrentRegionName", function() return "US" end)
def("GetNetIpTypes", function() return 1, 1 end)
def("GetAvailableBandwidth", function() return 0 end)
def("GetDownloadedPercentage", function() return 1 end)
def("GetFileStreamingStatus", function() return 0 end)
def("GetBackgroundLoadingStatus", function() return 0 end)
def("BNConnected", function() return false end)
def("BNFeaturesEnabled", function() return false end)
def("BNGetNumFriends", function() return 0, 0 end)
def("GetNumSavedWorldBosses", function() return 0 end)
def("GetNumRandomDungeons", function() return 0 end)
def("GetNumArenaOpponentSpecs", function() return 0 end)
def("GetWorldElapsedTimers", noop)
def("GetTrackedAchievements", noop)
def("GetGuildBankMoney", function() return 0 end)
def("GetGuildBankWithdrawMoney", function() return 0 end)
def("CanGuildBankRepair", function() return false end)
def("StoreFrame_IsShown", function() return false end)
def("KeybindFrames_InQuickKeybindMode", function() return false end)
def("ToggleFrame", function(frame)
    if frame then
        if frame:IsShown() then frame:Hide() else frame:Show() end
    end
end)
def("ToggleAllBags", function()
    if OpenAllBags then OpenAllBags() end
end)
def("HandleModifiedItemClick", function(link)
    if not link then return false end
    if IsControlKeyDown() and DressUpItemLink then
        DressUpItemLink(link)
        return true
    end
    if IsShiftKeyDown() and ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
        ChatFrameEditBox:Insert(link)
        return true
    end
    return false
end)
def("GetItemButtonIconTexture", function(button)
    if not button then return nil end
    return button.Icon or button.icon or (button.GetName and button:GetName() and _G[button:GetName() .. "IconTexture"])
end)
-- the modern function hides the quality border of an empty slot before the skins hook it; with a no-op the
-- border of a moved item stayed on its old, now empty slot
def("SetItemButtonQuality", function(button, quality, itemIDOrLink)
    if button and button.IconBorder and not itemIDOrLink then
        button.IconBorder:Hide()
    end
end)
def("GameTooltip_AddErrorLine", function(tooltip, text)
    tooltip:AddLine(text, 1, 0.1, 0.1, true)
end)
def("GameTooltip_ShowHyperlink", function(tooltip, link)
    tooltip:SetHyperlink(link)
    tooltip:Show()
end)
def("GameTime_GetLocalTime", function()
    return date("%H:%M")
end)
def("GameTime_GetGameTime", function()
    local h, m = GetGameTime()
    return string.format("%02d:%02d", h or 0, m or 0)
end)
def("FormatShortDate", function(day, month, year)
    if year then
        return string.format("%d/%d/%02d", month, day, year)
    end
    return string.format("%d/%d", month, day)
end)
def("GetBindingFromClick", function(input)
    local key = input
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    return GetBindingAction(key)
end)
def("StaticPopup_ForEachShownDialog", function(func)
    for i = 1, STATICPOPUP_NUMDIALOGS or 4 do
        local dialog = _G["StaticPopup" .. i]
        if dialog and dialog:IsShown() then
            func(dialog)
        end
    end
end)

-- chat window helpers that only exist in the modern FrameXML
def("FCF_GetChatFrameByID", function(id)
    return _G["ChatFrame" .. tostring(id)]
end)
def("FCFDock_GetChatFrames", function()
    local frames = {}
    for i = 1, NUM_CHAT_WINDOWS or 7 do
        local f = _G["ChatFrame" .. i]
        if f and f.isDocked then
            table.insert(frames, f)
        end
    end
    return frames
end)
def("FCFDock_GetSelectedWindow", function()
    return SELECTED_DOCK_FRAME or DEFAULT_CHAT_FRAME
end)
def("GetChatWindowSavedPosition", noop)
def("GetChatWindowSavedDimensions", noop)
def("ChatFrame_AddMessageEventFilter", noop)
def("ChatFrame_RemoveMessageEventFilter", noop)
def("ChatEdit_ChooseBoxForSend", function()
    return ChatFrameEditBox
end)
def("ChatEdit_GetActiveWindow", function()
    if ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
        return ChatFrameEditBox
    end
    return nil
end)
def("ChatFrame1EditBox", ChatFrameEditBox)

---------------------------------------------------------------------------------------------------
-- C_ namespaces: real mappings onto the 1.12 globals where one exists
---------------------------------------------------------------------------------------------------
do
    local t = ns("C_AddOns")
    -- the 1.12 global errors on a nil addon name; the modern one returns nil (TaintLess relies on that)
    -- ClassicAPI provides its own since 2026-11-24, which errors too: wrap whichever is there
    local getMetadata = t.GetAddOnMetadata or GetAddOnMetadata
    t.GetAddOnMetadata = function(addon, field)
        if addon == nil or field == nil then return nil end
        return getMetadata(addon, field)
    end
    member(t, "GetAddOnInfo", GetAddOnInfo)
    member(t, "GetNumAddOns", GetNumAddOns)
    member(t, "EnableAddOn", EnableAddOn)
    member(t, "DisableAddOn", DisableAddOn)
    member(t, "GetAddOnEnableState", function(addon)
        local _, _, _, enabled = GetAddOnInfo(addon)
        return enabled and 2 or 0
    end)
    member(t, "IsAddOnLoaded", IsAddOnLoaded)
    member(t, "LoadAddOn", LoadAddOn)

    t = ns("C_UI")
    member(t, "Reload", ReloadUI)

    t = ns("C_ChatInfo")
    member(t, "SendAddonMessage", SendAddonMessage)
    member(t, "SendChatMessage", SendChatMessage)
    member(t, "RegisterAddonMessagePrefix", function() return true end)
    member(t, "IsAddonMessagePrefixRegistered", function() return true end)
    member(t, "GetChatTypeName", function(chatType) return chatType end)

    t = ns("C_PartyInfo")
    member(t, "LeaveParty", LeaveParty)
    member(t, "InviteUnit", InviteByName or InviteUnit)
    member(t, "ConvertToRaid", ConvertToRaid)
    member(t, "ConvertToParty", noop)
    member(t, "DoReadyCheck", DoReadyCheck or noop)
    member(t, "DoCountdown", noop)
    member(t, "RequestInviteFromUnit", noop)
    member(t, "IsPartyWalkIn", function() return false end)

    t = ns("C_GuildInfo")
    member(t, "GuildRoster", GuildRoster)
    member(t, "GetMOTD", GetGuildRosterMOTD)

    t = ns("C_Container")
    member(t, "GetContainerItemLink", GetContainerItemLink)
    member(t, "UseContainerItem", UseContainerItem)
    member(t, "GetContainerItemCooldown", GetContainerItemCooldown)
    member(t, "ContainerIDToInventoryID", ContainerIDToInventoryID)
    member(t, "GetBagName", GetBagName)
    member(t, "GetBagSlotFlag", function() return false end)
    member(t, "SetBagSlotFlag", noop)
    member(t, "SetInsertItemsLeftToRight", noop)
    member(t, "GetInsertItemsLeftToRight", function() return false end)

    t = ns("C_Item")
    member(t, "GetItemQualityColor", function(quality)
        local r, g, b, hex = GetItemQualityColor(quality or 1)
        return r, g, b, hex
    end)
    member(t, "ConfirmDeleteItem", DeleteCursorItem)

    t = ns("C_QuestLog")
    member(t, "GetNumQuestLogEntries", GetNumQuestLogEntries)
    member(t, "GetNumQuestWatches", GetNumQuestWatches)
    member(t, "GetSelectedQuest", GetQuestLogSelection)
    member(t, "GetNumWorldQuestWatches", function() return 0 end)
    member(t, "IsComplete", function() return false end)
    member(t, "IsOnMap", function() return false end)
    member(t, "GetRequiredMoney", function() return GetQuestLogRequiredMoney and GetQuestLogRequiredMoney() or 0 end)
    member(t, "ShouldShowQuestRewards", function() return true end)

    t = ns("C_Reputation")
    member(t, "GetNumFactions", GetNumFactions)
    member(t, "IsMajorFaction", function() return false end)
    member(t, "IsFactionParagonForCurrentPlayer", function() return false end)

    t = ns("C_PvP")
    member(t, "GetZonePVPInfo", GetZonePVPInfo)
    member(t, "IsWarModeDesired", function() return false end)
    member(t, "IsActiveBattlefield", function()
        local inInstance, instanceType = IsInInstance()
        return inInstance and instanceType == "pvp" or false
    end)
    member(t, "IsRatedBattleground", function() return false end)
    member(t, "IsInBrawl", function() return false end)

    t = ns("C_ActionBar")
    member(t, "GetActionTexture", GetActionTexture)
    member(t, "IsActionInRange", IsActionInRange)
    member(t, "IsEquippedAction", IsEquippedAction)
    member(t, "HasBonusActionBar", function() return (GetBonusBarOffset and GetBonusBarOffset() or 0) > 0 end)
    member(t, "HasOverrideActionBar", function() return false end)
    member(t, "HasVehicleActionBar", function() return false end)
    member(t, "IsPossessBarVisible", function() return false end)

    t = ns("C_SpellBook")
    member(t, "HasPetSpells", HasPetSpells)
    member(t, "IsSpellKnown", IsSpellKnown)
    member(t, "IsSpellInSpellBook", IsSpellKnown)

    t = ns("C_DeathInfo")
    member(t, "GetCorpseMapPosition", noop)

    t = ns("C_Seasons")
    member(t, "GetActiveSeason", function() return 0 end)
    member(t, "HasActiveSeason", function() return false end)

    t = ns("C_GameRules")
    member(t, "IsHardcoreActive", function() return false end)
    member(t, "IsGameRuleActive", function() return false end)

    t = ns("C_Engraving")
    member(t, "IsEngravingEnabled", function() return false end)

    t = ns("C_Secrets")
    member(t, "ShouldAurasBeSecret", function() return false end)
    member(t, "ShouldUnitIdentityBeSecret", function() return false end)
    member(t, "CanCompareUnitTokens", function() return true end)

    -- Era-only systems with no data on 1.12: every call is inert and returns nil
    inertNamespace("C_SpecializationInfo")
    inertNamespace("C_Engraving")
end

if Enum and Enum.ItemQuality then
    if Enum.ItemQuality.Standard == nil then Enum.ItemQuality.Standard = Enum.ItemQuality.Common or 1 end
    if Enum.ItemQuality.Heirloom == nil then Enum.ItemQuality.Heirloom = 7 end
    if Enum.ItemQuality.WoWToken == nil then Enum.ItemQuality.WoWToken = 8 end
end

---------------------------------------------------------------------------------------------------
-- fonts: the modern FrameXML font objects that GW2 UI restyles or inherits from
---------------------------------------------------------------------------------------------------
function GW.VanillaCreateFontObjects(names)
    if not CreateFont then return end
    for i = 1, table.getn(names) do
        local name = names[i]
        if _G[name] == nil then
            local base = GameFontNormal
            if string.find(name, "Highlight") or string.find(name, "White") then
                base = GameFontHighlight
            elseif string.find(name, "Disable") or string.find(name, "Gray") then
                base = GameFontDisable
            elseif string.find(name, "^Number") then
                base = NumberFontNormal
            elseif string.find(name, "Chat") then
                base = ChatFontNormal
            elseif string.find(name, "Tooltip") then
                base = GameTooltipText
            elseif string.find(name, "Quest") or string.find(name, "Mail") or string.find(name, "Invoice") then
                base = QuestFont
            end
            base = base or GameFontNormal
            local font = CreateFont(name)
            if font and base then
                font:CopyFontObject(base)
                local _, _, size = string.find(name, "(%d+)")
                size = tonumber(size)
                if not size then
                    if string.find(name, "Tiny") then size = 9
                    elseif string.find(name, "Small") then size = 10
                    elseif string.find(name, "Med") then size = 13
                    elseif string.find(name, "Enormous") or string.find(name, "Gigantic") then size = 30
                    elseif string.find(name, "Huge") then size = 20
                    elseif string.find(name, "Large") then size = 16
                    end
                end
                if size and size >= 6 and size <= 120 then
                    local file, _, flags = font:GetFont()
                    if file then
                        font:SetFont(file, size, string.find(name, "Outline") and "OUTLINE" or flags)
                    end
                end
            end
            if _G[name] == nil then
                _G[name] = font
            end
        end
    end
end

-- font objects that are only referenced from XML (inherits=""), so they have to exist before the first XML file loads
GW.VanillaCreateFontObjects({
    "SystemFont_Small", "SystemFont_Med1", "SystemFont_Med2", "SystemFont_Large", "SystemFont_Outline",
    "Game15Font", "Game24Font", "GameFontBlackTiny", "GameFontNormalMed3", "QuestFont_Huge", "ChatBubbleFont",
    "GameFontNormalLeft", "Number12Font",
})

-- ClassicAPI's numeric formatter knows Nearest / Up / Down; the modern code also asks for Floor
if Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Floor == nil then
    Enum.NumericRuleFormatRounding.Floor = Enum.NumericRuleFormatRounding.Down
end

---------------------------------------------------------------------------------------------------
-- TaintLess (Core\TaintLess.xml) patches Blizzard taint bugs of the modern FrameXML. 1.12 has no taint and
-- none of the patched functions; marking every patch as already applied makes the file a no-op here.
---------------------------------------------------------------------------------------------------
for _, name in ipairs({ "CUF_PROFILE_ACTIVATE_PATCH_VERSION", "UIDD_REFRESH_OVERREAD_PATCH_VERSION", "UIDROPDOWNMENU_OPEN_PATCH_VERSION" }) do
    _G[name] = 1000000
end

---------------------------------------------------------------------------------------------------
-- curves (C_CurveUtil): plain Lua implementation of linear / step curves and color curves
---------------------------------------------------------------------------------------------------
if C_CurveUtil == nil then
    local Curve = {}
    Curve.__index = Curve

    function Curve:ClearPoints() self.points = {} end
    function Curve:SetType(curveType) self.curveType = curveType end
    function Curve:GetType() return self.curveType end
    function Curve:GetPointCount() return table.getn(self.points) end
    function Curve:GetPoints() return self.points end
    function Curve:AddPoint(x, y)
        local points = self.points
        local pos = table.getn(points) + 1
        for i = 1, table.getn(points) do
            if points[i].x > x then pos = i break end
        end
        table.insert(points, pos, { x = x, y = y })
    end
    function Curve:SetPoints(points)
        self.points = {}
        for i = 1, table.getn(points) do self:AddPoint(points[i].x, points[i].y) end
    end

    local function lerpValue(a, b, t, isColor)
        if not isColor then
            return a + (b - a) * t
        end
        local ar, ag, ab, aa = a:GetRGBA()
        local br, bg, bb, ba = b:GetRGBA()
        return CreateColor(ar + (br - ar) * t, ag + (bg - ag) * t, ab + (bb - ab) * t, (aa or 1) + ((ba or 1) - (aa or 1)) * t)
    end

    function Curve:Evaluate(x)
        local points = self.points
        local n = table.getn(points)
        if n == 0 then return self.isColor and CreateColor(1, 1, 1, 1) or 0 end
        x = x or 0
        if x <= points[1].x then return points[1].y end
        if x >= points[n].x then return points[n].y end
        for i = 2, n do
            local p1, p2 = points[i - 1], points[i]
            if x <= p2.x then
                if self.curveType == (Enum.LuaCurveType and Enum.LuaCurveType.Step) and self.curveType ~= nil then
                    return p1.y
                end
                local span = p2.x - p1.x
                return lerpValue(p1.y, p2.y, span > 0 and (x - p1.x) / span or 0, self.isColor)
            end
        end
        return points[n].y
    end

    C_CurveUtil = {
        CreateCurve = function() return setmetatable({ points = {} }, Curve) end,
        CreateColorCurve = function() return setmetatable({ points = {}, isColor = true }, Curve) end,
    }
end
if CurveConstants == nil then
    CurveConstants = { ScaleTo100 = { scale = 100 }, ZeroToOne = { scale = 1 }, Reverse = { reverse = true }, ReverseTo100 = { reverse = true, scale = 100 } }
end

do
    local function applyCurve(fraction, curve)
        if curve == nil then return fraction end
        if curve.Evaluate then return curve:Evaluate(fraction) end
        if curve.reverse then fraction = 1 - fraction end
        return fraction * (curve.scale or 1)
    end
    -- modern signatures: UnitHealthPercent(unit [, usePredicted, curve]) / UnitPowerPercent(unit [, powerType, unmodified, curve])
    UnitHealthPercent = function(unit, usePredicted, curve)
        local m = UnitHealthMax(unit)
        return applyCurve((m and m > 0) and (UnitHealth(unit) / m) or 0, curve)
    end
    UnitPowerPercent = function(unit, powerType, unmodified, curve)
        local m = UnitPowerMax and UnitPowerMax(unit, powerType) or UnitManaMax(unit)
        local v = UnitPower and UnitPower(unit, powerType) or UnitMana(unit)
        return applyCurve((m and m > 0) and (v / m) or 0, curve)
    end
end

def("GetAutoCompleteRealms", function() return {} end)
-- Midnight's addon restriction states (combat, encounter, ...): never restricted on 1.12
def("GetAddOnRestrictionState", function() return 0 end)

if CHAT_FRAMES == nil then
    CHAT_FRAMES = {}
    for i = 1, NUM_CHAT_WINDOWS or 7 do
        CHAT_FRAMES[i] = "ChatFrame" .. i
    end
end

-- Era's modernized main action bar object. On 1.12 the bar is MainMenuBar and the page number is a font string.
if MainActionBar == nil and MainMenuBar then
    MainActionBar = MainMenuBar
    if MainMenuBar.ActionBarPageNumber == nil then
        local page = CreateFrame("Frame", nil, MainMenuBar)
        page.UpButton = ActionBarUpButton
        page.DownButton = ActionBarDownButton
        page.Text = MainMenuBarPageNumber
        MainMenuBar.ActionBarPageNumber = page
    end
end

def("AFK", "Away")
def("DND", "Busy")
def("MOUSE_LABEL", "Mouse")

-- LibSharedMedia rejects fonts the client does not know; every file shipped with the addon is "known" here
do
    local t = ns("C_UIFileAsset")
    t.IsKnownFile = t.IsKnownFile ~= noop and t.IsKnownFile or nil
    member(t, "IsKnownFile", function() return true end)
end

-- Era renamed the player cast bar
def("PlayerCastingBarFrame", CastingBarFrame)

---------------------------------------------------------------------------------------------------
-- macro conditionals that only exist on later clients. ClassicAPI prints "unknown condition" for them on every
-- evaluation; they can never be true here, so they are removed before the string reaches the parser:
-- a clause that requires one is dropped, a negated one ("nopetbattle") is always true and just removed.
---------------------------------------------------------------------------------------------------
do
    local never = { petbattle = true, vehicleui = true, overridebar = true, possessbar = true, canexitvehicle = true,
        extrabar = true, bonusbar = false, shapeshift = true, flying = true, flyable = true, advflyable = true }

    local function cleanBracket(inner)
        local keep, dropped = {}, false
        for condition in string.gfind(inner, "[^,]+") do
            local trimmed = string.gsub(condition, "^%s*(.-)%s*$", "%1")
            local _, _, word = string.find(trimmed, "^([%a]+)")
            word = word and string.lower(word) or ""
            if never[word] then
                dropped = true
            elseif string.sub(word, 1, 2) == "no" and never[string.sub(word, 3)] then
                -- always true: leave it out
            else
                table.insert(keep, trimmed)
            end
        end
        if dropped then return nil end
        return "[" .. table.concat(keep, ",") .. "]"
    end

    local function clean(text)
        if type(text) ~= "string" or not string.find(text, "[", 1, true) then return text end
        local out = {}
        for clause in string.gfind(text, "[^;]+") do
            local alive = true
            local rebuilt = string.gsub(clause, "%[([^%]]*)%]", function(inner)
                local fixed = cleanBracket(inner)
                if not fixed then alive = false return "" end
                return fixed
            end)
            if alive then table.insert(out, rebuilt) end
        end
        return table.concat(out, ";")
    end
    GW.VanillaCleanConditions = clean

    if RegisterStateDriver then
        local original = RegisterStateDriver
        RegisterStateDriver = function(frame, state, values, ...) return original(frame, state, clean(values), ...) end
    end
    if RegisterAttributeDriver then
        local original = RegisterAttributeDriver
        RegisterAttributeDriver = function(frame, attribute, values, ...) return original(frame, attribute, clean(values), ...) end
    end
    if SecureCmdOptionParse then
        local original = SecureCmdOptionParse
        SecureCmdOptionParse = function(options, ...) return original(clean(options), ...) end
    end
end

-- core\API\api.lua keeps a local copy of C_RestrictedActions.GetAddOnRestrictionState (Midnight); never restricted here
do
    local t = ns("C_RestrictedActions")
    if t.GetAddOnRestrictionState == nil or t.GetAddOnRestrictionState == noop then
        t.GetAddOnRestrictionState = function() return 0 end
    end
end

---------------------------------------------------------------------------------------------------
-- money frames: the 1.12 functions take no frame argument (they use `this`) and find the coin buttons by the
-- frame's name; the modern code passes the frame and also uses unnamed frames. Bridge both; an unnamed money
-- frame has no coin buttons to update on 1.12 and is left alone.
---------------------------------------------------------------------------------------------------
do
    local function withThis(frame, func, ...)
        local old = this
        this = frame
        local ok, err = pcall(func, ...)
        this = old
        if not ok then error(err, 0) end
    end

    -- other 1.12 FrameXML handlers that read `this` but are called with the frame by the modern code
    for _, name in ipairs({ "Model_OnLoad", "Model_OnUpdate", "Model_RotateLeft", "Model_RotateRight" }) do
        local original = _G[name]
        if type(original) == "function" then
            _G[name] = function(frame, ...)
                if type(frame) == "table" and frame ~= this then
                    return withThis(frame, original, frame, ...)
                end
                return original(frame, ...)
            end
        end
    end

    local setType = MoneyFrame_SetType
    if setType then
        MoneyFrame_SetType = function(a, b)
            if type(a) == "table" then
                if not a:GetName() then
                    a.moneyType = b
                    a.info = MoneyTypeInfo and MoneyTypeInfo[b]
                    return
                end
                return withThis(a, setType, b)
            end
            return setType(a)
        end
    end

    local updateMoney = MoneyFrame_UpdateMoney
    if updateMoney then
        MoneyFrame_UpdateMoney = function(frame)
            if type(frame) == "table" then
                if not frame:GetName() then return end
                return withThis(frame, updateMoney)
            end
            return updateMoney()
        end
    end

    local update = MoneyFrame_Update
    if update then
        MoneyFrame_Update = function(frame, money, ...)
            if type(frame) == "table" then
                frame = frame:GetName()
                if not frame then return end
            end
            return update(frame, money)
        end
    end

    local smallOnLoad = SmallMoneyFrame_OnLoad
    if smallOnLoad then
        SmallMoneyFrame_OnLoad = function(frame)
            frame = frame or this
            if not frame then return end
            if not frame:GetName() then
                frame.small = 1
                return
            end
            return withThis(frame, smallOnLoad)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- CVars: the modern helpers, and SetCVar tolerating CVars this client does not have (autoQuestWatch, ...)
---------------------------------------------------------------------------------------------------
-- settings that are CVars on later clients and UI variables (saved Lua globals) on 1.12. GetCVar of an unknown
-- CVar returns nothing at all on 1.12, so the quest tracker's "autoQuestWatch" checks matched neither "0" nor "1"
do
    local uiVariables = { autoQuestWatch = "AUTO_QUEST_WATCH" }
    local getCVar, setCVar = GetCVar, SetCVar
    GetCVar = function(name)
        local variable = uiVariables[name]
        if variable and _G[variable] ~= nil then
            return tostring(_G[variable])
        end
        return getCVar(name)
    end
    SetCVar = function(name, value, a, b)
        local variable = uiVariables[name]
        if variable and _G[variable] ~= nil then
            _G[variable] = tostring(value)
            return
        end
        return setCVar(name, value, a, b)
    end
end
def("GetCVarBool", function(name)
    local value = GetCVar(name)
    return value == "1" or value == 1 or value == true
end)
do
    local t = ns("C_CVar")
    member(t, "GetCVar", GetCVar)
    member(t, "SetCVar", function(name, value) return SetCVar(name, value) end)
    member(t, "GetCVarBool", GetCVarBool)
    member(t, "GetCVarDefault", GetCVarDefault or function() return nil end)
    member(t, "RegisterCVar", RegisterCVar or noop)

    local setCVar = SetCVar
    SetCVar = function(name, value, a, b)
        local ok, err = pcall(setCVar, name, value, a, b)
        if not ok and not string.find(tostring(err), "Couldn't find CVar", 1, true) then
            error(err, 2)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- spell book: the Era names over the 1.12 slot functions
---------------------------------------------------------------------------------------------------
local function slotSpellID(index, book)
    -- ClassicAPI: name, rank, icon, cost, isFunnel, powerType, castTime, minRange, maxRange, spellID
    return (select(10, GetSpellInfo(index, book)))
end
def("GetSpellBookItemName", function(index, book)
    local name, rank = GetSpellName(index, book)
    return name, rank, slotSpellID(index, book)
end)
def("GetSpellBookItemTexture", function(index, book) return GetSpellTexture(index, book) end)
-- generated.lua would make this a no-op: dragging a spell out of the GW spell book picked up nothing
def("PickupSpellBookItem", function(index, book) return PickupSpell(index, book) end)
def("GetSpellBookItemInfo", function(index, book)
    local name = GetSpellName(index, book)
    if not name then return nil end
    if IsPassiveSpell(index, book) then
        return "SPELL", slotSpellID(index, book)
    end
    return "SPELL", slotSpellID(index, book)
end)
def("GetSpellAvailableLevel", function() return nil end)
do
    local isPassive = IsPassiveSpell
    if isPassive then
        IsPassiveSpell = function(a, b)
            if a == nil then return nil end
            return isPassive(a, b)
        end
    end
end

-- talent preview (Wrath+) does not exist: nothing is ever previewed
def("GetGroupPreviewTalentPointsSpent", function() return 0 end)

---------------------------------------------------------------------------------------------------
-- hooksecurefunc on a 1.12 FrameXML handler: Blizzard calls those without arguments and passes the frame in
-- `this` (PaperDollItemSlotButton_Update(), ...). The modern hooks expect the frame as their first argument.
---------------------------------------------------------------------------------------------------
do
    local hook = hooksecurefunc
    hooksecurefunc = function(a, b, c)
        if type(a) == "string" and type(b) == "function" and string.find(a, "_") then
            local handler = b
            if a == "FCF_DockUpdate" or a == "FCF_OnUpdate" then
                -- no frame argument at all: a frame lookup made the hook bail out (GW2's dock styling never
                -- ran) and raised from FCF_GetCurrentChatFrame without an open dropdown
                return hook(a, handler)
            end
            if string.sub(a, 1, 4) == "FCF_" then
                -- 1.12's chat window functions take the frame as an optional argument and fall back to the
                -- current chat frame; the modern hooks always expect the frame
                return hook(a, function(frame, ...)
                    if frame == nil and FCF_GetCurrentChatFrame then
                        -- it reads the open dropdown menu and raises when there is none
                        local ok, current = pcall(FCF_GetCurrentChatFrame)
                        frame = ok and current or nil
                    end
                    if frame == nil then return end
                    return handler(frame, ...)
                end)
            end
            if a == "PanelTemplates_TabResize" then
                -- 1.12 order (padding, tab, ...) from Blizzard's callers; the modern hook wants (tab, padding, ...)
                return hook(a, function(x, y, ...)
                    if type(x) ~= "table" and type(y) == "table" then
                        return handler(y, x, ...)
                    end
                    if type(x) ~= "table" and y == nil then
                        -- PanelTemplates_TabResize(padding): 1.12 falls back to `this` for the tab
                        if type(this) ~= "table" then return end
                        return handler(this, x)
                    end
                    return handler(x, y, ...)
                end)
            end
            if a == "PaperDollItemSlotButton_Update" then
                -- 1.12: PaperDollItemSlotButton_Update(cooldownOnly) with the slot button in `this`
                return hook(a, function(x)
                    if type(x) == "table" then return handler(x) end
                    if type(this) == "table" then return handler(this) end
                end)
            end
            return hook(a, function(...)
                if select("#", ...) == 0 and this ~= nil then
                    return handler(this)
                end
                return handler(...)
            end)
        end
        return hook(a, b, c)
    end
end

---------------------------------------------------------------------------------------------------
-- talent trees: Era reads them through C_SpecializationInfo.GetSpecializationInfo(tab, isInspect, isPet,
-- target, sex, group) -> id, name, description, icon, role, primaryStat, pointsSpent, background, previewPoints
---------------------------------------------------------------------------------------------------
do
    local t = C_SpecializationInfo
    if type(t) == "table" and rawget(t, "GetSpecializationInfo") == nil then
        t.GetSpecializationInfo = function(tab, isInspect, isPet)
            if type(tab) ~= "number" then return nil end
            local name, icon, pointsSpent, background = GetTalentTabInfo(tab, isInspect, isPet)
            if not name then return nil end
            return tab, name, "", icon, "NONE", nil, pointsSpent or 0, background, 0
        end
        t.GetNumSpecializationsForClassID = function() return GetNumTalentTabs() end
        t.GetNumSpecializations = function() return GetNumTalentTabs() end
    end
    -- the talent window compares the open group with the active one: without a value every talent showed
    -- locked and a click did not learn
    if type(t) == "table" and rawget(t, "GetActiveSpecGroup") == nil then
        t.GetActiveSpecGroup = function() return 1 end
    end
end

-- bag item border colours by quality (Era global table)
if type(BAG_ITEM_QUALITY_COLORS) ~= "table" then
    BAG_ITEM_QUALITY_COLORS = {}
    for quality = 0, 8 do
        local r, g, b = GetItemQualityColor(quality)
        if quality == 8 then r, g, b = 0, 0.8, 1 end -- the WoW Token colour, used by the keyring
        if r then
            BAG_ITEM_QUALITY_COLORS[quality] = CreateColor and CreateColor(r, g, b, 1) or { r = r, g = g, b = b, a = 1 }
        end
    end
end

-- combat log: the modern namespace name of ClassicAPI's CombatLogGetCurrentEventInfo
do
    local t = ns("C_CombatLog")
    if CombatLogGetCurrentEventInfo and (t.GetCurrentEventInfo == nil or t.GetCurrentEventInfo == noop) then
        t.GetCurrentEventInfo = CombatLogGetCurrentEventInfo
    end
end

-- GW2 UI reads the player's level, name, guid ... once while its files load; on 1.12 some of them are not set
-- yet at that point (the level reads 0). Refresh them before GW2 UI's own login handler runs (this frame is
-- registered first, so it is called first).
do
    local refresh = CreateFrame("Frame")
    refresh:RegisterEvent("PLAYER_LOGIN")
    refresh:RegisterEvent("PLAYER_ENTERING_WORLD")
    refresh:SetScript("OnEvent", function()
        GW.mylevel = UnitLevel("player")
        GW.myname = UnitName("player")
        GW.myrealm = GetRealmName()
        GW.myguid = UnitGUID and UnitGUID("player") or GW.myguid
        GW.mysex = UnitSex("player")
        GW.myfaction, GW.myLocalizedFaction = UnitFactionGroup("player")
        GW.myLocalizedRace, GW.myrace = UnitRace("player")
    end)
end

-- the quest/gossip giver is "questnpc" on Era and "npc" on 1.12, which errors on the unknown token
do
    local function remap(func)
        if type(func) ~= "function" then return func end
        return function(unit, ...)
            if unit == "questnpc" then unit = "npc" end
            return func(unit, ...)
        end
    end
    for _, name in ipairs({ "UnitExists", "UnitName", "UnitGUID", "UnitLevel", "UnitClass", "UnitRace", "UnitSex",
        "UnitIsPlayer", "UnitIsDead", "UnitReaction", "UnitCreatureType", "UnitFactionGroup" }) do
        _G[name] = remap(_G[name])
    end
end

-- UnitClass: 1.12 returns no class ID (3rd value)
do
    local CLASS_IDS = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
    local unitClass = UnitClass
    UnitClass = function(unit)
        local localized, token, id = unitClass(unit)
        if id == nil and token then id = CLASS_IDS[token] end
        return localized, token, id
    end
    GW.myLocalizedClass, GW.myclass, GW.myClassID = UnitClass("player")
end

-- friendship reputations (Mists+) do not exist: every faction is a plain one
do
    local t = ns("C_GossipInfo")
    if t.GetFriendshipReputation == nil or t.GetFriendshipReputation == noop then
        t.GetFriendshipReputation = function() return { friendshipFactionID = 0 } end
    end
    if t.GetFriendshipReputationRanks == nil or t.GetFriendshipReputationRanks == noop then
        t.GetFriendshipReputationRanks = function() return { currentLevel = 0, maxLevel = 0 } end
    end
end

def("LE_ITEM_QUALITY_WOW_TOKEN", 8)

---------------------------------------------------------------------------------------------------
-- stances: 1.12 GetShapeshiftFormInfo(i) -> texture, name, isActive, isCastable; the modern client returns
-- texture, isActive, isCastable, spellID. The spell id comes from the spellbook entry with the form's name.
---------------------------------------------------------------------------------------------------
do
    local original = GetShapeshiftFormInfo
    local function spellIDByName(name)
        if type(name) ~= "string" or not GetNumSpellTabs then return nil end
        for tab = 1, GetNumSpellTabs() do
            local _, _, offset, count = GetSpellTabInfo(tab)
            for index = (offset or 0) + 1, (offset or 0) + (count or 0) do
                if GetSpellName(index, BOOKTYPE_SPELL or "spell") == name then
                    return (select(10, GetSpellInfo(index, BOOKTYPE_SPELL or "spell")))
                end
            end
        end
    end
    if original then
        GetShapeshiftFormInfo = function(index)
            local texture, second, third, fourth = original(index)
            if type(second) == "string" then
                return texture, third and true or false, fourth and true or false, spellIDByName(second)
            end
            return texture, second, third, fourth
        end
    end
end

-- 1.12's SecondsToTime errors on nil (UIParent.lua: floor(nil)); the modern one is called with values that can
-- still be unknown (a cooldown or a timer that has not started)
do
    local secondsToTime = SecondsToTime
    if secondsToTime then
        SecondsToTime = function(seconds, ...)
            if type(seconds) ~= "number" then return "" end
            return secondsToTime(seconds, ...)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- talents: Era reads a talent through C_SpecializationInfo.GetTalentInfo({specializationIndex, talentIndex,
-- isInspect, isPet, groupIndex}) -> table; 1.12 has GetTalentInfo(tab, index) -> name, icon, tier, column,
-- rank, maxRank, isExceptional, meetsPrereq. Prereqs come in fours on Era (tier, column, learnable,
-- preview learnable), in threes on 1.12. 1.12 has no talent ids: tab * 1000 + index stands in for one.
---------------------------------------------------------------------------------------------------
do
    local t = C_SpecializationInfo
    local getTalentInfo = GetTalentInfo
    if type(t) == "table" and getTalentInfo then
        t.GetTalentInfo = function(query)
            if type(query) ~= "table" then return nil end
            local tab, index = query.specializationIndex, query.talentIndex
            if type(tab) ~= "number" or type(index) ~= "number" then return nil end
            local name, icon, tier, column, rank, maxRank, isExceptional, meetsPrereq = getTalentInfo(tab, index)
            if not name then return nil end
            return {
                talentID = tab * 1000 + index,
                name = name,
                icon = icon,
                tier = tier,
                column = column,
                rank = rank or 0,
                previewRank = rank or 0,
                maxRank = maxRank or 1,
                isExceptional = isExceptional and true or false,
                meetsPrereq = meetsPrereq and true or false,
                meetsPreviewPrereq = meetsPrereq and true or false,
                spellID = 0,
            }
        end
    end

    local getPrereqs = GetTalentPrereqs
    if getPrereqs then
        GetTalentPrereqs = function(tab, index, isInspect, isPet, group)
            local r = { getPrereqs(tab, index) }
            local out = {}
            for i = 1, table.getn(r), 3 do
                table.insert(out, r[i])
                table.insert(out, r[i + 1])
                table.insert(out, r[i + 2])
                table.insert(out, r[i + 2])
            end
            return unpack(out)
        end
    end

    -- GameTooltip:SetTalent(talentID) on Era, (tab, index) on 1.12
    if GameTooltip and GameTooltip.SetTalent then
        local setTalent = GameTooltip.SetTalent
        GameTooltip.SetTalent = function(self, id, second, ...)
            if type(id) == "number" and id >= 1000 and (second == nil or type(second) == "boolean") then
                return setTalent(self, math.floor(id / 1000), math.mod(id, 1000))
            end
            return setTalent(self, id, second, ...)
        end
    end

    -- points per talent tier (Era GlobalStrings constants)
    if PLAYER_TALENTS_PER_TIER == nil then PLAYER_TALENTS_PER_TIER = 5 end
    if PET_TALENTS_PER_TIER == nil then PET_TALENTS_PER_TIER = 3 end

    -- the talent link of a rank: Era GetTalentLink(tab, index, ...); 1.12 has none
    if GetTalentLink == nil then
        GetTalentLink = function() return nil end
    end
end

-- labels of the group manager that 1.12 has no GlobalStrings for
if CHAT_LEAVE == nil then CHAT_LEAVE = "Leave" end
if ROLE_POLL == nil then ROLE_POLL = "Role Check" end

-- 1.12 GetNetStats returns in, out, latency; Era returns in, out, home latency, world latency
do
    local getNetStats = GetNetStats
    if getNetStats then
        GetNetStats = function()
            local bandIn, bandOut, home, world = getNetStats()
            home = home or 0
            return bandIn or 0, bandOut or 0, home, world or home
        end
    end
end

-- ClassicAPI (since 2026-11-24) throws on a missing quest id; Era returns nil, which several callers rely on
if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
    local getLogIndex = C_QuestLog.GetLogIndexForQuestID
    C_QuestLog.GetLogIndexForQuestID = function(questID)
        if type(questID) ~= "number" then return nil end
        return getLogIndex(questID)
    end
end

-- bag search: modern clients filter the container api (info.isFiltered) after SetItemSearch and fire
-- INVENTORY_SEARCH_UPDATE; 1.12 has neither, so the query is kept here and matched on the item name
do
    local query = ""

    local function refreshSearch()
        for _, name in ipairs({ "GwBagFrame", "GwBankFrame" }) do
            local f = _G[name]
            if f and f.ItemFrame and f.ItemFrame.Containers and GW.UpdateOwnContainerSearchResults then
                for _, cf in pairs(f.ItemFrame.Containers) do
                    GW.UpdateOwnContainerSearchResults(cf)
                end
            end
        end
    end

    if SetItemSearch == nil then
        SetItemSearch = function(text)
            text = string.lower(text or "")
            text = string.gsub(text, "^%s+", "")
            text = string.gsub(text, "%s+$", "")
            if text == query then return end
            query = text
            refreshSearch()
        end
    end

    -- called by BagSearchBoxTemplate (Compat/templates.xml)
    function GW2_UI_VanillaBagSearch(box)
        if box and box.GetText then
            SetItemSearch(box:GetText())
        end
    end

    if C_Container and C_Container.GetContainerItemInfo then
        local getInfo = C_Container.GetContainerItemInfo
        C_Container.GetContainerItemInfo = function(bagID, slotID)
            local info = getInfo(bagID, slotID)
            -- always written: ClassicAPI may hand back a reused table that still carries the last result
            if info then info.isFiltered = false end
            if info and query ~= "" then
                local link = info.hyperlink
                local name = link and select(3, string.find(link, "%[(.-)%]"))
                if not name and info.itemID and GetItemInfo then
                    name = GetItemInfo(info.itemID)
                end
                info.isFiltered = not (name and string.find(string.lower(name), query, 1, true))
            end
            return info
        end
    end
end

-- ClassicAPI's C_Reputation.GetFactionDataByIndex reports every header as isHeader = false and returns nothing
-- for a header without a faction id ("Other"). 1.12's GetFactionInfo has the header flags (9th to 11th value:
-- isHeader, isCollapsed, isWatched), so they are taken from there. 1.12 headers have no nested headers and show
-- no bar, like Blizzards 1.12 reputation frame
if C_Reputation and C_Reputation.GetFactionDataByIndex and GetFactionInfo then
    local getData = C_Reputation.GetFactionDataByIndex
    C_Reputation.GetFactionDataByIndex = function(factionIndex)
        local data = getData(factionIndex)
        local name, description, standingID, barMin, barMax, barValue, atWarWith, canToggleAtWar, isHeader,
            isCollapsed, isWatched = GetFactionInfo(factionIndex)
        if not name then return data end
        if not data then
            data = {
                name = name, description = description or "", reaction = standingID or 0,
                currentReactionThreshold = barMin or 0, nextReactionThreshold = barMax or 0, currentStanding = barValue or 0,
                atWarWith = atWarWith and true or false, canToggleAtWar = canToggleAtWar and true or false,
                hasBonusRepGain = false, isAccountWide = false, isChild = false,
            }
        end
        data.isHeader = isHeader and true or false
        data.isCollapsed = isCollapsed and true or false
        data.isWatched = isWatched and true or false
        if data.isHeader then
            data.isChild = false
            data.isHeaderWithRep = false
            data.canSetInactive = false
        end
        return data
    end
end

-- modern namespaced names of 1.12 globals that ClassicAPI does not provide. Shared code reads them as
-- "C_X and C_X.Name or LegacyName" at load time, and generated.lua would otherwise fill the namespace with a
-- no-op, so the 1.12 function is set here (before generated.lua) and the fallback still works
do
    local legacy = {
        { "C_Reputation", "SetWatchedFactionByIndex", "SetWatchedFactionIndex" },
        { "C_Reputation", "ExpandAllFactionHeaders", "ExpandAllFactionHeaders" },
        { "C_Reputation", "ToggleFactionAtWar", "FactionToggleAtWar" },
        { "C_PaperDollInfo", "GetInventorySlotInfo", "GetInventorySlotInfo" },
    }
    for _, entry in ipairs(legacy) do
        local fn = _G[entry[3]]
        if fn then
            local ns = _G[entry[1]]
            if type(ns) ~= "table" then
                ns = {}
                _G[entry[1]] = ns
            end
            if ns[entry[2]] == nil then
                ns[entry[2]] = fn
            end
        end
    end
end

-- Era returns a table from C_QuestLog.GetQuestTagInfo; the global returns tagID, tagName
if C_QuestLog and C_QuestLog.GetQuestTagInfo == nil and GetQuestTagInfo then
    C_QuestLog.GetQuestTagInfo = function(questID)
        local tagID, tagName = GetQuestTagInfo(questID)
        if tagID then
            return { tagID = tagID, tagName = tagName }
        end
    end
end

-- 1.12 GetQuestLogTitle returns title, level, tag, isHeader, isCollapsed, isComplete; Era adds frequency and the
-- quest id as the 7th and 8th value, which the tracker, the quest log skin and the tooltip ids read
if GetQuestLogTitle and C_QuestLog and C_QuestLog.GetQuestIDForLogIndex then
    local getTitle = GetQuestLogTitle
    local getQuestID = C_QuestLog.GetQuestIDForLogIndex
    GetQuestLogTitle = function(index)
        local title, level, tag, isHeader, isCollapsed, isComplete, frequency, questID = getTitle(index)
        if title and questID == nil and not isHeader then
            questID = getQuestID(index)
        end
        return title, level, tag, isHeader, isCollapsed, isComplete, frequency, questID
    end
end

---------------------------------------------------------------------------------------------------
-- C_QuestLog over the 1.12 quest log functions, for the members ClassicAPI does not have (generated.lua would
-- make them no-ops: the tracker then has no objectives, completion or required money)
---------------------------------------------------------------------------------------------------
do
    local C = ns("C_QuestLog")
    local logIndexFor = C.GetLogIndexForQuestID

    -- 1.12 GetQuestLogRequiredMoney reads the selected quest and ignores an index
    if GetQuestLogRequiredMoney and GetQuestLogSelection and SelectQuestLogEntry then
        local getMoney = GetQuestLogRequiredMoney
        GetQuestLogRequiredMoney = function(index)
            local selected = GetQuestLogSelection()
            if not index or index == selected then
                return getMoney() or 0
            end
            SelectQuestLogEntry(index)
            local money = getMoney() or 0
            SelectQuestLogEntry(selected)
            return money
        end
    end

    member(C, "GetQuestObjectives", function(questID)
        local index = logIndexFor and logIndexFor(questID)
        if not index then return {} end
        local objectives = {}
        for i = 1, GetNumQuestLeaderBoards(index) or 0 do
            local text, objectiveType, finished = GetQuestLogLeaderBoard(i, index)
            local _, _, have, need = string.find(text or "", "(%d+)%s*/%s*(%d+)")
            objectives[i] = {
                text = text, type = objectiveType, finished = finished and true or false,
                numFulfilled = tonumber(have) or (finished and 1 or 0), numRequired = tonumber(need) or 1,
            }
        end
        return objectives
    end)
    member(C, "IsComplete", function(questID)
        local index = logIndexFor and logIndexFor(questID)
        return index ~= nil and select(6, GetQuestLogTitle(index)) == 1
    end)
    member(C, "GetRequiredMoney", function(questID)
        local index = logIndexFor and logIndexFor(questID)
        return index and GetQuestLogRequiredMoney(index) or 0
    end)
    member(C, "GetNumQuestLogEntries", function() return GetNumQuestLogEntries() end)
    member(C, "GetNumQuestWatches", function() return GetNumQuestWatches() end)
    member(C, "GetSelectedQuest", function()
        local index = GetQuestLogSelection and GetQuestLogSelection()
        return index and index > 0 and select(8, GetQuestLogTitle(index)) or nil
    end)
    member(C, "ShouldShowQuestRewards", function() return true end)
end

-- 1.12 SetTrainerServiceTypeFilter takes 1/0 for on/off; a boolean errors ("Missing on/off parameter")
if SetTrainerServiceTypeFilter then
    local setFilter = SetTrainerServiceTypeFilter
    SetTrainerServiceTypeFilter = function(filterType, on, exclusive)
        if on == true then on = 1 elseif on == false or on == nil then on = 0 end
        return setFilter(filterType, on, exclusive)
    end
end
