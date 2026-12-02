---@class GW2
local GW = select(2, ...)

-- Vanilla 1.12.1: keyboard control of the gossip and quest windows (setting immersiveQuesting.dialogKeys),
-- after the dialogUI addon, on the Blizzard frames GW2 UI skins:
--   1-9     the n-th option of a gossip or quest greeting window, or the n-th reward choice of a quest
--   Space   accept a quest, continue, complete (with the chosen reward), or the first option
--   Escape  decline, cancel or close
-- The options get their number in front. While a window is open, the keyboard goes to it; a key it does not use
-- is handed back to the game (that press is lost, the next one works, as in dialogUI).

if not GW.Vanilla then return end

local MAX_OPTIONS = 9

local function Enabled()
    return GW.settings and GW.settings.immersiveQuesting and GW.settings.immersiveQuesting.dialogKeys
end

local function Visible(name)
    local frame = getglobal(name)
    return frame and frame:IsVisible()
end

-- the n-th shown button of a list (the lists are filled from the first button on)
local function ShownButton(prefix, n)
    local count = 0
    for i = 1, 32 do
        local button = getglobal(prefix .. i)
        if not button then return nil end
        if button:IsVisible() then
            count = count + 1
            if count == n then return button end
        end
    end
end

local function NumberOptions(prefix)
    if not Enabled() then return end
    local count = 0
    for i = 1, 32 do
        local button = getglobal(prefix .. i)
        if not button then break end
        if button:IsVisible() and button:GetText() then
            count = count + 1
            local text = string.gsub(button:GetText(), "^%d+%. ", "")
            if count <= MAX_OPTIONS then
                text = count .. ". " .. text
            end
            button:SetText(text)
        end
    end
end

-- the n-th reward the player can choose from (QuestRewardItemN of type "choice")
local function ChooseReward(n)
    local count = 0
    for i = 1, 10 do
        local item = getglobal("QuestRewardItem" .. i)
        if item and item:IsVisible() and item.type == "choice" then
            count = count + 1
            if count == n then
                item:Click()
                return true
            end
        end
    end
end

local function ClickIfShown(name)
    local button = getglobal(name)
    if button and button:IsVisible() and (not button.IsEnabled or button:IsEnabled() == 1 or button:IsEnabled() == true) then
        button:Click()
        return true
    end
end

local function Accept()
    if Visible("QuestFrame") then
        if Visible("QuestFrameDetailPanel") then return ClickIfShown("QuestFrameAcceptButton") end
        if Visible("QuestFrameProgressPanel") then return ClickIfShown("QuestFrameCompleteButton") end
        if Visible("QuestFrameRewardPanel") then return ClickIfShown("QuestFrameCompleteQuestButton") end
        if Visible("QuestFrameGreetingPanel") then
            local button = ShownButton("QuestTitleButton", 1)
            if button then button:Click() return true end
        end
    elseif Visible("GossipFrame") then
        local button = ShownButton("GossipTitleButton", 1)
        if button then button:Click() return true end
    end
end

local function Decline()
    if Visible("QuestFrame") then
        if Visible("QuestFrameDetailPanel") then return ClickIfShown("QuestFrameDeclineButton") end
        HideUIPanel(QuestFrame)
        return true
    elseif Visible("GossipFrame") then
        CloseGossip()
        return true
    end
end

local function PickNumber(n)
    if Visible("QuestFrame") then
        if Visible("QuestFrameRewardPanel") then return ChooseReward(n) end
        if Visible("QuestFrameGreetingPanel") then
            local button = ShownButton("QuestTitleButton", n)
            if button then button:Click() return true end
        end
    elseif Visible("GossipFrame") then
        local button = ShownButton("GossipTitleButton", n)
        if button then button:Click() return true end
    end
end

local keys = CreateFrame("Frame", "GW2VanillaDialogKeys", UIParent)
keys:SetFrameStrata("TOOLTIP")
keys:SetAllPoints(UIParent)
keys:EnableKeyboard(false)
keys:Hide()

local function DialogOpen()
    return Visible("GossipFrame") or Visible("QuestFrame")
end

local function UpdateCapture()
    if Enabled() and DialogOpen() then
        keys:Show()
        keys:EnableKeyboard(true)
    else
        keys:EnableKeyboard(false)
        keys:Hide()
    end
end
GW.UpdateVanillaDialogKeys = UpdateCapture

keys:SetScript("OnKeyDown", function()
    local key = arg1
    local handled
    if key == "ESCAPE" then
        handled = Decline()
    elseif key == "SPACE" then
        handled = Accept()
    elseif key and string.find(key, "^%d$") and key ~= "0" then
        handled = PickNumber(tonumber(key))
    end
    if handled then return end
    -- not ours: give the keyboard back to the game for a moment
    keys:EnableKeyboard(false)
    local resume = GetTime() + 0.05
    keys:SetScript("OnUpdate", function()
        if GetTime() < resume then return end
        keys:SetScript("OnUpdate", nil)
        UpdateCapture()
    end)
end)

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
    for _, name in ipairs({ "GossipFrame", "QuestFrame" }) do
        local frame = getglobal(name)
        if frame then
            frame:HookScript("OnShow", UpdateCapture)
            frame:HookScript("OnHide", UpdateCapture)
        end
    end
    -- the numbers in front of the options
    if type(GossipFrameUpdate) == "function" then
        hooksecurefunc("GossipFrameUpdate", function() NumberOptions("GossipTitleButton") end)
    end
    if type(QuestFrameGreetingPanel_OnShow) == "function" then
        hooksecurefunc("QuestFrameGreetingPanel_OnShow", function() NumberOptions("QuestTitleButton") end)
    end
    -- the quest panels change while the window stays open
    for _, name in ipairs({ "QuestFrameGreetingPanel", "QuestFrameDetailPanel", "QuestFrameProgressPanel", "QuestFrameRewardPanel" }) do
        local panel = getglobal(name)
        if panel then panel:HookScript("OnShow", UpdateCapture) end
    end
end)
