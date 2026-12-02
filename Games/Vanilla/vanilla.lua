---@class GW2
local GW = select(2, ...)

-- Vanilla 1.12.1 + ClassicAPI: loaded after every other file of the addon.
--
-- The shared code is written for Classic Era. Modules that depend on client features 1.12 simply does not
-- have are switched off here, and every module loader is isolated so that one module failing to start can
-- never take the rest of the interface down with it. Failures are collected and shown with /gw2vanilla.

if not GW.Vanilla then return end

GW.VanillaLoadErrors = {}
GW.VanillaDisabledModules = {}

local function chat(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffedbaGW2 UI|r |cFF888888Vanilla|r: " .. msg)
    end
end

---------------------------------------------------------------------------------------------------
-- modules that cannot work on this client
---------------------------------------------------------------------------------------------------
local unsupported = {
    -- needs SecureAuraHeaderTemplate; the Blizzard buff frame stays in place instead
    LoadPlayerAuras = "player buff/debuff bar (needs SecureAuraHeaderTemplate)",
    -- oUF group headers need SecureGroupHeaderTemplate
    InitializeRaidFrames = "raid/group grid frames (needs SecureGroupHeaderTemplate)",
    -- systems that do not exist in 1.12
    LoadTotemSelectionBar = "multi-cast totem bar",
    LoadEditModeLayout = "edit mode",
    LoadEditModeSkin = "edit mode",
    LoadWorldEventTimer = "world event timers",
    LoadBNToastSkin = "Battle.net toasts",
    LoadCatalogShopSkin = "in-game shop",
    LoadTimeManagerSkin = "time manager",
    LoadSettingsPanelSkin = "settings panel skin",
    LoadAddonListSkin = "addon list skin",
    LoadSoDEngraving = "rune engraving",
    -- 1.12 sets chat options through dropdown menus, it has no chat settings window
    LoadChatConfigSkin = "chat settings window skin (1.12 has no chat settings window)",
    -- the giver and player portraits are CinematicModels, a frame type 1.12 does not have
    LoadImmersiveQuesting = "immersive questing (needs CinematicModel)",
}

for name, reason in pairs(unsupported) do
    if type(GW[name]) == "function" then
        GW[name] = function() end
        GW.VanillaDisabledModules[name] = reason
    end
end

---------------------------------------------------------------------------------------------------
-- isolate module loaders
---------------------------------------------------------------------------------------------------
local unpack = unpack
local function trace(err)
    local stack = debugstack and debugstack(2, 6, 0) or ""
    return tostring(err) .. "\n" .. stack
end

local function protect(name, func)
    return function(...)
        local args, count = { ... }, select("#", ...)
        local results = { xpcall(function() return func(unpack(args, 1, count)) end, trace) }
        if results[1] then
            return unpack(results, 2, table.getn(results))
        end
        local err = tostring(results[2])
        if not GW.VanillaLoadErrors[name] then
            GW.VanillaLoadErrors[name] = err
            GW.VanillaSkippedCount = (GW.VanillaSkippedCount or 0) + 1
            if not GW.VanillaSkipNoticePending then
                GW.VanillaSkipNoticePending = true
                C_Timer.After(5, function()
                    GW.VanillaSkipNoticePending = nil
                    chat(GW.VanillaSkippedCount .. " module(s) could not start on 1.12 and were skipped. |cFF00FF00/gw2vanilla|r lists them.")
                end)
            end
        end
        return nil
    end
end

-- start-up steps called from the login handlers in Core\GW2_ui.lua that do not follow the Load*/…Skin naming
local startupSteps = {
    AddCoordsToWorldMap = true, BuildPrefixValues = true, BuildSettingsWindow = true, CreatePopupFrame = true, CreateRaidCounter = true,
    DisableBlizzardFrames = true, ExtraAB_BossAB_Setup = true, HideGamepadFocusFrames = true, LinkGameMenuButtonForGamepad = true,
    MakeAltPowerBarMovable = true, RemoveOldRaidDebuffsFormProfiles = true, SecureGameMenuLogoutButtons = true,
    SetUpDatabaseForProfileSpecSwitch = true, SetUpExtendedVendor = true, SetupAlertFramePosition = true, SetupVendorJunk = true,
    ShowWelcomePanel = true, SkinAndEnhanceColorPicker = true, SkinMainMenu = true, SkinPossessBar = true, StoreGameMenuButton = true,
    ToggleInterruptAnncouncement = true, UpdateCursorGcdRing = true, UpdateExplorationMapPins = true, UpdateGameMenuNewLabel = true,
    UpdateLootFeed = true, UpdateMapTrail = true, WidgetUISetup = true, FixBlizzardIssues = true,
}

for name, func in pairs(GW) do
    if type(name) == "string" and type(func) == "function" then
        if startupSteps[name] or string.find(name, "^Load%u") or string.find(name, "^Initialize%u") or string.find(name, "Skin$") then
            GW[name] = protect(name, func)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- The two bottom screen-edge corners of the HUD art (Games\Shared\Immersive\hudart.xml) come up as a solid
-- colour texture on 1.12, which paints almost the whole screen green; the same file set from Lua loads fine
-- (/gwv tex). Set their file and mirroring again after the HUD art is built.
---------------------------------------------------------------------------------------------------
local function FixHudEdgeTint()
    local hud = Gw2_HudBackgroud
    if not hud then return end
    local file = "Interface\\AddOns\\GW2_UI\\Textures\\uistuff\\windowcorner"
    local corners = {
        edgeTintBottomCornerLeft = { 0, 1, 1, 0 },
        edgeTintBottomCornerRight = { 1, 0, 1, 0 },
    }
    for key, coords in pairs(corners) do
        local texture = hud[key]
        if texture and texture:GetTexture() == "Solid Texture" then
            texture:SetTexture(file)
            texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            -- still solid: hide it rather than cover the screen
            if texture:GetTexture() == "Solid Texture" then
                texture:Hide()
            end
        end
    end
end

do
    local loadHudArt = GW.LoadHudArt
    if type(loadHudArt) == "function" then
        GW.LoadHudArt = function(...)
            local a, b, c = loadHudArt(...)
            local ok, err = pcall(FixHudEdgeTint)
            if not ok then chat("hud edge fix failed: " .. tostring(err)) end
            return a, b, c
        end
    end
end

-- no edit mode on 1.12. On the other clients the "GW2_Layout" edit mode layout is what lifts the main action bar
-- above the experience bar (Core/API/utils.lua AddGw2Layout); here the bar is anchored the same way directly.
local function PlaceMainActionBar()
    local bar = MainActionBar
    if not (bar and GW.settings and GW.settings.actionbars and GW.settings.actionbars.enabled) then return end
    if not bar.gw_Buttons then return end -- GW2 does not own the bar (action bars module off or failed)
    bar:ClearAllPoints()
    bar:SetPoint("TOP", UIParent, "BOTTOM", 0, 80 * (tonumber(GW.settings.hud.scale) or 1))
end
GW.AddGw2Layout = PlaceMainActionBar

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function()
        local ok, err = pcall(PlaceMainActionBar)
        if not ok then chat("main action bar placement failed: " .. tostring(err)) end
    end)
end

---------------------------------------------------------------------------------------------------
-- minimap player arrow: 1.12 draws it as a model that does not show on GW2 UI's reworked minimap. GW2 UI's
-- own arrow texture is drawn over the minimap's centre instead, turned with the player.
---------------------------------------------------------------------------------------------------
local function AddMinimapArrow()
    if _G.GW2VanillaMinimapArrow or not (Minimap and Minimap.gwMover) or not GetPlayerFacing then return end
    local holder = CreateFrame("Frame", "GW2VanillaMinimapArrow", Minimap)
    holder:SetAllPoints(Minimap)
    holder:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    local arrow = holder:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface/AddOns/GW2_UI/textures/icons/player_arrow")
    arrow:SetWidth(24)
    arrow:SetHeight(24)
    arrow:SetPoint("CENTER", Minimap, "CENTER", 0, 0)
    local last
    holder:SetScript("OnUpdate", function()
        local facing = GetPlayerFacing()
        if facing and facing ~= last and arrow.SetRotation then
            last = facing
            arrow:SetRotation(facing)
        end
    end)
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function()
        local ok, err = pcall(AddMinimapArrow)
        if not ok then chat("minimap arrow failed: " .. tostring(err)) end
    end)
end

---------------------------------------------------------------------------------------------------
-- merchant skin: the 1.12 frame is 512 high with a transparent margin built into its art, Era's is 444 and has
-- its money frame in a money inset. Match Era once the skin has stripped the old art.
---------------------------------------------------------------------------------------------------
do
    local loadMerchantSkin = GW.LoadMerchantFrameSkin
    if type(loadMerchantSkin) == "function" then
        GW.LoadMerchantFrameSkin = function(...)
            loadMerchantSkin(...)
            if MerchantFrame and MerchantFrame.gwHeader and not MerchantFrame.gwVanillaSized then
                MerchantFrame.gwVanillaSized = true
                MerchantFrame:SetHeight(444)
                if MerchantMoneyFrame and MerchantMoneyInset then
                    MerchantMoneyFrame:ClearAllPoints()
                    MerchantMoneyFrame:SetPoint("RIGHT", MerchantMoneyInset, "RIGHT", 6, 0)
                end
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- /gw2vanilla: port status
---------------------------------------------------------------------------------------------------
-- GW2 UI installs its own error handler, which keeps the Lua error window closed; nothing in here may error.
function GW2_VanillaStatus()
    local _, _, _, interface = GetBuildInfo()
    chat("ClassicAPI " .. tostring(CLASSIC_API_VERSION or "?") .. ", client interface " .. tostring(interface or "11200"))
    local any = false
    for name, err in pairs(GW.VanillaLoadErrors) do
        any = true
        chat("|cffff8080" .. tostring(name) .. "|r:")
        -- one chat line per traceback line: a single very long message is cut off by the chat frame
        for line in string.gfind(tostring(err), "[^\n]+") do
            if not string.find(line, "vanilla.lua", 1, true) and not string.find(line, "xpcall", 1, true) then
                chat("   " .. line)
            end
        end
    end
    if not any then
        chat("no module failed to load.")
    end
    local errors = GW.VanillaErrors or {}
    chat(table.getn(errors) .. " Lua error(s) recorded:")
    for i = 1, table.getn(errors) do
        chat("|cffff4040error " .. i .. "|r:")
        for line in string.gfind(tostring(errors[i]), "[^\n]+") do
            chat("   " .. line)
        end
    end
    local list
    for _, reason in pairs(GW.VanillaDisabledModules) do
        list = (list and (list .. "; ") or "") .. reason
    end
    if list then
        chat("not available on 1.12: " .. list)
    end
end

SLASH_GWVANILLA1 = "/gw2vanilla"
SLASH_GWVANILLA2 = "/gwv"
---------------------------------------------------------------------------------------------------
-- /gwv tex: draws one sample of every kind of texture and font the port relies on, labelled, so a single
-- screenshot shows which kinds the client loads (a texture that fails to load is drawn solid green).
---------------------------------------------------------------------------------------------------
local texturePanel
local function ShowTextureTest()
    if texturePanel then
        if texturePanel:IsShown() then texturePanel:Hide() else texturePanel:Show() end
        return
    end
    local base = "Interface\\AddOns\\GW2_UI\\Textures\\"
    local samples = {
        { "A 1024x1024 .png path", base .. "uistuff\\windowcorner.png", true },
        { "B 1024x1024 no ext", base .. "uistuff\\windowcorner", true },
        { "C 1024x1024 .tga", base .. "uistuff\\windowcorner.tga", true },
        { "D 1024x512", base .. "character\\worldmap-background" },
        { "E 512x512", base .. "addonSkins\\details_class_icons" },
        { "F 256x256", base .. "altpower\\arcane-flash" },
        { "G 1024x8", base .. "hud\\expbar-azerite" },
        { "H shipped TGA", base .. "bartextures\\statusbar" },
        { "I Blizzard icon", "Interface\\Icons\\INV_Misc_QuestionMark" },
    }
    local f = CreateFrame("Frame", "GW2_UIVanillaTextureTest", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetWidth(5 * 150 + 20)
    f:SetHeight(2 * 175 + 70)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetTexture(0, 0, 0)
    bg:SetAlpha(0.9)
    f:EnableMouse(true)
    f:SetScript("OnMouseUp", function() f:Hide() end)
    for i = 1, table.getn(samples) do
        local s = samples[i]
        local col, row = math.mod(i - 1, 5), math.floor((i - 1) / 5)
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetWidth(128)
        t:SetHeight(128)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", 10 + col * 150, -10 - row * 175)
        local ok, result
        ok, result = pcall(t.SetTexture, t, s[2])
        local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOP", t, "BOTTOM", 0, -2)
        label:SetWidth(145)
        label:SetText(s[1] .. "\nreturned " .. tostring(ok and result or ("error: " .. tostring(result))))
    end
    -- fonts shipped with the addon
    local fonts = { "menomonia.ttf", "headlines.ttf", "trebuchet_ms.ttf" }
    for i = 1, table.getn(fonts) do
        local fs = f:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(GameFontNormal)
        local ok = fs:SetFont("Interface\\AddOns\\GW2_UI\\Fonts\\" .. fonts[i], 14, "")
        fs:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10 + (i - 1) * 250, 30)
        fs:SetText("J" .. i .. " " .. fonts[i] .. " Abc 123 (" .. tostring(ok) .. ")")
    end
    -- K/L: the question mark icon clipped by a mask texture (K: CreateMaskTexture + AddMaskTexture, L: SetMask);
    -- a working mask shows a circle / a ramp, a failing one shows the full icon
    local masks = {
        { "K mask texture", "Interface/AddOns/GW2_UI/textures/globe/absorb-mask.png" },
        { "L SetMask", "Interface\\AddOns\\GW2_UI\\Textures\\hud\\barmask\\ramp\\50" },
    }
    for i = 1, 2 do
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetWidth(128)
        t:SetHeight(128)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", 10 + (3 + i) * 150, -10 - 175)
        t:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        local result
        if i == 1 then
            if f.CreateMaskTexture and t.AddMaskTexture then
                local mask = f:CreateMaskTexture()
                mask:SetTexture(masks[i][2])
                mask:SetAllPoints(t)
                t:AddMaskTexture(mask)
                result = "mask " .. tostring(mask:GetTexture())
            else
                result = "no CreateMaskTexture"
            end
        else
            if t.SetMask then
                local ok, err = pcall(t.SetMask, t, masks[i][2])
                result = ok and "ok" or tostring(err)
            else
                result = "no SetMask"
            end
        end
        local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOP", t, "BOTTOM", 0, -2)
        label:SetWidth(145)
        label:SetText(masks[i][1] .. "\n" .. result)
    end

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("BOTTOM", f, "BOTTOM", 0, 8)
    hint:SetText("GW2 UI Vanilla texture test - click to close, /gwv tex to reopen")
end

---------------------------------------------------------------------------------------------------
-- /gwv diag: lists every visible texture or backdrop that covers most of the screen (the full-screen green),
-- and how the widget method tables look on this client.
---------------------------------------------------------------------------------------------------
local function describe(object)
    if not object then return "nil" end
    local name = object.GetName and object:GetName()
    if name then return name end
    local parent = object.GetParent and object:GetParent()
    local key
    if parent then
        for k, v in pairs(parent) do
            if v == object and type(k) == "string" then key = k break end
        end
    end
    return describe(parent) .. "." .. tostring(key or "?")
end

local function Diagnose()
    local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
    local function big(w, h) return w and h and w >= screenW * 0.6 and h >= screenH * 0.6 end
    local found = 0
    local frame = EnumerateFrames()
    while frame do
        if frame.IsVisible and frame:IsVisible() then
            local fw, fh = frame:GetWidth(), frame:GetHeight()
            if big(fw, fh) and frame.GetBackdrop and frame:GetBackdrop() then
                local b = frame:GetBackdrop()
                found = found + 1
                chat(string.format("|cffffff00backdrop|r %s %dx%d bg=%s edge=%s", describe(frame), fw, fh, tostring(b.bgFile), tostring(b.edgeFile)))
            end
            local regions = { frame:GetRegions() }
            for i = 1, table.getn(regions) do
                local r = regions[i]
                if r.GetObjectType and r:GetObjectType() == "Texture" and r:IsVisible() and big(r:GetWidth(), r:GetHeight()) then
                    found = found + 1
                    local layer = r.GetDrawLayer and r:GetDrawLayer() or "?"
                    chat(string.format("|cffffff00texture|r %s [%s, strata %s] %dx%d alpha %.2f file=%s", describe(r), tostring(layer),
                        tostring(frame:GetFrameStrata()), r:GetWidth(), r:GetHeight(), r:GetAlpha() or -1, tostring(r:GetTexture())))
                    if found >= 25 then chat("... more not shown") return end
                end
            end
        end
        frame = EnumerateFrames(frame)
    end
    chat(found .. " full-screen texture(s)/backdrop(s) found")

    -- a texture whose file failed to load is drawn as a solid colour; list the GW2 ones that are solid
    local solid, shown = 0, 0
    frame = EnumerateFrames()
    while frame do
        local name = describe(frame)
        if string.find(name, "^G[wW]") then
            local regions = { frame:GetRegions() }
            for i = 1, table.getn(regions) do
                local r = regions[i]
                if r.GetObjectType and r:GetObjectType() == "Texture" and r:GetTexture() == "Solid Texture" and r:IsVisible() then
                    solid = solid + 1
                    if shown < 15 then
                        shown = shown + 1
                        chat(string.format("|cffffff00solid|r %s %dx%d %s", describe(r), r:GetWidth() or 0, r:GetHeight() or 0,
                            r:IsVisible() and "visible" or "hidden"))
                    end
                end
            end
        end
        frame = EnumerateFrames(frame)
    end
    chat(solid .. " visible solid-colour texture(s) in GW2 frames (some are intentional colour fills)")

    local function mt(object, label)
        if not object then chat(label .. ": nil") return end
        local m = getmetatable(object)
        local index = m and m.__index
        chat(string.format("%s: metatable %s, __index %s, IsForbidden %s (raw %s)", label, type(m), type(index),
            type(object.IsForbidden), type(type(index) == "table" and rawget(index, "IsForbidden"))))
        return index
    end
    local probe = CreateFrame("GameTooltip", nil, UIParent)
    local a = mt(GameTooltip, "GameTooltip")
    local b = mt(probe, "new GameTooltip")
    chat("same method table: " .. tostring(a == b))
    mt(CreateFrame("Frame"), "new Frame")
end

-- /gwv unit: what the target frame's health bar sees (values from the API and the state of the animated bar)
local function DiagnoseUnit()
    local unit = UnitExists("target") and "target" or "player"
    chat(string.format("%s: exists %s, health %s / %s, dead %s, connected %s, power %s / %s (type %s)", unit,
        tostring(UnitExists(unit)), tostring(UnitHealth(unit)), tostring(UnitHealthMax(unit)),
        tostring(UnitIsDeadOrGhost(unit)), tostring(UnitIsConnected(unit)), tostring(UnitPower(unit)),
        tostring(UnitPowerMax(unit)), tostring(UnitPowerType(unit))))
    local function bar(label, b)
        if not b then chat(label .. ": nil") return end
        local mask = b.maskContainer and b.maskContainer.mask0
        local internal = b.internalBar
        chat(string.format("%s: shown %s visible %s, fill %s, size %.0fx%.0f, value %s, internal %s %s alpha %s, mask %s %s, container %.0fx%.0f",
            label, tostring(b:IsShown()), tostring(b:IsVisible()), tostring(b.fillAmount),
            b:GetWidth() or -1, b:GetHeight() or -1, tostring(b.GetValue and b:GetValue()),
            internal and tostring(internal:GetTexture()) or "-", internal and tostring(internal:IsShown()) or "-",
            internal and tostring(internal:GetAlpha()) or "-",
            mask and tostring(mask.GetTexture and mask:GetTexture()) or "-", mask and tostring(mask:IsShown()) or "-",
            b.maskContainer and b.maskContainer:GetWidth() or -1, b.maskContainer and b.maskContainer:GetHeight() or -1))
    end
    local frame = _G["GwTargetUnitFrame"] or _G["GwtargetUnitFrame"]
    if frame then
        chat("target frame " .. tostring(frame:GetName()) .. ": unit " .. tostring(frame.gwUnit) .. ", shown " .. tostring(frame:IsShown())
            .. ", health text '" .. tostring(frame.healthString and frame.healthString:GetText()) .. "'"
            .. ", retries " .. tostring(frame.gwHealthRetries) .. ", texts " .. tostring(frame.healthTextSetting or frame.showHealthValue))
        bar("target health", frame.health)
        bar("target prediction", frame.healPrediction)
        bar("target absorb", frame.absorbbg)
        bar("target antiheal", frame.antiHeal)
        bar("target overlay", frame.absorbOverlay)
        bar("target power", frame.powerbar)
        local ok, err = pcall(function() frame:UpdateHealthBar(true) end)
        chat("UpdateHealthBar(true): " .. (ok and "ok" or tostring(err)))
        bar("target health after", frame.health)
    else
        chat("target frame: nil")
    end
    if GwPlayerPowerBar then bar("player power", GwPlayerPowerBar.powerbar or GwPlayerPowerBar) end
end

SlashCmdList["GWVANILLA"] = function(msg)
    if msg and string.lower(msg) == "unit" then
        local ok, err = pcall(DiagnoseUnit)
        if not ok then chat("unit diag failed: " .. tostring(err)) end
        return
    end
    if msg and string.lower(msg) == "diag" then
        local ok, err = pcall(Diagnose)
        if not ok then chat("diag failed: " .. tostring(err)) end
        return
    end
    if msg and string.lower(msg) == "tex" then
        local ok, err = pcall(ShowTextureTest)
        if not ok then chat("texture test failed: " .. tostring(err)) end
        return
    end
    local ok, err = pcall(GW2_VanillaStatus)
    if not ok then
        chat("status failed: " .. tostring(err))
    end
end

---------------------------------------------------------------------------------------------------
-- unit frame texts after a fresh login: the tags are written while the client still reports 0 health and
-- power, and at full health no UNIT_HEALTH follows to correct them (the globe read "0 / 0%" until the first
-- damage). Every tagged GW unit frame reads its texts again once the world is there.
---------------------------------------------------------------------------------------------------
do
    local function RefreshUnitTexts()
        local frame = EnumerateFrames()
        while frame do
            if frame.textTags and frame.UpdateTextTags and frame.textStrings then
                pcall(frame.UpdateTextTags, frame)
            end
            -- the player power bar tags a single label instead
            local label = frame.label
            if type(label) == "table" and label.UpdateTag then
                pcall(label.UpdateTag, label)
            end
            frame = EnumerateFrames(frame)
        end
    end
    GW.RefreshVanillaUnitTexts = RefreshUnitTexts

    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:SetScript("OnEvent", function()
        RefreshUnitTexts()
        C_Timer.After(1, RefreshUnitTexts)
        C_Timer.After(3, RefreshUnitTexts)
    end)
end

---------------------------------------------------------------------------------------------------
-- chat tabs: 1.12 shows them only while the mouse is over the chat (FCF_OnUpdate fades them in and out and
-- hides them at the end of the fade). With the setting chat.alwaysShowTabs the tabs of the shown and docked
-- windows stay up like GW2 UI's tab bar on the modern clients: the selected tab full, the others half.
---------------------------------------------------------------------------------------------------
do
    local function Enabled()
        return GW.settings and GW.settings.chat and GW.settings.chat.alwaysShowTabs
    end

    local function KeepTabsShown()
        if not Enabled() then return end
        for id = 1, NUM_CHAT_WINDOWS or 7 do
            local frame = getglobal("ChatFrame" .. id)
            local tab = getglobal("ChatFrame" .. id .. "Tab")
            if frame and tab and (frame.isDocked or frame:IsShown()) then
                if UIFrameFadeRemoveFrame then UIFrameFadeRemoveFrame(tab) end
                local selected = not frame.isDocked or (SELECTED_DOCK_FRAME and SELECTED_DOCK_FRAME == frame)
                tab:SetAlpha(selected and 1 or 0.5)
                tab.oldAlpha = selected and 1 or 0.5
                tab.hasBeenFaded = 1
                tab.needsHide = nil
                if not tab:IsShown() then tab:Show() end
            elseif tab and tab:IsShown() and frame and not frame.isDocked and not frame:IsShown() then
                -- a closed window: 1.12 leaves the tab of a frame that is neither shown nor docked up, the
                -- tabs of several closed windows stacked on the default spot
                tab:Hide()
            end
        end
    end
    GW.UpdateVanillaChatTabs = KeepTabsShown

    if type(FCF_OnUpdate) == "function" then
        hooksecurefunc("FCF_OnUpdate", KeepTabsShown)
    end
    if type(FCF_ChatTabFadeFinished) == "function" then
        local original = FCF_ChatTabFadeFinished
        FCF_ChatTabFadeFinished = function(a, b)
            if Enabled() then
                KeepTabsShown()
                return
            end
            return original(a, b)
        end
    end
    if type(FCF_SelectDockFrame) == "function" then
        hooksecurefunc("FCF_SelectDockFrame", KeepTabsShown)
    end
end

---------------------------------------------------------------------------------------------------
-- the chat dock list: 1.12 docks each window at its saved index (FCF_DockFrame(frame, index)); an index past
-- the end of the list leaves a gap in the Lua 5.0 table, the dock code walks it in order and lost the frames
-- behind the gap: new windows were marked docked but never joined the dock. The list is kept gap free and an
-- index past its end goes to the end.
---------------------------------------------------------------------------------------------------
do
    local function CompactDock()
        if type(DOCKED_CHAT_FRAMES) ~= "table" then return end
        local keys = {}
        for k, v in pairs(DOCKED_CHAT_FRAMES) do
            if type(k) == "number" and type(v) == "table" then table.insert(keys, k) end
        end
        table.sort(keys)
        local list = {}
        for _, k in ipairs(keys) do
            local frame = DOCKED_CHAT_FRAMES[k]
            local seen = false
            for _, f in ipairs(list) do if f == frame then seen = true end end
            if not seen then table.insert(list, frame) end
        end
        DOCKED_CHAT_FRAMES = list
        return table.getn(list)
    end
    GW.CompactVanillaChatDock = CompactDock

    if type(FCF_DockFrame) == "function" then
        local original = FCF_DockFrame
        FCF_DockFrame = function(frame, index)
            local count = CompactDock() or 0
            if index and index > count + 1 then index = nil end
            return original(frame, index)
        end
    end
    if type(FCF_UnDockFrame) == "function" then
        local original = FCF_UnDockFrame
        FCF_UnDockFrame = function(frame)
            CompactDock()
            return original(frame)
        end
    end

    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:SetScript("OnEvent", function()
        CompactDock()
        if type(FCF_DockUpdate) == "function" then pcall(FCF_DockUpdate) end
        if GW.UpdateVanillaChatTabs then GW.UpdateVanillaChatTabs() end
    end)
end

-- action buttons: 1.12 ActionButton_Update (and the grid show/hide) put blizzards UI-Quickslot art back as the
-- normal texture on every update; GW's buttons have no normal texture, so it is cleared again afterwards
do
    local function ClearNormal(button)
        if not (button and button.gwHideNormalTexture) then return end
        local normal = button:GetNormalTexture()
        if normal then
            normal:SetTexture(nil)
            normal:SetAlpha(0)
        end
    end
    for _, name in ipairs({ "ActionButton_Update", "ActionButton_ShowGrid", "ActionButton_HideGrid" }) do
        if type(getfenv(0)[name]) == "function" then
            hooksecurefunc(name, function(button)
                ClearNormal(type(button) == "table" and button or this)
            end)
        end
    end
end
