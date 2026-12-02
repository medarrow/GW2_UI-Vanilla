---@class GW2
local GW = select(2, ...)

-- Blizzard frame layout bridge.
-- Classic Era ships a modernized FrameXML: frames were renamed, children are reached through keys
-- (button.HotKey, MinimapCluster.ZoneTextButton) and some containers are new. This file gives the 1.12 frames
-- the names and keys the shared code expects, and creates inert stand-ins for containers 1.12 does not have.

local _G = getfenv(0)

local hidden = CreateFrame("Frame", "GW2_UIVanillaHiddenFrame", UIParent)
hidden:Hide()

-- an inert, permanently hidden frame under a modern name
local function standIn(name, frameType)
    if _G[name] == nil then
        local frame = CreateFrame(frameType or "Frame", name, hidden)
        frame:Hide()
        frame.gwVanillaStandIn = true
    end
    return _G[name]
end

local function alias(name, target)
    if _G[name] == nil and target ~= nil then
        _G[name] = target
    end
end

local function key(object, keyName, value)
    if object and value ~= nil and object[keyName] == nil then
        object[keyName] = value
    end
end

---------------------------------------------------------------------------------------------------
-- renamed frames
---------------------------------------------------------------------------------------------------
alias("StanceBar", ShapeshiftBarFrame)
alias("StanceBarFrame", ShapeshiftBarFrame)
alias("PetActionBar", PetActionBarFrame)
alias("PlayerCastingBarFrame", CastingBarFrame)
alias("TargetFrameToT", TargetofTargetFrame)
alias("ChatFrame1EditBox", ChatFrameEditBox)
alias("NUM_STANCE_SLOTS", NUM_SHAPESHIFT_SLOTS or 10)
for i = 1, NUM_SHAPESHIFT_SLOTS or 10 do
    alias("StanceButton" .. i, _G["ShapeshiftButton" .. i])
end

---------------------------------------------------------------------------------------------------
-- containers that only exist in the modern FrameXML
---------------------------------------------------------------------------------------------------
standIn("StatusTrackingBarManager")
standIn("QueueStatusFrame")
standIn("MicroMenuContainer")
standIn("MicroMenu")
standIn("BagsBar")
standIn("OverrideActionBar")
standIn("MicroButtonAndBagsBar")
standIn("FriendsMicroButton", "Button")
standIn("TimeManagerClockButton", "Button")
standIn("MiniMapTracking")
standIn("MiniMapWorldMapButton", "Button")
standIn("PetCastingBarFrame", "StatusBar")
standIn("MovieFrame")
standIn("ChatFrameChannelButton", "Button")
if ChatFrameChannelButton.Flash == nil then ChatFrameChannelButton.Flash = ChatFrameChannelButton:CreateTexture(nil, "OVERLAY") end
if ChatFrameChannelButton.Icon == nil then ChatFrameChannelButton.Icon = ChatFrameChannelButton:CreateTexture(nil, "ARTWORK") end
if ChatFrameChannelButton.SetIconToState == nil then ChatFrameChannelButton.SetIconToState = function() end end
if ChatFrameChannelButton.UpdateVisibleState == nil then ChatFrameChannelButton.UpdateVisibleState = function() end end
standIn("GuildMicroButton", "Button")

if MiniMapTracking and MiniMapTracking.Background == nil then
    MiniMapTracking.Background = CreateFrame("Frame", nil, MiniMapTracking)
end
if FriendsMicroButtonCount == nil then
    FriendsMicroButtonCount = FriendsMicroButton:CreateFontString("FriendsMicroButtonCount", "OVERLAY")
    FriendsMicroButtonCount:SetFontObject(GameFontNormalSmall)
end

if MinimapCluster then
    key(MinimapCluster, "ZoneTextButton", MinimapZoneTextButton)
    key(MinimapCluster, "BorderTop", MinimapBorderTop)
    key(MinimapCluster, "Tracking", MiniMapTracking)
    key(MinimapCluster, "MailFrame", MiniMapMailFrame)
end
if Minimap then
    key(Minimap, "ZoomIn", MinimapZoomIn)
    key(Minimap, "ZoomOut", MinimapZoomOut)
end

---------------------------------------------------------------------------------------------------
-- child keys of the action buttons
---------------------------------------------------------------------------------------------------
local buttonKeys = {
    -- key = global name suffix on 1.12
    icon = "Icon", Icon = "Icon", HotKey = "HotKey", Count = "Count", Name = "Name", Border = "Border", Flash = "Flash",
    cooldown = "Cooldown", Cooldown = "Cooldown", NormalTexture = "NormalTexture", AutoCastable = "AutoCastable",
    AutoCastShine = "AutoCast",
}

local function bridgeButton(button)
    if not button or button.gwVanillaBridged then return end
    button.gwVanillaBridged = true
    local name = button:GetName()
    if name then
        for keyName, suffix in pairs(buttonKeys) do
            key(button, keyName, _G[name .. suffix])
        end
    end
    -- art layers the modern buttons have and the shared code hides or recolors
    if button.SlotBackground == nil then button.SlotBackground = button:CreateTexture(nil, "BACKGROUND") end
    if button.SlotArt == nil then button.SlotArt = button:CreateTexture(nil, "BACKGROUND") end
    if button.IconMask == nil then
        -- a real mask: ClassicAPI (since 2026-11-24) refuses RemoveMaskTexture with a plain texture
        if button.CreateMaskTexture then
            button.IconMask = button:CreateMaskTexture()
        else
            button.IconMask = button:CreateTexture(nil, "BACKGROUND")
        end
    end
    if button.NewActionTexture == nil then button.NewActionTexture = button:CreateTexture(nil, "OVERLAY") end
    if button.SpellHighlightTexture == nil then button.SpellHighlightTexture = button:CreateTexture(nil, "OVERLAY") end
    if button.CheckedTexture == nil and button.GetCheckedTexture then button.CheckedTexture = button:GetCheckedTexture() end
    if button.PushedTexture == nil and button.GetPushedTexture then button.PushedTexture = button:GetPushedTexture() end
    if button.HighlightTexture == nil and button.GetHighlightTexture then button.HighlightTexture = button:GetHighlightTexture() end
    if button.NormalTexture == nil and button.GetNormalTexture then button.NormalTexture = button:GetNormalTexture() end
    button.SlotBackground:Hide()
    button.SlotArt:Hide()
    button.IconMask:Hide()
    button.NewActionTexture:Hide()
    button.SpellHighlightTexture:Hide()
end
GW.VanillaBridgeButton = bridgeButton

local function bridgeButtons()
    local sets = {
        { "ActionButton", 12 }, { "BonusActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
        { "MultiBarLeftButton", 12 }, { "MultiBarRightButton", 12 }, { "PetActionButton", 10 }, { "ShapeshiftButton", 10 },
    }
    for _, set in ipairs(sets) do
        for i = 1, set[2] do
            bridgeButton(_G[set[1] .. i])
        end
    end
end
bridgeButtons()
GW.VanillaBridgeButtons = bridgeButtons

---------------------------------------------------------------------------------------------------
-- ChatFrameUtil: the modern chat helper namespace. Message event filters do not exist on 1.12, so chat modules
-- that only add filters stay inert; everything else maps onto the classic globals.
---------------------------------------------------------------------------------------------------
if ChatFrameUtil == nil then
    ChatFrameUtil = setmetatable({
        AddMessageEventFilter = function() end,
        RemoveMessageEventFilter = function() end,
        OpenChat = function(text, chatFrame)
            if ChatFrame_OpenChat then ChatFrame_OpenChat(text, chatFrame) end
        end,
        GetActiveWindow = function()
            if ChatFrameEditBox and ChatFrameEditBox:IsVisible() then return ChatFrameEditBox end
        end,
        ChooseBoxForSend = function() return ChatFrameEditBox end,
        InsertLink = function(link)
            if ChatFrameEditBox and ChatFrameEditBox:IsVisible() then
                ChatFrameEditBox:Insert(link)
                return true
            end
            return false
        end,
    }, { __index = function() return function() end end })
end

---------------------------------------------------------------------------------------------------
-- 1.12 runs the action buttons through globals that read `this` (ActionButton_Update, ...UpdateUsable,
-- PetActionBar_Update). The modern code calls and hooks them as methods (btn:Update(), hooksecurefunc(btn,
-- "UpdateUsable", ...)). Each button gets the method, and the global is routed through it, so a hook on the
-- method also sees Blizzard's own updates.
---------------------------------------------------------------------------------------------------
local function callWithThis(frame, func)
    local old = this
    this = frame
    local ok, err = pcall(func)
    this = old
    if not ok then error(err, 0) end
end

local function routeThroughMethod(globalName, methodName, buttons)
    local original = _G[globalName]
    if type(original) ~= "function" then return end
    for _, button in ipairs(buttons) do
        if rawget(button, methodName) == nil then
            button[methodName] = function(self) return callWithThis(self, original) end
        end
    end
    _G[globalName] = function()
        local frame = this
        if frame and type(rawget(frame, methodName)) == "function" then
            return frame[methodName](frame)
        end
        return original()
    end
end

do
    local buttons = {}
    for _, prefix in ipairs({ "ActionButton", "BonusActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
        "MultiBarLeftButton", "MultiBarRightButton" }) do
        for i = 1, 12 do
            local button = _G[prefix .. i]
            if button then table.insert(buttons, button) end
        end
    end
    routeThroughMethod("ActionButton_Update", "Update", buttons)
    routeThroughMethod("ActionButton_UpdateUsable", "UpdateUsable", buttons)
    routeThroughMethod("ActionButton_UpdateCooldown", "UpdateCooldown", buttons)
    routeThroughMethod("ActionButton_UpdateCount", "UpdateCount", buttons)
    routeThroughMethod("ActionButton_UpdateState", "UpdateState", buttons)
    if PetActionBarFrame then
        routeThroughMethod("PetActionBar_Update", "Update", { PetActionBarFrame })
    end
end

-- stealth, shapeshift forms and stances: 1.12 shows a second bar of buttons (BonusActionBarFrame) over the
-- main bar, the modern clients page the main bar itself. GW2 UI skins the main bar, so the stock bonus buttons
-- showed up. The bonus frame stays hidden and the main buttons page to the bonus actions; with the frame
-- hidden 1.12's ActionButtonDown/Up (the key bindings) use the main buttons, which then use the paged action.
if type(ActionButton_GetPagedID) == "function" and BonusActionBarFrame then
    local originalPagedID = ActionButton_GetPagedID
    local function IsMainButton(button)
        return button and not button.isBonus and button:GetParent() == MainMenuBarArtFrame
    end
    ActionButton_GetPagedID = function(button)
        if IsMainButton(button) and CURRENT_ACTIONBAR_PAGE == 1 then
            local offset = GetBonusBarOffset and GetBonusBarOffset() or 0
            if offset > 0 then
                return button:GetID() + ((NUM_ACTIONBAR_PAGES + offset - 1) * NUM_ACTIONBAR_BUTTONS)
            end
        end
        return originalPagedID(button)
    end

    ShowBonusActionBar = function() end
    BonusActionBarFrame:Hide()
    BonusActionBarFrame:SetScript("OnShow", function() BonusActionBarFrame:Hide() end)

    local function UpdateMainButtons()
        for i = 1, NUM_ACTIONBAR_BUTTONS or 12 do
            local button = _G["ActionButton" .. i]
            if button then
                button.action = ActionButton_GetPagedID(button)
                if button.Update then pcall(button.Update, button) end
            end
        end
    end
    local pager = CreateFrame("Frame")
    pager:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
    pager:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
    pager:RegisterEvent("PLAYER_ENTERING_WORLD")
    pager:SetScript("OnEvent", UpdateMainButtons)
end

-- chat tabs: the modern tab keeps its label at tab.Text
for i = 1, NUM_CHAT_WINDOWS or 7 do
    local tab = _G["ChatFrame" .. i .. "Tab"]
    if tab then
        key(tab, "Text", _G["ChatFrame" .. i .. "TabText"] or (tab.GetFontString and tab:GetFontString()))
        key(tab, "Left", _G["ChatFrame" .. i .. "TabLeft"])
        key(tab, "Middle", _G["ChatFrame" .. i .. "TabMiddle"])
        key(tab, "Right", _G["ChatFrame" .. i .. "TabRight"])
    end
end

-- bag slot buttons: icon / IconBorder / Count keys
for _, name in ipairs({ "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "KeyRingButton" }) do
    local button = _G[name]
    if button then
        key(button, "icon", _G[name .. "IconTexture"])
        key(button, "Icon", _G[name .. "IconTexture"])
        key(button, "Count", _G[name .. "Count"])
        if button.IconBorder == nil then
            button.IconBorder = button:CreateTexture(nil, "OVERLAY")
            button.IconBorder:Hide()
        end
    end
end

-- action bar layout methods of the modern bars, hooked by the shared code; nothing calls them on 1.12
for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight", "ShapeshiftBarFrame", "PetActionBarFrame" }) do
    local bar = _G[name]
    if bar then
        for _, method in ipairs({ "UpdateGridLayout", "UpdateShownButtons", "UpdateVisibility" }) do
            if rawget(bar, method) == nil then
                bar[method] = function() end
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- item buttons: the modern ItemButtonTemplate has IconBorder / IconOverlay / searchOverlay ... regions that
-- the 1.12 template lacks. Every button made from an item button template gets them.
---------------------------------------------------------------------------------------------------
local function bridgeItemButton(button)
    if not button or button.gwVanillaItemButton then return end
    button.gwVanillaItemButton = true
    local name = button:GetName()
    if name then
        key(button, "icon", _G[name .. "IconTexture"])
        key(button, "Icon", _G[name .. "IconTexture"])
        key(button, "Count", _G[name .. "Count"])
        key(button, "Cooldown", _G[name .. "Cooldown"])
        key(button, "Stock", _G[name .. "Stock"])
        key(button, "NormalTexture", _G[name .. "NormalTexture"])
    end
    if button.icon == nil then
        -- an unnamed button: 1.12's ItemButtonTemplate gives its icon no key, it is the template's BORDER texture
        local regions = { button:GetRegions() }
        for i = 1, table.getn(regions) do
            local region = regions[i]
            if region.GetObjectType and region:GetObjectType() == "Texture" and region:GetDrawLayer() == "BORDER" then
                button.icon = region
                key(button, "Icon", region)
                break
            end
        end
    end
    for _, region in ipairs({ "IconBorder", "IconOverlay", "IconOverlay2", "IconQuestTexture", "searchOverlay", "ItemContextOverlay",
        "NewItemTexture", "BattlepayItemTexture", "JunkIcon", "flash", "UpgradeIcon" }) do
        if button[region] == nil then
            local t = button:CreateTexture(nil, "OVERLAY")
            t:Hide()
            button[region] = t
        end
    end
    -- the modern searchOverlay is a black 0.8 alpha layer over the whole button that dims a filtered item
    local overlay = button.searchOverlay
    if overlay and not overlay.gwVanillaSearch and overlay.GetTexture and overlay:GetTexture() == nil then
        overlay.gwVanillaSearch = true
        overlay:SetAllPoints(button)
        overlay:SetTexture(0, 0, 0, 0.8)
    end
end
GW.VanillaBridgeItemButton = bridgeItemButton

-- merchant item slots: the modern template has an alternate currency frame next to the price, the item button
-- is an item button
local function bridgeMerchantItem(slot)
    if not slot or slot.gwVanillaMerchantItem then return end
    slot.gwVanillaMerchantItem = true
    local name = slot:GetName()
    bridgeItemButton(_G[name .. "ItemButton"])
    if _G[name .. "AltCurrencyFrame"] == nil then
        local currency = CreateFrame("Frame", name .. "AltCurrencyFrame", slot)
        currency:SetWidth(1)
        currency:SetHeight(1)
        currency:Hide()
    end
end

do
    local createFrame = CreateFrame
    local unnamed = 0
    CreateFrame = function(frameType, name, parent, template, ...)
        -- 1.12's item button code finds the parts of a button by its name ($parentIconTexture ...); the bank bag
        -- buttons GW2 UI creates have none
        if name == nil and type(template) == "string" and string.find(template, "BankBag") then
            unnamed = unnamed + 1
            -- 1.12 BankFrameItemButton_OnUpdate reads the slot name from the button name after
            -- its 9th character ("BankFrameBag1" -> "Bag1"), so keep a 9 character prefix
            name = "GW2VBank_Bag" .. (math.mod(unnamed - 1, 6) + 1)
            if _G[name] then name = name .. "_" .. unnamed end
        end
        local frame = createFrame(frameType, name, parent, template, ...)
        if frame and type(template) == "string" and string.find(template, "BankBag") then
            -- 1.12 ButtonInventorySlot reads `this`, called as a method by GW2 UI
            frame.GetInventorySlot = function(self)
                return BankButtonIDToInvSlotID(self:GetID(), self.isBag)
            end
        end
        if frame and type(template) == "string" then
            if string.find(template, "MerchantItemTemplate") then
                bridgeMerchantItem(frame)
            elseif string.find(template, "ItemButton") or string.find(template, "BankBag") then
                bridgeItemButton(frame)
            elseif string.find(template, "ActionButton") or string.find(template, "StanceButton") or string.find(template, "ShapeshiftButton") then
                bridgeButton(frame)
            end
        end
        return frame
    end
end
for bag = 1, NUM_CONTAINER_FRAMES or 12 do
    for slot = 1, MAX_CONTAINER_ITEMS or 36 do
        local button = _G["ContainerFrame" .. bag .. "Item" .. slot]
        if button then bridgeItemButton(button) end
    end
end

-- spell flyouts (Cata+) do not exist; the action bar code hooks SpellFlyout:Toggle
if SpellFlyout == nil then
    standIn("SpellFlyout")
    SpellFlyout.Toggle = function() end
end

-- PanelTemplates_TabResize: 1.12 takes (padding, tab, absoluteSize, maxWidth), the modern client (tab, padding, ...)
do
    local tabResize = PanelTemplates_TabResize
    if tabResize then
        PanelTemplates_TabResize = function(a, b, c, d)
            if type(a) == "table" then
                return tabResize(b or 0, a, c, d)
            end
            return tabResize(a, b, c, d)
        end
    end
end

-- more containers the modern code touches unconditionally
standIn("MainMenuBarVehicleLeaveButton", "Button")

---------------------------------------------------------------------------------------------------
-- merchant window: Era's merchant is a ButtonFrameTemplate (NineSlice, inset frames, a money inset, guild
-- repair button). 1.12 has one textured 384x512 frame. The skin strips the textures and lays the parts out
-- itself; it only needs the modern parts to exist.
---------------------------------------------------------------------------------------------------
if MerchantFrame then
    local function hiddenChild(parent, frameType)
        local frame = CreateFrame(frameType or "Frame", nil, hidden)
        frame:Hide()
        return frame
    end
    key(MerchantFrame, "NineSlice", hiddenChild(MerchantFrame))
    if MerchantFrame.TopTileStreaks == nil then
        local streaks = MerchantFrame:CreateTexture(nil, "BACKGROUND")
        streaks:Hide()
        MerchantFrame.TopTileStreaks = streaks
    end
    if MerchantFrameInset == nil then
        local inset = CreateFrame("Frame", "MerchantFrameInset", MerchantFrame)
        inset:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 4, -60)
        inset:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -6, 30)
        inset:SetFrameLevel(MerchantFrame:GetFrameLevel())
        inset.NineSlice = hiddenChild(inset)
    end
    if MerchantMoneyInset == nil then
        local money = CreateFrame("Frame", "MerchantMoneyInset", MerchantFrame)
        money:SetPoint("TOPRIGHT", MerchantFrameInset, "BOTTOMRIGHT", 0, -2)
        money:SetPoint("BOTTOMRIGHT", MerchantFrame, "BOTTOMRIGHT", -6, 4)
        money:SetWidth(170)
        money:SetFrameLevel(MerchantFrame:GetFrameLevel())
    end
    if MerchantMoneyBg == nil then
        local bg = CreateFrame("Frame", "MerchantMoneyBg", MerchantMoneyInset)
        bg:SetAllPoints(MerchantMoneyInset)
    end
    if MerchantGuildBankRepairButton == nil then
        -- no guild bank on 1.12: a permanently hidden button with an icon region like the real one
        local button = CreateFrame("Button", "MerchantGuildBankRepairButton", hidden)
        button:SetWidth(36)
        button:SetHeight(36)
        button:CreateTexture(nil, "BORDER"):SetAllPoints(button)
        button:Hide()
    end
    for i = 1, math.max(MERCHANT_ITEMS_PER_PAGE or 10, BUYBACK_ITEMS_PER_PAGE or 12) do
        bridgeMerchantItem(_G["MerchantItem" .. i])
    end
    bridgeItemButton(MerchantBuyBackItemItemButton)

    -- Era recomputes the repair buttons in MerchantFrame_UpdateRepairButtons, 1.12 inline in
    -- MerchantFrame_UpdateMerchantInfo. Give the hooks on the Era name something that runs.
    MerchantFrame_UpdateRepairButtons = function() end
    hooksecurefunc("MerchantFrame_UpdateMerchantInfo", function()
        MerchantFrame_UpdateRepairButtons()
    end)
end

-- ClassicAPI's menu sizes a row from the screen rectangles of its regions. On 1.12 the regions that span the
-- row (the hover highlight, the submenu arrow, dividers) still report the width the row was stretched to on
-- the previous layout, so every refresh (a checkbox click) made the menu wider. Measure the rows from their
-- content instead: check/radio icon, label text and submenu arrow; other rows keep their own size.
if MenuMixin and MenuMixin.MeasureFrameExtents then
    local function owned(frame, region)
        return region and region.GetParent and region:GetParent() == frame and region:IsShown()
    end
    local function rowWidth(frame)
        local text = frame.fontString
        if not owned(frame, text) then
            return (frame:GetWidth())
        end
        local width = text:GetStringWidth() or 0
        local left = frame.leftTexture1
        if owned(frame, left) then
            width = width + (left:GetWidth() or 0) + 2
        end
        if owned(frame, frame.arrow) then
            width = width + 20
        end
        return width
    end
    local measure = MenuMixin.MeasureFrameExtents
    MenuMixin.MeasureFrameExtents = function(self, ...)
        local width, height, totalHeight = measure(self, ...)
        local ok, natural = pcall(function()
            local menuFrame = self:ToProxy()
            local w = menuFrame.minimumElementWidth or 0
            for _, frame in self.frames:Enumerate() do
                w = math.max(w, rowWidth(frame))
            end
            return Round(w)
        end)
        if ok and natural and natural > 0 then
            width = natural
        end
        return width, height, totalHeight
    end
end

-- bank: Era's BankFrame keeps its slots in a BankSlotsFrame child that GW2 UI hides; the 1.12 bank has its
-- slots directly on BankFrame (which GW2 UI disables as a whole)
standIn("BankSlotsFrame")

-- no mount journal on 1.12 (mounts are items): an empty one, so the list loops have something to iterate
if C_MountJournal then
    C_MountJournal.GetMountIDs = function() return {} end
    C_MountJournal.GetNumMounts = function() return 0 end
    C_MountJournal.GetNumDisplayedMounts = function() return 0 end
    C_MountJournal.GetMountInfoByID = function() return nil end
    C_MountJournal.GetMountInfoExtraByID = function() return nil end
end

-- bag slot buttons are item buttons too
for _, name in ipairs({ "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot" }) do
    bridgeItemButton(_G[name])
end

-- 1.12 has one chat edit box for all windows; the modern code looks up ChatFrameNEditBox per window
if ChatFrameEditBox then
    for i = 1, NUM_CHAT_WINDOWS or 7 do
        alias("ChatFrame" .. i .. "EditBox", ChatFrameEditBox)
        key(_G["ChatFrame" .. i], "editBox", ChatFrameEditBox)
        for _, part in ipairs({ "Left", "Right", "Mid", "Middle" }) do
            alias("ChatFrame" .. i .. "EditBox" .. part, _G["ChatFrameEditBox" .. part])
        end
    end
end

-- generated.lua gives unknown Enum/Constants members placeholder values; these two are feature checks and must
-- read "not available" (1.12 has no reagent bag)
if Constants and Constants.InventoryConstants then Constants.InventoryConstants.NumReagentBagSlots = 0 end
if Enum and Enum.BagIndex then Enum.BagIndex.ReagentBag = nil end

-- chat windows: the scroll-to-bottom button
for i = 1, NUM_CHAT_WINDOWS or 7 do
    local frame = _G["ChatFrame" .. i]
    if frame then
        -- the window art the tabs and the edit box anchor to; without it they anchor to the screen corner
        key(frame, "Background", _G["ChatFrame" .. i .. "Background"])
        key(frame, "ScrollToBottomButton", _G["ChatFrame" .. i .. "BottomButton"])
        key(frame, "ScrollUpButton", _G["ChatFrame" .. i .. "UpButton"])
        key(frame, "ScrollDownButton", _G["ChatFrame" .. i .. "DownButton"])
    end
end

-- the calendar date of the Era minimap clock button: 1.12 has no calendar (generated.lua made the name inert)
GameTimeFrame_SetDate = nil

-- chat windows: the flash of the scroll-to-bottom button
for i = 1, NUM_CHAT_WINDOWS or 7 do
    local button = _G["ChatFrame" .. i .. "BottomButton"]
    if button and button.Flash == nil then
        button.Flash = _G["ChatFrame" .. i .. "BottomButtonFlash"] or button:CreateTexture(nil, "OVERLAY")
    end
end

-- chat scroll buttons under the modern ButtonFrame names
for i = 1, NUM_CHAT_WINDOWS or 7 do
    for _, button in ipairs({ "BottomButton", "DownButton", "UpButton" }) do
        alias("ChatFrame" .. i .. "ButtonFrame" .. button, _G["ChatFrame" .. i .. button])
    end
end

-- 1.12 chat windows scroll with an up and a down button that Era does not have (GW2 UI never places them,
-- they float at the window's corner). Era scrolls with the mouse wheel: hide the buttons, enable the wheel.
for i = 1, NUM_CHAT_WINDOWS or 7 do
    local frame = _G["ChatFrame" .. i]
    if frame then
        for _, part in ipairs({ "UpButton", "DownButton" }) do
            local button = _G["ChatFrame" .. i .. part]
            if button then
                button:SetParent(hidden)
                button:Hide()
            end
        end
        if frame.EnableMouseWheel and not frame:GetScript("OnMouseWheel") then
            frame:EnableMouseWheel(true)
            frame:SetScript("OnMouseWheel", function(self, delta)
                self = self or this
                delta = delta or arg1
                if IsShiftKeyDown() then
                    if delta > 0 then self:ScrollToTop() else self:ScrollToBottom() end
                elseif delta > 0 then
                    self:ScrollUp()
                else
                    self:ScrollDown()
                end
            end)
        end
    end
end

-- chat windows: the modern side strip of buttons (frame.buttonFrame); 1.12 has none, an empty hidden one does
for i = 1, NUM_CHAT_WINDOWS or 7 do
    local frame = _G["ChatFrame" .. i]
    if frame and frame.buttonFrame == nil then
        local strip = CreateFrame("Frame", "ChatFrame" .. i .. "ButtonFrame", frame)
        strip:SetWidth(1)
        strip:SetHeight(1)
        strip:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
        strip:Hide()
        frame.buttonFrame = strip
    end
end

-- 1.12's SetItemButtonCount (and SuperAPI's replacement of it) find the count text by global name,
-- getglobal(name .. "Count"), and error on GW2's unnamed item buttons (the bank's base bag slot, quest items).
-- Unnamed buttons get the same logic on their Count field; named ones keep whatever function is installed.
-- Installed after login, so it also wraps a replacement another addon made while loading.
local function SetUnnamedItemButtonCount(button, count)
    count = count or 0
    button.count = count
    local text = button.Count
    if not text then return end
    if count > 1 or (button.isBag and count > 0) then
        text:SetText(count > 999 and "*" or count)
        text:Show()
    else
        text:Hide()
    end
end

do
    local installed
    local function install()
        local current = SetItemButtonCount
        if type(current) ~= "function" or current == installed then return end
        installed = function(button, count)
            if button and button.GetName and not button:GetName() then
                return SetUnnamedItemButtonCount(button, count)
            end
            return current(button, count)
        end
        SetItemButtonCount = installed
    end
    install()
    -- other addons replace it again: SuperAPI (Ace2) does in its OnEnable at login, possibly after this
    -- frame's PLAYER_LOGIN. Wrap each new replacement after every addon load, one frame after login and on
    -- entering the world.
    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("ADDON_LOADED")
    watcher:RegisterEvent("PLAYER_LOGIN")
    watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
    watcher:SetScript("OnEvent", function()
        install()
        if event == "PLAYER_LOGIN" then
            watcher:UnregisterEvent("ADDON_LOADED")
            watcher:SetScript("OnUpdate", function()
                watcher:SetScript("OnUpdate", nil)
                install()
            end)
        end
    end)
end

-- 1.12's SetPortraitTexture draws nothing for "questnpc" (ClassicAPI's UnitExists knows the token, the portrait
-- does not); the quest giver is "npc" there
if type(SetPortraitTexture) == "function" then
    local original = SetPortraitTexture
    SetPortraitTexture = function(texture, unit, a, b)
        if unit == "questnpc" then unit = "npc" end
        return original(texture, unit, a, b)
    end
end

-- the Era code calls ScrollFrame_OnScrollRangeChanged(self, xrange, yrange); 1.12's takes (scrollrange) and reads
-- the frame from `this` (the trainer skin's call made it concatenate a nil name). A frame first sets `this`.
if type(ScrollFrame_OnScrollRangeChanged) == "function" then
    local original = ScrollFrame_OnScrollRangeChanged
    ScrollFrame_OnScrollRangeChanged = function(a, b, c)
        if type(a) == "table" and a.GetName then
            local previous = this
            this = a
            local ok, err = pcall(original, c)
            this = previous
            if not ok then error(err, 2) end
            return
        end
        return original(a, b, c)
    end
end

-- 1.12's bag anchoring compares against BankFrame's edges; GW2 UI keeps BankFrame unplaced in its hidden frame
-- and draws its own bags, so a failed layout pass of the Blizzard bags is harmless
if type(updateContainerFrameAnchors) == "function" then
    local original = updateContainerFrameAnchors
    updateContainerFrameAnchors = function(...)
        pcall(original, ...)
    end
end

---------------------------------------------------------------------------------------------------
-- <Color> of a texture with a file: modern clients tint the texture with it, 1.12 ignores it (the globe's
-- black background and the dark talent labels drew white). xmlcolors.lua (generated from the XML) lists them
-- per template and per named frame; they are tinted when a frame is created from such a template and, for
-- the frames the XML creates itself, once GW2 UI has loaded. A texture the code already coloured is kept.
---------------------------------------------------------------------------------------------------
do
    local data = GW.VanillaXmlColors
    if data then
        local function resolve(frame, path)
            local object = frame
            for i = 1, table.getn(path) do
                local key = path[i]
                if not object then return nil end
                if string.sub(key, 1, 1) == ":" then
                    object = getglobal(string.sub(key, 2))
                elseif string.sub(key, 1, 7) == "$parent" then
                    local name = object.GetName and object:GetName()
                    object = name and getglobal(name .. string.sub(key, 8))
                else
                    object = object[key]
                end
            end
            return object
        end

        local function untinted(texture)
            local r, g, b, a = texture:GetVertexColor()
            return (r or 1) > 0.99 and (g or 1) > 0.99 and (b or 1) > 0.99 and (a or 1) > 0.99
        end

        local function applyColors(frame, entries)
            for i = 1, table.getn(entries) do
                local entry = entries[i]
                local texture = resolve(frame, entry[1])
                if texture and texture.SetVertexColor and texture.GetVertexColor and untinted(texture) then
                    texture:SetVertexColor(entry[2], entry[3], entry[4], entry[5])
                end
            end
        end
        GW.ApplyVanillaXmlColors = applyColors

        local createFrame = CreateFrame
        CreateFrame = function(frameType, name, parent, template, a, b, c)
            local frame = createFrame(frameType, name, parent, template, a, b, c)
            if frame and type(template) == "string" then
                for t in string.gfind(template, "[^,%s]+") do
                    local entries = data.templates[t]
                    if entries then applyColors(frame, entries) end
                end
            end
            return frame
        end

        local watcher = CreateFrame("Frame")
        watcher:RegisterEvent("ADDON_LOADED")
        watcher:SetScript("OnEvent", function()
            if arg1 ~= "GW2_UI" then return end
            watcher:UnregisterEvent("ADDON_LOADED")
            for frameName, entries in pairs(data.frames) do
                local frame = getglobal(frameName)
                if frame then applyColors(frame, entries) end
            end
        end)
    end
end
