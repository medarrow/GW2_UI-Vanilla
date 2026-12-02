---@class GW2
local GW = select(2, ...)

-- SecureHandler emulation.
-- ClassicAPI ships SecureActionButton/SecureUnitButton and the state drivers, but not the SecureHandler
-- templates (restricted snippets). 1.12 has neither taint nor combat lockdown, so the snippets can simply be
-- compiled as ordinary functions. This file provides the Lua half; secure.xml provides the templates.

local _G = getfenv(0)
local loadstring, setfenv, setmetatable, type, pcall, tostring = loadstring, setfenv, setmetatable, type, pcall, tostring

-- environment the snippets run in: globals plus the few restricted-only helpers the shared code uses
local env = setmetatable({}, { __index = _G })
env.PlayerInCombat = function() return UnitAffectingCombat("player") and true or false end
env.PlayerInGroup = function()
    if GetNumRaidMembers() > 0 then return "raid" end
    if GetNumPartyMembers() > 0 then return "party" end
    return nil
end
env.UnitTargetsVehicleInRaidUI = function() return false end
env.UnitHasVehicleUI = function() return false end
env.newtable = function(...) return { ... } end

local compiled = {}
local reported = {}

local function report(what, err)
    err = tostring(err)
    if not reported[err] then
        reported[err] = true
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffffedbaGW2 UI|r secure snippet (" .. tostring(what) .. "): " .. err)
        end
    end
end

local function compile(body, args)
    if type(body) ~= "string" then return nil end
    local key = args .. "\1" .. body
    local func = compiled[key]
    if func == nil then
        local chunk, err = loadstring("return function(" .. args .. ") " .. body .. "\nend", "GW2 secure snippet")
        if chunk then
            setfenv(chunk, env)
            func = chunk()
        else
            report("compile", err)
            func = false
        end
        compiled[key] = func
    end
    return func or nil
end

local function run(what, func, ...)
    if not func then return end
    local ok, a, b = pcall(func, ...)
    if not ok then
        report(what, a)
        return nil
    end
    return a, b
end

-- snippet runners --------------------------------------------------------------------------------------
local function RunSnippet(self, body, ...)
    return run("Run", compile(body, "self, ..."), self, ...)
end

local function RunAttribute(self, name, ...)
    return RunSnippet(self, self:GetAttribute(name), ...)
end

local function Execute(self, body)
    return run("Execute", compile(body, "self, owner, control"), self, self, self)
end

local function SetFrameRef(self, label, ref)
    self:SetAttribute("frameref-" .. label, ref)
end

local function GetFrameRef(self, label)
    return self:GetAttribute("frameref-" .. label)
end

local function CallMethod(self, name, ...)
    local method = self[name]
    if type(method) == "function" then
        return method(self, ...)
    end
end

local function ChildUpdate(self, snippetid, message)
    local key = snippetid and ("_childupdate-" .. snippetid) or "_childupdate"
    local children = { self:GetChildren() }
    for i = 1, table.getn(children) do
        local child = children[i]
        local body = child:GetAttribute(key) or child:GetAttribute("_childupdate")
        if body then
            run("ChildUpdate", compile(body, "self, scriptid, message"), child, snippetid, message)
        end
    end
end

local function GetChildList(self, tbl)
    tbl = tbl or {}
    local children = { self:GetChildren() }
    for i = 1, table.getn(children) do
        table.insert(tbl, children[i])
    end
    return tbl
end

-- every wrapped pre-body is compiled as function(self, a1, a2, a3, owner, control); the script's own
-- argument names are provided as locals in front of the snippet
local wrapArgs = {
    OnClick = "local button, down = a1, a2 ",
    OnDoubleClick = "local button, down = a1, a2 ",
    PreClick = "local button, down = a1, a2 ",
    PostClick = "local button, down = a1, a2 ",
    OnEnter = "local motion = a1 ",
    OnLeave = "local motion = a1 ",
    OnMouseDown = "local button = a1 ",
    OnMouseUp = "local button = a1 ",
    OnMouseWheel = "local delta = a1 ",
    OnDragStart = "local button = a1 ",
    OnAttributeChanged = "local name, value = a1, a2 ",
    OnValueChanged = "local value = a1 ",
}

-- header:WrapScript(frame, script, preBody [, postBody])
local function WrapScript(header, frame, script, preBody, postBody)
    if type(frame) ~= "table" or type(script) ~= "string" then return end
    local pre = type(preBody) == "string" and compile((wrapArgs[script] or "") .. preBody, "self, a1, a2, a3, owner, control") or nil
    local post = compile(postBody, "self, message, button, down, owner, control")
    local original = frame:GetScript(script)
    frame.__gwWrapped = frame.__gwWrapped or {}
    frame.__gwWrapped[script] = original or false
    frame:SetScript(script, function(self, a1, a2, a3)
        local allow, message = true, nil
        if pre then
            local ok, r1, r2 = pcall(pre, self, a1, a2, a3, header, header)
            if not ok then
                report(script, r1)
            elseif script == "OnClick" or script == "PreClick" then
                -- a click pre-body may return false to swallow the click, or a replacement button
                if r1 == false then allow = false end
                if type(r1) == "string" then a1 = r1 end
                message = r2
            else
                if r1 == false then allow = false end
                message = r2 or r1
            end
        end
        if allow and original then
            original(self, a1, a2, a3)
        end
        if post and allow then
            run(script, post, self, message, a1, a2, header, header)
        end
    end)
end

local function UnwrapScript(header, frame, script)
    if frame and frame.__gwWrapped and frame.__gwWrapped[script] ~= nil then
        frame:SetScript(script, frame.__gwWrapped[script] or nil)
        frame.__gwWrapped[script] = nil
    end
end

local function SetBindingClick(self, priority, key, name, button)
    if SetOverrideBindingClick then
        if type(name) == "table" then name = name:GetName() end
        SetOverrideBindingClick(self, priority, key, name, button)
    end
end

local function SetBinding(self, priority, key, action)
    if SetOverrideBinding then
        SetOverrideBinding(self, priority, key, action)
    end
end

local function ClearBindings(self)
    if ClearOverrideBindings then
        ClearOverrideBindings(self)
    end
end

local function GetMousePosition(self)
    local x, y = GetCursorPosition()
    local scale = self:GetEffectiveScale()
    local left, bottom, width, height = self:GetRect()
    if not left or not width or width == 0 or height == 0 then return nil end
    x, y = (x / scale - left) / width, (y / scale - bottom) / height
    if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
    return x, y
end

local function IsUnderMouse(self)
    return self:IsVisible() and MouseIsOver and MouseIsOver(self) and true or false
end

-- these are added to every frame type (see widgets.lua); the names do not collide with 1.12 widget methods
local secureMethods = {
    Run = RunSnippet,
    RunFor = function(self, other, body, ...) return RunSnippet(other, body, ...) end,
    RunAttribute = RunAttribute,
    Execute = Execute,
    SetFrameRef = SetFrameRef,
    GetFrameRef = GetFrameRef,
    CallMethod = CallMethod,
    ChildUpdate = ChildUpdate,
    GetChildList = GetChildList,
    WrapScript = WrapScript,
    UnwrapScript = UnwrapScript,
    SetBindingClick = SetBindingClick,
    SetBinding = SetBinding,
    ClearBindings = ClearBindings,
    GetMousePosition = GetMousePosition,
    IsUnderMouse = IsUnderMouse,
    RegisterAutoHide = function() end,
    UnregisterAutoHide = function() end,
    AddToAutoHide = function() end,
}

do
    local install = GW.VanillaInstallWidgetMethods
    local types = { "Frame", "Button", "CheckButton", "StatusBar", "Slider", "EditBox", "ScrollFrame", "PlayerModel", "Cooldown",
        "EventFrame", "EventButton" }
    for i = 1, table.getn(types) do
        local ok, object = pcall(CreateFrame, types[i], nil, UIParent)
        if ok and object then
            object:Hide()
            install(object, secureMethods)
        end
    end
end

if SecureHandlerExecute == nil then
    function SecureHandlerExecute(frame, body) return Execute(frame, body) end
end
if SecureHandlerWrapScript == nil then
    function SecureHandlerWrapScript(frame, script, header, preBody, postBody) return WrapScript(header, frame, script, preBody, postBody) end
end
if SecureHandlerUnwrapScript == nil then
    function SecureHandlerUnwrapScript(frame, script) return UnwrapScript(frame, frame, script) end
end
if SecureHandlerSetFrameRef == nil then
    function SecureHandlerSetFrameRef(frame, label, ref) return SetFrameRef(frame, label, ref) end
end

-- template script handlers (referenced by secure.xml) ----------------------------------------------------
local function attributeSnippet(self, name, args, ...)
    local body = self:GetAttribute(name)
    if body then
        return run(name, compile(body, args), self, ...)
    end
end

function GwSecureHandler_OnAttributeChanged(self, name, value)
    if type(name) ~= "string" then return end
    local first = string.sub(name, 1, 1)
    if first == "_" then return end
    if string.sub(name, 1, 6) == "state-" then
        local stateid = string.sub(name, 7)
        attributeSnippet(self, "_onstate-" .. stateid, "self, stateid, newstate", stateid, value)
    elseif string.sub(name, 1, 9) ~= "frameref-" then
        attributeSnippet(self, "_onattributechanged", "self, name, value", name, value)
    end
end

function GwSecureHandler_OnClick(self, button, down)
    attributeSnippet(self, "_onclick", "self, button, down", button, down)
end

function GwSecureHandler_OnDoubleClick(self, button, down)
    attributeSnippet(self, "_ondoubleclick", "self, button, down", button, down)
end

function GwSecureHandler_OnShow(self)
    attributeSnippet(self, "_onshow", "self")
end

function GwSecureHandler_OnHide(self)
    attributeSnippet(self, "_onhide", "self")
end

function GwSecureHandler_OnEnter(self)
    attributeSnippet(self, "_onenter", "self")
end

function GwSecureHandler_OnLeave(self)
    attributeSnippet(self, "_onleave", "self")
end

function GwSecureHandler_OnMouseDown(self, button)
    attributeSnippet(self, "_onmousedown", "self, button", button)
end

function GwSecureHandler_OnMouseUp(self, button)
    attributeSnippet(self, "_onmouseup", "self, button", button)
end

function GwSecureHandler_OnMouseWheel(self, delta)
    attributeSnippet(self, "_onmousewheel", "self, delta", delta)
end

function GwSecureHandler_OnDragStart(self, button)
    attributeSnippet(self, "_ondragstart", "self, button", button)
end

function GwSecureHandler_OnReceiveDrag(self)
    attributeSnippet(self, "_onreceivedrag", "self")
end

---------------------------------------------------------------------------------------------------
-- HybridScrollFrame (used by the shared list templates). Minimal implementation of the Blizzard helper API.
---------------------------------------------------------------------------------------------------
if HybridScrollFrame_CreateButtons == nil then
    function HybridScrollFrame_GetOffset(self)
        return math.floor(self.offset or 0), (self.offset or 0) - math.floor(self.offset or 0)
    end

    function HybridScrollFrame_SetOffset(self, offset)
        local buttonHeight = self.buttonHeight or 1
        self.offset = offset / buttonHeight
        if self.scrollChild then
            self:SetVerticalScroll(0)
        end
        if self.update then
            self.update(self)
        end
    end

    function HybridScrollFrame_OnValueChanged(self, value)
        local scrollFrame = self:GetParent()
        HybridScrollFrame_SetOffset(scrollFrame, value or 0)
    end

    function HybridScrollFrame_GetButtons(self)
        return self.buttons
    end

    function HybridScrollFrame_GetButtonIndex(self, button)
        if not self.buttons then return nil end
        for i = 1, table.getn(self.buttons) do
            if self.buttons[i] == button then return i end
        end
    end

    function HybridScrollFrame_Update(self, totalHeight, displayedHeight)
        local range = math.floor((totalHeight or 0) - self:GetHeight() + 0.5)
        local scrollBar = self.scrollBar or self.ScrollBar
        if range > 0 and scrollBar then
            local minVal = scrollBar:GetMinMaxValues()
            if math.floor(scrollBar:GetValue()) >= math.floor(range) then
                scrollBar:SetMinMaxValues(0, range)
                if range < scrollBar:GetValue() then
                    scrollBar:SetValue(range)
                end
            else
                scrollBar:SetMinMaxValues(minVal or 0, range)
            end
            if scrollBar.Enable then scrollBar:Enable() end
            scrollBar:Show()
        elseif scrollBar then
            scrollBar:SetValue(0)
            scrollBar:SetMinMaxValues(0, 0)
            if scrollBar.doNotHide then
                if scrollBar.Disable then scrollBar:Disable() end
            else
                scrollBar:Hide()
            end
        end
        self.range = range
        self.totalHeight = totalHeight
        if self.scrollChild then
            self.scrollChild:SetHeight(displayedHeight or self:GetHeight())
        end
        if self.UpdateScrollChildRect then
            self:UpdateScrollChildRect()
        end
    end

    function HybridScrollFrame_CreateButtons(self, buttonTemplate, initialOffsetX, initialOffsetY, initialPoint, initialRelative, offsetX, offsetY, point, relativePoint)
        local scrollChild = self.scrollChild or (self.GetScrollChild and self:GetScrollChild())
        if not scrollChild then return end
        self.scrollChild = scrollChild
        local parentName = self:GetName()
        local buttonName = parentName and (parentName .. "Button") or nil
        initialPoint = initialPoint or "TOPLEFT"
        initialRelative = initialRelative or "TOPLEFT"
        point = point or "TOPLEFT"
        relativePoint = relativePoint or "BOTTOMLEFT"
        offsetX = offsetX or 0
        offsetY = offsetY or 0
        local buttons = self.buttons
        local button
        if buttons then
            button = buttons[1]
        else
            button = CreateFrame("BUTTON", buttonName and (buttonName .. 1) or nil, scrollChild, buttonTemplate)
            button:SetPoint(initialPoint, scrollChild, initialRelative, initialOffsetX or 0, initialOffsetY or 0)
            buttons = { button }
        end
        local buttonHeight = button:GetHeight() - offsetY
        if buttonHeight <= 0 then buttonHeight = 1 end
        self.buttonHeight = buttonHeight
        local numButtons = math.ceil(self:GetHeight() / buttonHeight) + 1
        for i = table.getn(buttons) + 1, numButtons do
            button = CreateFrame("BUTTON", buttonName and (buttonName .. i) or nil, scrollChild, buttonTemplate)
            button:SetPoint(point, buttons[i - 1], relativePoint, offsetX, offsetY)
            table.insert(buttons, button)
        end
        scrollChild:SetWidth(self:GetWidth())
        scrollChild:SetHeight(numButtons * buttonHeight)
        self:SetVerticalScroll(0)
        if self.UpdateScrollChildRect then self:UpdateScrollChildRect() end
        self.buttons = buttons
        self.offset = self.offset or 0
        local scrollBar = self.scrollBar or self.ScrollBar
        if scrollBar then
            scrollBar:SetMinMaxValues(0, numButtons * buttonHeight)
            scrollBar.buttonHeight = buttonHeight
            scrollBar:SetValueStep(buttonHeight)
            scrollBar:SetValue(0)
        end
    end

    function HybridScrollFrame_OnMouseWheel(self, delta, stepSize)
        local scrollBar = self.scrollBar or self.ScrollBar
        if not scrollBar or not scrollBar:IsVisible() then return end
        local minVal, maxVal = scrollBar:GetMinMaxValues()
        stepSize = stepSize or self.stepSize or self.buttonHeight or 20
        local value = scrollBar:GetValue() - (delta or 0) * stepSize
        if value < minVal then value = minVal end
        if value > maxVal then value = maxVal end
        scrollBar:SetValue(value)
    end

    function GwHybridScrollFrame_OnLoad(self)
        self.scrollChild = self.scrollChild or (self.GetScrollChild and self:GetScrollChild())
        if self.EnableMouseWheel then self:EnableMouseWheel(true) end
    end
end
