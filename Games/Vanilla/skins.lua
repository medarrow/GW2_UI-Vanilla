---@class GW2
local GW = select(2, ...)

-- Vanilla 1.12.1 + ClassicAPI: skins of Blizzard windows.
--
-- The Era skins expect the modern window layout (parentKeys, insets, NineSlice art, ScrollBoxes). Where a
-- 1.12 window is close enough, the Era skin runs after the missing pieces got hidden stand-ins ("prepare").
-- Where 1.12 builds the window differently (gossip, loot, help, world map, guild bank), a Vanilla skin
-- replaces the Era one and gives the window the same GW2 look: header with icon and title, dark body,
-- GW buttons.

if not GW.Vanilla then return end

local function chat(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffedbaGW2 UI|r |cFF888888Vanilla|r: " .. msg)
    end
end

local hidden = CreateFrame("Frame")
hidden:Hide()

local function standInTexture(parent)
    local texture = (parent or hidden):CreateTexture(nil, "BACKGROUND")
    texture:Hide()
    return texture
end

local function standInFrame(parent)
    local frame = CreateFrame("Frame", nil, parent or hidden)
    frame:Hide()
    frame.NineSlice = CreateFrame("Frame", nil, frame)
    return frame
end

local function setGlobalStandIn(name, value)
    if getglobal(name) == nil then
        setglobal(name, value)
    end
end

---------------------------------------------------------------------------------------------------
-- 1.12 panels are 384x512 (or larger) with a transparent margin built into their art, right and below.
-- After SkinSmallWindow/CreateFrameHeaderWithBody the header and body follow the visible part only.
---------------------------------------------------------------------------------------------------
function GW.VanillaTrimWindow(frame, right, bottom, closeButton)
    right, bottom = right or 0, bottom or 0
    local header = frame.gwHeader
    if header then
        header:ClearAllPoints()
        header:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, -32)
        header:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -right, -32)
    end
    if frame.tex then
        frame.tex:ClearAllPoints()
        if header then
            frame.tex:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
        else
            frame.tex:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -32)
        end
        frame.tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -right, bottom)
    end
    if closeButton then
        closeButton:ClearAllPoints()
        closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -right - 5, -2)
    end
end

-- strips the art of a 1.12 window and gives it the GW header and body
local function SkinVanillaWindow(frame, title, icon, closeButton, right, bottom)
    frame:GwStripTextures()
    GW.SkinSmallWindow(frame, title, icon, closeButton)
    GW.VanillaTrimWindow(frame, right, bottom, closeButton)
    return frame.gwHeader
end
GW.SkinVanillaWindow = SkinVanillaWindow

local function firstFontString(frame)
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:GetObjectType() == "FontString" then
            return region
        end
    end
end

local function skinButtons(names)
    for _, name in ipairs(names) do
        local button = getglobal(name)
        if button and not button.gwVanillaSkinned then
            button.gwVanillaSkinned = true
            button:GwSkinButton(false, true)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- replace a loader (already isolated by vanilla.lua) or prepare stand-ins before it runs
---------------------------------------------------------------------------------------------------
local function replace(name, func)
    local isolated = GW[name]
    GW[name] = function(...)
        local ok, err = pcall(func, ...)
        if not ok then
            GW.VanillaLoadErrors[name] = tostring(err)
            GW.VanillaSkippedCount = (GW.VanillaSkippedCount or 0) + 1
            chat(name .. " failed: " .. tostring(err))
        end
    end
    return isolated
end

local function prepare(name, func)
    local isolated = GW[name]
    if type(isolated) ~= "function" then return end
    GW[name] = function(...)
        local ok, err = pcall(func)
        if not ok then chat(name .. " stand-ins failed: " .. tostring(err)) end
        return isolated(...)
    end
end

---------------------------------------------------------------------------------------------------
-- gossip: the 1.12 frame has its art on the greeting panel and a plain list of title buttons
---------------------------------------------------------------------------------------------------
local function GossipTextColors()
    for i = 1, (NUMGOSSIPBUTTONS or 32) do
        local button = getglobal("GossipTitleButton" .. i)
        if not button then break end
        if button:IsShown() and button:GetFontString() then
            button:GetFontString():SetTextColor(GW.Colors.FallbackWhite:GetRGB())
        end
    end
end

replace("LoadGossipSkin", function()
    if not GW.settings.skins.gossip.enabled then return end
    GossipFrameGreetingPanel:GwStripTextures()
    GossipFramePortrait:SetAlpha(0)
    local header = SkinVanillaWindow(GossipFrame, GossipFrameNpcNameText, nil, GossipFrameCloseButton, 30, 65)
    header.windowIcon:SetWidth(48)
    header.windowIcon:SetHeight(48)
    GossipFrame:HookScript("OnShow", function() SetPortraitTexture(header.windowIcon, "npc") end)
    skinButtons({ "GossipFrameGreetingGoodbyeButton" })
    if GossipGreetingText then
        GossipGreetingText:SetTextColor(GW.Colors.FallbackWhite:GetRGB())
    end
    if type(GossipFrameUpdate) == "function" then
        hooksecurefunc("GossipFrameUpdate", GossipTextColors)
    end
end)

---------------------------------------------------------------------------------------------------
-- loot: one panel texture with a portrait; the list of four loot buttons stays where 1.12 puts it
---------------------------------------------------------------------------------------------------
local function LootButtonBorders()
    for i = 1, (LOOTFRAME_NUMBUTTONS or 4) do
        local button = getglobal("LootButton" .. i)
        if button and button.gwBorder and button.slot then
            local _, _, _, quality = GetLootSlotInfo(button.slot)
            local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            if color and quality > 1 then
                button.gwBorder:SetVertexColor(color.r, color.g, color.b)
                button.gwBorder:Show()
            else
                button.gwBorder:Hide()
            end
        end
    end
end

replace("LoadLootFrameSkin", function()
    if not GW.settings.skins.lootFrame.enabled then return end
    LootFramePortraitOverlay:SetAlpha(0)
    local header = SkinVanillaWindow(LootFrame, firstFontString(LootFrame), nil, LootCloseButton, 50, 8)
    header.windowIcon:SetTexture("Interface/AddOns/GW2_UI/textures/bag/bagicon.png")
    for _, text in ipairs({ LootFramePrev, LootFrameNext }) do
        text:SetFont(UNIT_NAME_FONT, 12)
        text:SetTextColor(255 / 255, 241 / 255, 209 / 255)
    end
    LootFrameDownButton:SetNormalTexture("Interface/AddOns/GW2_UI/textures/uistuff/arrowdown_up.png")
    LootFrameDownButton:SetPushedTexture("Interface/AddOns/GW2_UI/textures/uistuff/arrowdown_up.png")
    LootFrameDownButton:SetHighlightTexture("Interface/AddOns/GW2_UI/textures/uistuff/arrowdown_up.png")
    LootFrameUpButton:SetNormalTexture("Interface/AddOns/GW2_UI/textures/uistuff/arrowup_down.png")
    LootFrameUpButton:SetPushedTexture("Interface/AddOns/GW2_UI/textures/uistuff/arrowup_down.png")
    LootFrameUpButton:SetHighlightTexture("Interface/AddOns/GW2_UI/textures/uistuff/arrowup_down.png")
    for i = 1, (LOOTFRAME_NUMBUTTONS or 4) do
        local button = getglobal("LootButton" .. i)
        local icon = getglobal("LootButton" .. i .. "IconTexture")
        local text = getglobal("LootButton" .. i .. "Text")
        if button then
            if button.GetNormalTexture and button:GetNormalTexture() then
                button:GetNormalTexture():SetTexture(nil)
            end
            if icon then icon:SetTexCoord(0.1, 0.9, 0.1, 0.9) end
            button.gwBorder = button:CreateTexture(nil, "OVERLAY")
            button.gwBorder:SetTexture("Interface/AddOns/GW2_UI/textures/bag/bagitemborder.png")
            button.gwBorder:SetAllPoints(button)
            button.gwBorder:Hide()
            local hover = button:CreateTexture(nil, "BACKGROUND")
            hover:SetTexture("Interface/AddOns/GW2_UI/textures/character/menu-hover.png")
            hover:SetPoint("TOPLEFT", button, "TOPRIGHT", 0, 0)
            hover:SetPoint("BOTTOMLEFT", button, "BOTTOMRIGHT", 0, 0)
            hover:SetWidth(140)
            hover:SetAlpha(0.6)
            if text then
                text:GwSetFontTemplate(UNIT_NAME_FONT, GW.Enum.TextSizeType.Small)
            end
        end
    end
    hooksecurefunc("LootFrame_Update", LootButtonBorders)
end)

---------------------------------------------------------------------------------------------------
-- help (Turtle WoW Support): wide panel, its title is an unnamed font string on the frame
---------------------------------------------------------------------------------------------------
replace("LoadHelperFrameSkin", function()
    if not GW.settings.skins.helpFrame.enabled then return end
    local title = firstFontString(HelpFrame)
    SkinVanillaWindow(HelpFrame, title, nil, HelpFrameCloseButton, 30, 25)
    -- the buttons sit on the pages (home, GM ticket, stuck, ...), one level below the frame
    local function skinPageButtons(frame, depth)
        for _, child in ipairs({ frame:GetChildren() }) do
            if child:IsObjectType("Button") then
                if child ~= HelpFrameCloseButton and child.GetFontString and child:GetFontString() and not child.gwVanillaSkinned then
                    child.gwVanillaSkinned = true
                    child:GwSkinButton(false, true)
                end
            elseif depth < 2 then
                skinPageButtons(child, depth + 1)
            end
        end
    end
    skinPageButtons(HelpFrame, 0)
end)

---------------------------------------------------------------------------------------------------
-- static popups: 1.12 names everything, the Era skin reads parentKeys
---------------------------------------------------------------------------------------------------
local noDropdown = { GwHandleDropDownBox = function() end }

prepare("LoadStaticPopupSkin", function()
    for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local name = "StaticPopup" .. i
        local popup = getglobal(name)
        if popup then
            popup.CoverFrame = popup.CoverFrame or standInFrame(popup)
            popup.Separator = popup.Separator or standInTexture(popup)
            popup.AlertIcon = popup.AlertIcon or getglobal(name .. "AlertIcon")
            popup.CloseButton = popup.CloseButton or getglobal(name .. "CloseButton")
            popup.button1 = popup.button1 or getglobal(name .. "Button1")
            popup.button2 = popup.button2 or getglobal(name .. "Button2")
            popup.button3 = popup.button3 or getglobal(name .. "Button3")
            popup.text = popup.text or getglobal(name .. "Text")
            popup.editBox = popup.editBox or getglobal(name .. "EditBox")
            popup.Dropdown = popup.Dropdown or noDropdown
            local item = getglobal(name .. "ItemFrame")
            popup.ItemFrame = popup.ItemFrame or item
            if item then
                item.icon = item.icon or getglobal(name .. "ItemFrameIconTexture")
                item.IconBorder = item.IconBorder or item:CreateTexture(nil, "OVERLAY")
                if not getglobal(name .. "ItemFrameNameFrame") then
                    setglobal(name .. "ItemFrameNameFrame", standInTexture(item))
                end
                if not getglobal(name .. "ItemFrameIconTexture") then
                    local icon = item:CreateTexture(name .. "ItemFrameIconTexture", "BORDER")
                    icon:SetAllPoints(item)
                    item.icon = item.icon or icon
                end
                if not getglobal(name .. "ItemFrameNormalTexture") then
                    setglobal(name .. "ItemFrameNormalTexture", standInTexture(item))
                end
            end
        end
    end
    -- the cinematic and movie dialogs the Era skin hooks do not exist here
    setGlobalStandIn("CinematicFrame_UpdateLettboxForAspectRatio", function() end)
    setGlobalStandIn("MovieFrame_PlayMovie", function() end)
end)

---------------------------------------------------------------------------------------------------
-- mail: 1.12 has one attachment per letter and opens letters in their own window beside the inbox; the
-- Era skin merges inbox and compose into one wide window built on Era's multi attachment frames
---------------------------------------------------------------------------------------------------
local function UpdateMailTitle()
    local header = MailFrame.gwHeader
    if header and header.headerText then
        header.headerText:SetText(SendMailFrame:IsShown() and (SENDMAIL or "Send Mail") or (INBOX or "Inbox"))
    end
end

local function SkinMailEditBox(editBox)
    if editBox and GW.SkinEditBox then
        pcall(GW.SkinEditBox, editBox)
    end
end

replace("LoadMailSkin", function()
    if not GW.settings.skins.mail.enabled then return end
    local icon = "Interface/AddOns/GW2_UI/textures/icons/mail-window-icon.png"
    InboxFrame:GwStripTextures()
    SendMailFrame:GwStripTextures()
    InboxTitleText:Hide()
    SendMailTitleText:Hide()
    SkinVanillaWindow(MailFrame, INBOX or "Inbox", icon, InboxCloseButton, 30, 72)
    -- MailFrameTab_OnClick sets the corner art again on every tab switch, and the mailbox portrait is drawn
    -- with SetPortraitTexture; SetTexture does not show a hidden texture, so hiding keeps them away
    for _, name in ipairs({ "MailFrameTopLeft", "MailFrameTopRight", "MailFrameBotLeft", "MailFrameBotRight" }) do
        local texture = getglobal(name)
        if texture then texture:Hide() end
    end
    local portrait = ({ MailFrame:GetRegions() })[1]
    if portrait and portrait:GetObjectType() == "Texture" and not portrait:GetName() and portrait:GetWidth() < 70 then
        portrait:Hide()
    end
    MailFrame:HookScript("OnShow", UpdateMailTitle)
    InboxFrame:HookScript("OnShow", UpdateMailTitle)
    SendMailFrame:HookScript("OnShow", UpdateMailTitle)

    SkinVanillaWindow(OpenMailFrame, OpenMailTitleText, icon, OpenMailCloseButton, 30, 72)

    InvoiceTextFontNormal:SetTextColor(GW.Colors.FallbackWhite:GetRGB())
    MailTextFontNormal:SetTextColor(GW.Colors.FallbackWhite:GetRGB())

    for i = 1, (INBOXITEMS_TO_DISPLAY or 7) do
        local row = getglobal("MailItem" .. i)
        if row then
            row:GwStripTextures()
            local zebra = row:CreateTexture(nil, "BACKGROUND")
            zebra:SetTexture("Interface/AddOns/GW2_UI/textures/uistuff/gwstatusbar.png")
            zebra:SetAllPoints(row)
            zebra:SetVertexColor(0, 0, 0, math.mod(i, 2) / 4 + 0.2)
            local button = getglobal("MailItem" .. i .. "Button")
            if button then
                local iconTexture = getglobal("MailItem" .. i .. "ButtonIcon")
                if iconTexture then iconTexture:SetTexCoord(0.1, 0.9, 0.1, 0.9) end
            end
        end
    end

    skinButtons({ "SendMailMailButton", "SendMailCancelButton", "OpenMailReplyButton", "OpenMailDeleteButton",
        "OpenMailCancelButton", "MailFrameTab1", "MailFrameTab2" })
    for _, name in ipairs({ "SendMailNameEditBox", "SendMailSubjectEditBox" }) do
        SkinMailEditBox(getglobal(name))
    end
end)

---------------------------------------------------------------------------------------------------
-- world map: 1.12 shows a full screen map with its own frame art; GW2 keeps it and skins the controls.
-- The coordinates go below the map.
---------------------------------------------------------------------------------------------------
replace("LoadWorldMapSkin", function()
    if not GW.settings.skins.worldmap.enabled then return end
    skinButtons({ "WorldMapZoomOutButton" })
    if WorldMapFrameCloseButton then
        WorldMapFrameCloseButton:GwSkinButton(true)
        WorldMapFrameCloseButton:SetWidth(20)
        WorldMapFrameCloseButton:SetHeight(20)
    end
    if WorldMapFrameTitle then
        WorldMapFrameTitle:GwSetFontTemplate(DAMAGE_TEXT_FONT, GW.Enum.TextSizeType.Header, nil, 2)
        WorldMapFrameTitle:SetTextColor(GW.Colors.TextColors.LightHeader:GetRGB())
    end
end)

local coordsFrame
local function UpdateVanillaCoords()
    if not WorldMapFrame:IsVisible() then return end
    local text
    local x, y = GetPlayerMapPosition("player")
    if x and y and (x > 0 or y > 0) then
        text = string.format("%s: %.1f/%.1f", PLAYER, x * 100, y * 100)
    else
        text = PLAYER .. ": " .. (NOT_APPLICABLE or "n/a")
    end
    if MouseIsOver(WorldMapButton) then
        local cx, cy = GetCursorPosition()
        local scale = WorldMapButton:GetEffectiveScale()
        local left, top = WorldMapButton:GetLeft(), WorldMapButton:GetTop()
        local width, height = WorldMapButton:GetWidth(), WorldMapButton:GetHeight()
        if left and top and width > 0 and height > 0 then
            local mx = (cx / scale - left) / width
            local my = (top - cy / scale) / height
            if mx >= 0 and mx <= 1 and my >= 0 and my <= 1 then
                text = text .. string.format(" - %s: %.1f/%.1f", MOUSE_LABEL or "Cursor", mx * 100, my * 100)
            end
        end
    end
    coordsFrame.Coords:SetText(text)
end

local function UpdateVanillaCoordsSettings()
    if not coordsFrame then return end
    local settings = GW.settings.worldmap.coords
    coordsFrame.Coords:ClearAllPoints()
    coordsFrame.Coords:SetPoint(settings.position or "BOTTOMLEFT", WorldMapButton, settings.position or "BOTTOMLEFT", settings.offsetX or 5, settings.offsetY or 5)
    if settings.enabled then coordsFrame:Show() else coordsFrame:Hide() end
end

replace("AddCoordsToWorldMap", function()
    coordsFrame = CreateFrame("Frame", nil, WorldMapButton)
    coordsFrame:SetAllPoints(WorldMapButton)
    coordsFrame:SetFrameLevel(WorldMapButton:GetFrameLevel() + 5)
    coordsFrame.Coords = coordsFrame:CreateFontString(nil, "OVERLAY")
    coordsFrame.Coords:SetFontObject(Number12Font or GameFontHighlight)
    coordsFrame.Coords:SetTextColor(1, 1, 1)
    local elapsed = 0
    coordsFrame:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + (tonumber(delta) or arg1 or 0)
        if elapsed < 0.1 then return end
        elapsed = 0
        UpdateVanillaCoords()
    end)
    UpdateVanillaCoordsSettings()
end)
GW.UpdateWorldMapCoordinateSettings = UpdateVanillaCoordsSettings

---------------------------------------------------------------------------------------------------
-- macros: 1.12 has a fixed grid of 18 named macro buttons and a popup with named icon buttons, no
-- inset, scroll box or icon selector of the modern window
---------------------------------------------------------------------------------------------------
local MACRO_ICON = "Interface/AddOns/GW2_UI/textures/character/macro-window-icon.png"
local MACRO_HIGHLIGHT = "Interface/AddOns/GW2_UI/textures/uistuff/ui-quickslot-depress.png"
local MACRO_SLOT = "Interface/AddOns/GW2_UI/textures/uistuff/spelliconempty.png"

-- an icon button of the grid or the popup: slot art behind, cropped icon, GW border and highlight
local function SkinMacroIconButton(button, iconName)
    if not button or button.gwVanillaSkinned then return end
    button.gwVanillaSkinned = true
    local icon = getglobal(iconName)
    for _, region in ipairs({ button:GetRegions() }) do
        if region:GetObjectType() == "Texture" and region ~= icon and region ~= button:GetHighlightTexture()
            and region ~= (button.GetCheckedTexture and button:GetCheckedTexture()) then
            region:SetTexture(MACRO_SLOT)
            region:ClearAllPoints()
            region:SetAllPoints(button)
        end
    end
    if icon then icon:SetTexCoord(0.1, 0.9, 0.1, 0.9) end
    button:GwCreateBackdrop(GW.BackdropTemplates.ColorableBorderOnly, true)
    button.backdrop:SetBackdropBorderColor(GW.Colors.SkinColors.Disabled:GetRGB())
    button:SetHighlightTexture(MACRO_HIGHLIGHT)
    if button.SetCheckedTexture then
        button:SetCheckedTexture(MACRO_HIGHLIGHT)
    end
end

local function SkinMacroPopup()
    local popup = MacroPopupFrame
    popup:GwStripTextures()
    popup:GwCreateBackdrop(GW.BackdropTemplates.Default)
    for _, region in ipairs({ popup:GetRegions() }) do
        if region:GetObjectType() == "FontString" then
            region:SetTextColor(GW.Colors.FallbackWhite:GetRGB())
        end
    end
    skinButtons({ "MacroPopupOkayButton", "MacroPopupCancelButton" })
    for _, name in ipairs({ "MacroPopupEditBox", "MacroPopupFrameSearchBox" }) do
        SkinMailEditBox(getglobal(name))
    end
    for i = 1, 40 do
        local button = getglobal("MacroPopupButton" .. i)
        if not button then break end
        SkinMacroIconButton(button, "MacroPopupButton" .. i .. "Icon")
    end
    popup:HookScript("OnShow", function()
        popup:ClearAllPoints()
        popup:SetPoint("TOPLEFT", MacroFrame, "TOPRIGHT", -23, -32)
    end)
end

local function SkinVanillaMacroFrame()
    if not GW.settings.skins.macro.enabled or MacroFrame.gwVanillaSkinned then return end
    MacroFrame.gwVanillaSkinned = true

    local title
    for _, region in ipairs({ MacroFrame:GetRegions() }) do
        if region:GetObjectType() == "FontString" and region:GetText() == CREATE_MACROS then
            title = region
        end
    end
    SkinVanillaWindow(MacroFrame, title or CREATE_MACROS, MACRO_ICON, MacroFrameCloseButton, 33, 75)
    if MacroFramePortrait then MacroFramePortrait:SetAlpha(0) end

    for i = 1, 40 do
        local button = getglobal("MacroButton" .. i)
        if not button then break end
        SkinMacroIconButton(button, "MacroButton" .. i .. "Icon")
    end
    SkinMacroIconButton(MacroFrameSelectedMacroButton, "MacroFrameSelectedMacroButtonIcon")
    if MacroFrameSelectedMacroName then
        MacroFrameSelectedMacroName:SetTextColor(GW.Colors.FallbackWhite:GetRGB())
    end
    if MacroFrameEnterMacroText then
        MacroFrameEnterMacroText:SetTextColor(GW.Colors.FallbackWhite:GetRGB())
    end

    -- the macro text gets the dark field with a thin border of our other text fields
    local textBackground = MacroFrameTextBackground
    textBackground:GwStripTextures()
    if GW.AddEditBoxBackground then
        pcall(GW.AddEditBoxBackground, textBackground, 0)
    end
    textBackground:GwCreateBackdrop(GW.BackdropTemplates.ColorableBorderOnly, true)
    textBackground.backdrop:SetBackdropBorderColor(GW.Colors.Fallback:GetRGB())

    skinButtons({ "MacroEditButton", "MacroDeleteButton", "MacroNewButton", "MacroExitButton",
        "MacroSaveButton", "MacroCancelButton", "MacroFrameTab1", "MacroFrameTab2" })
    if MacroDeleteButton.GwSkinNegativeButton then
        MacroDeleteButton:GwSkinNegativeButton()
    end

    if MacroPopupFrame then
        SkinMacroPopup()
    end
end

replace("LoadMacroOptionsSkin", function()
    GW.RegisterLoadHook(function()
        local ok, err = pcall(SkinVanillaMacroFrame)
        if not ok then
            GW.VanillaLoadErrors.LoadMacroOptionsSkin = tostring(err)
            chat("macro skin failed: " .. tostring(err))
        end
    end, "Blizzard_MacroUI", MacroFrame)
end)

---------------------------------------------------------------------------------------------------
-- spellbook and talents: GW2 opens its own window from hooks on ToggleSpellBook / ToggleTalentFrame. The
-- 1.12 toggles are also called by the spell, macro and binding buttons and opened Blizzard's window next
-- to ours. Blizzard's frames go into a hidden parent and leave the panel layout.
---------------------------------------------------------------------------------------------------
local function ParkBlizzardPanel(frame)
    if not frame or frame.gwParked then return end
    frame.gwParked = true
    HideUIPanel(frame)
    frame:SetParent(hidden)
    if UIPanelWindows then
        UIPanelWindows[frame:GetName()] = nil
    end
end

local function after(name, func)
    local original = GW[name]
    if type(original) ~= "function" then return end
    GW[name] = function(...)
        local a, b = original(...)
        local ok, err = pcall(func)
        if not ok then chat(name .. " follow-up failed: " .. tostring(err)) end
        return a, b
    end
end

after("LoadSpellBook", function()
    ParkBlizzardPanel(SpellBookFrame)
end)

after("LoadTalents", function()
    GW.RegisterLoadHook(function()
        ParkBlizzardPanel(TalentFrame)
    end, "Blizzard_TalentUI", TalentFrame)
end)

---------------------------------------------------------------------------------------------------
-- guild bank (Turtle WoW's own window, not Blizzard's TBC one)
---------------------------------------------------------------------------------------------------
local function SkinTurtleGuildBank()
    if GuildBankFrame.gwVanillaSkinned then return end
    GuildBankFrame.gwVanillaSkinned = true
    local header = SkinVanillaWindow(GuildBankFrame, GuildBankFrameHeader, "Interface/AddOns/GW2_UI/textures/bag/bagicon.png", GuildBankFrameCloseButton, 0, 0)
    header.windowIcon:SetWidth(64)
    header.windowIcon:SetHeight(64)
    skinButtons({ "GuildBankFrameDepositButton", "GuildBankFrameFrameWithdrawButton" })
    for i = 1, 8 do
        local tab = getglobal("GuildBankFrameTab" .. i)
        if not tab then break end
        tab:GwSkinButton(false, true)
    end
    for _, name in ipairs({ "GuildBankFrameTabTitle", "GuildBankFrameWithdrawalsTitle" }) do
        local text = getglobal(name)
        if text then text:SetTextColor(GW.Colors.TextColors.LightHeader:GetRGB()) end
    end
end

replace("LoadGuildBank", function()
    if not (GW.settings.bags and GW.settings.bags.enabled) then return end
    if GuildBankFrame then
        SkinTurtleGuildBank()
        return
    end
    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("ADDON_LOADED")
    watcher:SetScript("OnEvent", function()
        if GuildBankFrame then
            watcher:UnregisterEvent("ADDON_LOADED")
            local ok, err = pcall(SkinTurtleGuildBank)
            if not ok then chat("guild bank skin failed: " .. tostring(err)) end
        end
    end)
end)
