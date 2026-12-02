-- fake game state for the smoke test
local H = WOWHARNESS
local function ret(...) local a, n = { ... }, select("#", ...); return function() return unpack(a, 1, n) end end
local W = {
    GetBuildInfo = ret("1.12.1", "5875", "Sep 19 2006"),
    GetLocale = ret("enUS"),
    UnitClass = function(u) return "Warrior", "WARRIOR", 1 end,
    UnitRace = ret("Human", "Human", 1),
    UnitName = function(u) if u == "player" then return "Tester" end end,
    GetUnitName = function(u) if u == "player" then return "Tester" end end,
    GetRealmName = ret("Realm"),
    UnitSex = ret(2),
    UnitLevel = ret(60),
    UnitFactionGroup = ret("Alliance", "Alliance"),
    UnitGUID = function(u) if u == "player" then return "0x0000000000000001" end end,
    GetPhysicalScreenSize = ret(1920, 1080),
    GetScreenWidth = ret(1365), GetScreenHeight = ret(768),
    GetScreenResolutions = ret("1920x1080"), GetCurrentResolution = ret(1),
    GetCVar = function(n) if n == "gxResolution" then return "1920x1080" end if n == "uiScale" then return "1" end return "1" end,
    GetCVarBool = ret(true), GetCVarDefault = ret("1"),
    GetFramerate = ret(60),
    UnitHealth = ret(100), UnitHealthMax = ret(100), UnitMana = ret(100), UnitManaMax = ret(100),
    UnitPower = ret(100), UnitPowerMax = ret(100), UnitPowerType = ret(1, "RAGE"),
    UnitExists = function(u) return u == "player" end,
    UnitIsUnit = function(a, b) return a == b end,
    UnitIsPlayer = function(u) return u == "player" end,
    UnitIsConnected = ret(true), UnitIsVisible = ret(true),
    UnitXP = ret(10), UnitXPMax = ret(100),
    GetNumPartyMembers = ret(0), GetNumRaidMembers = ret(0),
    GetInventorySlotInfo = ret(1, "Interface\\PaperDoll\\UI-PaperDoll-Slot-Head"),
    GetNumSkillLines = ret(0), GetNumFactions = ret(0), GetMoney = ret(0),
    GetContainerNumSlots = ret(16), GetNumShapeshiftForms = ret(0),
    GetNumAddOns = ret(1), GetAddOnInfo = ret("GW2_UI", "GW2 UI", "", true, true),
    GetAddOnMetadata = function(a, f) if f == "Version" then return "12.1.9" end if f == "Title" then return "|cffffedbaGW2 UI|r |cFF888888Vanilla|r" end end,
    IsAddOnLoaded = function(n) return n == "GW2_UI" end,
    GetGameTime = ret(12, 0), GetNumQuestLogEntries = ret(0, 0),
    GetRealZoneText = ret("Elwynn Forest"), GetZoneText = ret("Elwynn Forest"), GetMinimapZoneText = ret("Goldshire"), GetSubZoneText = ret(""),
    GetNetStats = ret(0, 0, 50), InCombatLockdown = ret(false), HasAction = ret(false),
    GetCursorPosition = ret(0, 0), UnitAffectingCombat = ret(false), UnitIsDeadOrGhost = ret(false), UnitIsDead = ret(false), UnitIsGhost = ret(false),
    IsInInstance = ret(false, "none"), GetInstanceInfo = ret("Azeroth", "none", 0, "", 0, 0, false, 0),
    GetNumTalentTabs = ret(3), GetTalentTabInfo = ret("Arms", "", 0, ""), GetNumTalents = ret(0),
    GetNumBattlefieldScores = ret(0), GetNumFriends = ret(0), GetNumIgnores = ret(0), GetNumGuildMembers = ret(0), GetNumWhoResults = ret(0, 0),
    GetNumSpellTabs = ret(0), GetNumMacros = ret(0, 0), GetNumBindings = ret(0), GetNumQuestWatches = ret(0), GetNumLootItems = ret(0),
    GetNumTrackingTypes = ret(0), GetNumBankSlots = ret(0, false), GetNumPackages = ret(0), GetNumStableSlots = ret(0),
    GetNumBattlefieldStats = ret(0), GetNumWorldStateUI = ret(0), GetNumMapLandmarks = ret(0), GetNumDisplayChannels = ret(0),
    GetNumLanguages = ret(1), GetNumTitles = ret(0), GetMaxPlayerLevel = ret(60), GetExpansionLevel = ret(0), GetClassicExpansionLevel = ret(0),
    GetPlayerMapPosition = ret(0.5, 0.5), GetCurrentMapZone = ret(1), GetCurrentMapContinent = ret(1), GetMapInfo = ret("Elwynn", 1002, 668),
    GetBonusBarOffset = ret(0), GetActionBarToggles = ret(1, 1, 1, 1), GetComboPoints = ret(0),
    GetRestState = ret(1, "Normal", 1), GetXPExhaustion = ret(nil), GetPlayerBuff = ret(-1), GetWeaponEnchantInfo = ret(nil),
    GetMinimapShape = ret("ROUND"), GetShapeshiftForm = ret(0), GetPetActionInfo = ret(nil), GetPVPRankInfo = ret("", 0),
    UnitPVPRank = ret(0), GetHonorCurrency = ret(0), GetArenaCurrency = ret(0), UnitArmor = ret(0, 0, 0, 0, 0), UnitStat = ret(10, 10, 0, 0),
    UnitDamage = ret(1, 2, 1, 2, 0, 0, 1), UnitAttackSpeed = ret(2, nil), UnitAttackPower = ret(10, 0, 0), UnitRangedAttackPower = ret(10, 0, 0),
    UnitRangedDamage = ret(2, 1, 2, 0, 0, 1), UnitAttackBothHands = ret(1, 0, 1, 0), UnitRangedAttack = ret(1, 0), UnitDefense = ret(1, 0), UnitResistance = ret(0, 0, 0, 0),
    GetDodgeChance = ret(5), GetParryChance = ret(5), GetBlockChance = ret(5), GetCritChance = ret(5), GetRangedCritChance = ret(5),
    GetInventoryItemTexture = ret(nil), GetInventoryItemLink = ret(nil), GetInventoryItemQuality = ret(nil), GetInventoryItemCount = ret(0),
    GetInventoryItemCooldown = ret(0, 0, 0), GetInventoryAlertStatus = ret(0), GetContainerItemInfo = ret(nil), GetContainerItemLink = ret(nil),
    GetActionCooldown = ret(0, 0, 0), GetActionCount = ret(0), GetSpellCooldown = ret(0, 0, 0), GetItemCooldown = ret(0, 0, 0),
    GetBindingKey = ret(nil), GetBindingText = function(k) return k or "" end, GetGuildInfo = ret(nil), IsInGuild = ret(false), IsInRaid = ret(false), IsInGroup = ret(false),
    GetLootMethod = ret("freeforall"), GetLootThreshold = ret(2), GetRaidTargetIndex = ret(nil), GetPartyLeaderIndex = ret(0),
    UnitClassification = ret("normal"), UnitCreatureType = ret("Humanoid"), UnitReaction = ret(5), UnitPlayerControlled = ret(true),
    UnitCanAttack = ret(false), UnitCanAssist = ret(true), UnitIsFriend = ret(true), UnitIsEnemy = ret(false), UnitIsPVP = ret(false), UnitIsTapped = ret(false),
    UnitSelectionColor = ret(0, 1, 0, 1), GetWatchedFactionInfo = ret(nil), GetFactionInfo = ret(nil), GetPetExperience = ret(0, 100),
    GetMouseFocus = ret(nil), GetMouseFoci = ret({}), IsShiftKeyDown = ret(false), IsControlKeyDown = ret(false), IsAltKeyDown = ret(false), IsModifierKeyDown = ret(false),
    GetChatWindowInfo = ret("General", 12, 1, 1, 1, 1, 1, 1, 1), GetChatTypeIndex = ret(1), GetChannelList = ret(nil), GetChatWindowMessages = ret(nil), GetChatWindowChannels = ret(nil),
    GetServerTime = ret(1700000000), GetTickTime = ret(0.016), GetTimeCached = ret(1000), IsLoggedIn = ret(true), IsPlayerInWorld = ret(true),
    GetItemQualityColor = function(q) return 1, 1, 1, "|cffffffff" end, GetQuestGreenRange = ret(8), GetQuestDifficultyColor = nil,
    GetMirrorTimerInfo = ret("UNKNOWN", 0, 0, 0, 0, ""), GetMirrorTimerProgress = ret(0), GetSpellTabInfo = ret(nil), GetSpellName = ret(nil),
    GetPlayerTradeMoney = ret(0), GetTargetTradeMoney = ret(0), GetCoinIcon = ret(""), GetAddOnMemoryUsage = ret(100), GetAddOnCPUUsage = ret(0),
    GetNumBattlefields = ret(0), GetBattlefieldStatus = ret("none"), GetMaxBattlefieldID = ret(3), GetBattlefieldInstanceRunTime = ret(0), GetBattlefieldScore = ret(nil),
    GetWorldStateUIInfo = ret(nil), GetZonePVPInfo = ret(nil), GetTrackingTexture = ret(nil), HasPetUI = ret(false), PetHasActionBar = ret(false),
    GetPetHappiness = ret(nil), UnitInRaid = ret(nil), UnitInParty = ret(false), GetRaidRosterInfo = ret(nil), GetPartyMember = ret(nil),
    GetSummonFriendCooldown = ret(0, 0), GetTotemInfo = ret(false, "", 0, 0, nil), UnitCastingInfo = ret(nil), UnitChannelInfo = ret(nil),
    GetContainerNumFreeSlots = ret(16, 0), GetBagName = ret("Backpack"), GetItemInfo = ret(nil), GetSpellInfo = ret(nil), GetSpellTexture = ret(nil),
    GetMapContinents = ret("Kalimdor", "Eastern Kingdoms"), GetMapZones = ret("Elwynn"), GetNumMapOverlays = ret(0),
    GetCorpseMapPosition = ret(0, 0), GetDeathBindMapPosition = ret(0, 0), GetBindLocation = ret("Goldshire"),
    UnitBuff = ret(nil), UnitDebuff = ret(nil), UnitAura = ret(nil), GetQuestLogTitle = ret(nil), GetQuestLogSelection = ret(0), GetQuestTimers = ret(nil),
    GetSpellBonusDamage = ret(0), GetSpellBonusHealing = ret(0), GetSpellCritChance = ret(0), GetTalentInfo = ret(nil), UnitCharacterPoints = ret(0, 0),
    GetDefaultLanguage = ret("Common"), GetLanguageByIndex = ret("Common"), GetGMTicket = ret(nil), GetNumGossipOptions = ret(0),
    GetMerchantNumItems = ret(0), GetRepairAllCost = ret(0, false), CanMerchantRepair = ret(false), GetNumBuybackItems = ret(0),
    GetInboxNumItems = ret(0), HasNewMail = ret(false), GetLatestThreeSenders = ret(nil), GetNumAuctionItems = ret(0, 0),
    GetTrainerServiceTypeFilter = ret(1), GetNumTrainerServices = ret(0), GetNumTradeSkills = ret(0), GetNumCrafts = ret(0),
    UnitOnTaxi = ret(false), IsResting = ret(false), IsMounted = ret(false), IsStealthed = ret(false), IsSwimming = ret(false), IsFalling = ret(false), IsIndoors = ret(false),
    GetAverageItemLevel = ret(60, 60), GetUnitSpeed = ret(0, 7, 7, 4.5), GetPlayerFacing = ret(0), UnitPosition = ret(0, 0, 0, 0),
    UnitIsAFK = ret(false), UnitIsDND = ret(false), UnitIsFeignDeath = ret(false), UnitInRange = ret(true, true), UnitClassBase = ret("WARRIOR", 1),
    IsUsableAction = ret(false, false), IsActionInRange = ret(nil), IsAttackAction = ret(false), IsCurrentAction = ret(false), IsAutoRepeatAction = ret(false),
    GetActionTexture = ret(nil), GetActionText = ret(nil), GetActionInfo = ret(nil), IsConsumableAction = ret(false), IsStackableAction = ret(false), IsEquippedAction = ret(false),
    GetMultiCastTotemSpells = ret(nil), GetNumFrames = ret(0), EnumerateFrames = ret(nil), GetCurrentKeyBoardFocus = ret(nil),
    UnitDetailedThreatSituation = nil, GetRuneCooldown = nil,
    GetDifficultyColor = function() return { r = 1, g = 1, b = 0, font = GameFontNormal } end,
    UnitPVPName = ret("Tester"), GetPVPDesired = ret(false), GetPVPTimer = ret(0), IsPVPTimerRunning = ret(false),
    GetAutoCompleteResults = ret({}), GetKeyRingSize = ret(0), HasKey = ret(false), GetNumSavedInstances = ret(0),
    GetNumCompanions = ret(0), GetReadyCheckStatus = nil, GetCurrentMapAreaID = ret(1429), GetTaxiBenchmarkMode = ret(nil),
    GetNumPartySpirits = ret(0), CheckInbox = ret(nil), GetGuildRosterMOTD = ret(""), GetGuildRosterShowOffline = ret(false), GetGuildRosterSelection = ret(0),
    GetPetIcon = ret(nil), GetStablePetInfo = ret(nil), GetBillingTimeRested = ret(nil), PartialPlayTime = ret(false), NoPlayTime = ret(false),
    GetSelectedSkill = ret(0), GetSelectedFaction = ret(0), GetSelectedBattlefield = ret(0), GetWhoInfo = ret(nil), GetFriendInfo = ret(nil),
    GetRealNumPartyMembers = ret(0), GetRealNumRaidMembers = ret(0), GetNumSubgroupMembers = nil, GetNumGroupMembers = nil,
    UnitIsCharmed = ret(false), UnitIsCorpse = ret(false), UnitIsPartyLeader = ret(false), IsPartyLeader = ret(false), IsRaidLeader = ret(false), IsRaidOfficer = ret(false),
    UnitIsTappedByPlayer = ret(false), UnitIsCivilian = ret(false), UnitIsPlusMob = ret(false), UnitManaRegen = ret(0, 0), GetManaRegen = nil,
    UnitIsPVPFreeForAll = ret(false), GetLootRollItemInfo = ret(nil), GetScreenDPIScale = nil,
    UnitTokenFromGUID = ret(nil), UnitIsPossessed = ret(false), UnitHasIncomingResurrection = ret(false), UnitCreatureFamily = ret(nil),
    GetBattlefieldEstimatedWaitTime = ret(0), GetBattlefieldTimeWaited = ret(0), GetBattlefieldPortExpiration = ret(0),
    CursorHasItem = ret(false), CursorHasSpell = ret(false), CursorHasMoney = ret(false), GetCursorInfo = ret(nil), SpellIsTargeting = ret(false),
    GetBindingAction = ret(""), GetCurrentBindingSet = ret(1), GetBinding = ret(nil),
    IsQuestWatched = ret(false), GetQuestLogLeaderBoard = ret(nil), GetNumQuestLeaderBoards = ret(0), GetQuestIndexForWatch = ret(nil),
    GetPetActionCooldown = ret(0, 0, 0), GetPetActionsUsable = ret(false), GetShapeshiftFormInfo = ret(nil), GetShapeshiftFormCooldown = ret(0, 0, 0),
    UnitRangedAttackPower = ret(0, 0, 0), GetCombatRating = nil, GetExpertise = nil, ComputePetBonus = nil,
    IsTrialAccount = nil, IsVeteranTrialAccount = nil, IsMacClient = ret(false), IsWindowsClient = ret(true), IsLinuxClient = ret(false), IsTestBuild = nil, IsPublicBuild = nil,
    GetActiveTalentGroup = nil, GetNumGlyphSockets = nil,
    UnitPlayerOrPetInParty = ret(false), UnitPlayerOrPetInRaid = ret(false), GetGameMessageInfo = nil,
    GetGuildRosterInfo = ret(nil), GetGuildTabardFileNames = ret(nil), GetGuildFactionGroup = nil, CanEditMOTD = ret(false), CanGuildInvite = ret(false),
    GetNumGuildNews = nil, UnitInBattleground = nil, GetBattlefieldWinner = ret(nil), GetBattlefieldFlagPosition = ret(nil),
    GetTrackedAchievements = nil, GetSuperTrackedQuestID = nil,
    GetPlayerInfoByGUID = ret(nil), GetNumPetitionNames = ret(0), GetCraftDisplaySkillLine = ret(nil), GetTradeSkillLine = ret("UNKNOWN", 0, 0),
    GetSendMailPrice = ret(30), GetSendMailItem = ret(nil), GetInboxHeaderInfo = ret(nil),
}
for k, v in pairs(W) do _G[k] = v end

C_Timer = C_Timer or {}
function C_Timer.After(d, f) table.insert(H.timers, f) end
local Ticker = {}
Ticker.__index = Ticker
function Ticker:Cancel() self.cancelled = true end
function Ticker:IsCancelled() return self.cancelled end
function Ticker:Invoke() end
function C_Timer.NewTimer(d, f)
    local t = setmetatable({}, Ticker)
    table.insert(H.timers, function() if not t.cancelled then f(t) end end)
    return t
end
function C_Timer.NewTicker(d, f, n)
    local t = setmetatable({}, Ticker)
    table.insert(H.timers, function() if not t.cancelled then f(t) end end)
    return t
end

-- permissive object for C-side objects the harness cannot model
local function permissive()
    return setmetatable({}, { __index = function(t, k) return function() end end })
end
C_StringUtil = C_StringUtil or {}
C_StringUtil.CreateNumericRuleFormatter = permissive
C_DurationUtil = C_DurationUtil or {}
C_DurationUtil.CreateDuration = permissive
C_EventUtils = C_EventUtils or {}
C_EventUtils.IsEventValid = function() return true end

RAID_CLASS_COLORS = {}
for _, c in ipairs({ "HUNTER", "WARLOCK", "PRIEST", "PALADIN", "MAGE", "ROGUE", "DRUID", "SHAMAN", "WARRIOR" }) do RAID_CLASS_COLORS[c] = { r = 1, g = 1, b = 1, colorStr = "ffffffff" } end

C_ColorUtil = C_ColorUtil or {}
function C_ColorUtil.GenerateTextColorCode(c) return string.format("ff%02x%02x%02x", (c.r or 1) * 255, (c.g or 1) * 255, (c.b or 1) * 255) end
function C_ColorUtil.WrapTextInColorCode(text, code) return "|c" .. tostring(code) .. tostring(text) .. "|r" end
function C_ColorUtil.WrapTextInColor(text, c) return C_ColorUtil.WrapTextInColorCode(text, C_ColorUtil.GenerateTextColorCode(c)) end

-- stock handlers written for `this`: give them the frame
local function withThis(name)
    local f = _G[name]
    if type(f) == "function" then
        _G[name] = function(self, ...) local old = this; this = self or this; local ok, e = pcall(f, self, ...); this = old; if not ok then error(e, 0) end end
    end
end
for _, n in ipairs({ "SmallMoneyFrame_OnLoad", "MoneyFrame_OnLoad", "Model_OnLoad", "MoneyFrame_SetType", "MoneyFrame_UpdateMoney" }) do withThis(n) end
UnitStat = function() return 10, 10, 0, 0 end
GetCVar = function(n) if n == "gxResolution" then return "1920x1080" end return "1" end
GetNumBindings = function() return 0 end
GetLooseMacroIcons = function() return {} end
GetLooseMacroItemIcons = function() return {} end
GetMacroIcons = function() return {} end
GetMacroItemIcons = function() return {} end

-- EnumerateFrames over every frame-like object the emulator knows
do
    local regionTypes = { Texture = true, FontString = true, MaskTexture = true, Line = true, Font = true, AnimationGroup = true,
        Animation = true, Alpha = true, Translation = true, Scale = true, Rotation = true, Region = true }
    EnumerateFrames = function(prev)
        local list = H.frameList
        if not prev or not list then
            list = {}
            for o, st in pairs(H.S) do
                if not regionTypes[st.type] then list[#list + 1] = o end
            end
            H.frameList = list
            return list[1]
        end
        for i = 1, #list do
            if list[i] == prev then return list[i + 1] end
        end
    end
end
