---@class GW2
local GW = select(2, ...)

-- Widget method polyfills.
-- On 1.12 every widget type shares one metatable whose __index is a plain method table, so a method that
-- the modern code expects can be added once per type. Only methods that are still missing are added.

local function noop() end

local function setTexture(getter)
    return function(self)
        local tex = self[getter] and self[getter](self)
        if tex then
            tex:SetTexture(nil)
        end
    end
end

local function setAtlas(getter, setter)
    return function(self, atlas, useAtlasSize)
        local tex = self[getter] and self[getter](self)
        if not tex and self[setter] then
            self[setter](self, "")
            tex = self[getter](self)
        end
        if tex and tex.SetAtlas then
            tex:SetAtlas(atlas, useAtlasSize)
        end
    end
end

-- methods valid on every region / frame
local common = {
    IsForbidden = function() return false end,
    ClearBackdrop = function(self) if self.SetBackdrop then self:SetBackdrop(nil) end end,
    -- 1.12 regions (textures, font strings) have no scale and no scripts; modern ones do
    SetScale = function() end,
    SetTexture = function() end,
    GetScale = function() return 1 end,
    SetScript = function() end,
    GetScript = function() return nil end,
    HookScript = function() end,
    -- the cooldown draw options of the modern Cooldown widget; 1.12 cooldowns are models
    SetDrawBling = function() end,
    SetDrawEdge = function() end,
    SetDrawSwipe = function() end,
    SetSwipeColor = function() end,
    SetHideCountdownNumbers = function() end,
    SetCountdownFont = function() end,
    SetCountdownAbbrevThreshold = function() end,
    -- buttons, check buttons, sliders and edit boxes: Enable()/Disable() under the modern name
    SetEnabled = function(self, enabled)
        if enabled then
            if self.Enable then self:Enable() end
        elseif self.Disable then
            self:Disable()
        end
    end,
    -- 1.12 cooldowns are models driven by CooldownFrame_SetTimer
    SetCooldown = function(self, start, duration, modRate)
        if CooldownFrame_SetTimer then
            CooldownFrame_SetTimer(self, start or 0, duration or 0, (duration or 0) > 0 and 1 or 0)
        end
    end,
    SetIgnoreParentAlpha = noop,
    SetIgnoreParentScale = noop,
    IsIgnoringParentAlpha = function() return false end,
    IsIgnoringParentScale = function() return false end,
    SetSnapToPixelGrid = noop,
    SetTexelSnappingBias = noop,
    IsSnappingToPixelGrid = function() return false end,
    GetTexelSnappingBias = function() return 0 end,
    SetParentKey = function(self, key)
        local parent = self:GetParent()
        if parent and key then
            parent[key] = self
        end
        self.__gwParentKey = key
    end,
    GetParentKey = function(self) return self.__gwParentKey end,
    SetAlphaFromBoolean = function(self, value, alphaIfTrue, alphaIfFalse)
        if value then
            self:SetAlpha(alphaIfTrue == nil and 1 or alphaIfTrue)
        else
            self:SetAlpha(alphaIfFalse == nil and 0 or alphaIfFalse)
        end
    end,
}

local frameOnly = {
    SetFixedFrameStrata = noop,
    SetFixedFrameLevel = noop,
    HasFixedFrameStrata = function() return false end,
    HasFixedFrameLevel = function() return false end,
    SetFlattensRenderLayers = noop,
    SetIsFrameBuffer = noop,
    SetHyperlinkPropagateToParent = noop,
    SetWindow = noop,
    ClearAllHitTestPoints = noop,
    SetAllHitTestPoints = noop,
}

local buttonOnly = {
    ClearNormalTexture = setTexture("GetNormalTexture"),
    ClearPushedTexture = setTexture("GetPushedTexture"),
    ClearHighlightTexture = setTexture("GetHighlightTexture"),
    ClearDisabledTexture = setTexture("GetDisabledTexture"),
    SetNormalAtlas = setAtlas("GetNormalTexture", "SetNormalTexture"),
    SetPushedAtlas = setAtlas("GetPushedTexture", "SetPushedTexture"),
    SetHighlightAtlas = setAtlas("GetHighlightTexture", "SetHighlightTexture"),
    SetDisabledAtlas = setAtlas("GetDisabledTexture", "SetDisabledTexture"),
    SetTextScale = noop,
    GetTextScale = function() return 1 end,
}

local checkOnly = {
    ClearCheckedTexture = setTexture("GetCheckedTexture"),
}

local textureOnly = {
    SetTextureSliceMargins = noop,
    SetTextureSliceMode = noop,
    ClearTextureSlice = noop,
}

local fontStringOnly = {
    SetTextScale = noop,
    GetTextScale = function() return 1 end,
}

local sliderOnly = {
    SetObeyStepOnDrag = noop,
    GetObeyStepOnDrag = function() return false end,
}

local cooldownOnly = {
    SetUseCircularEdge = noop,
    SetCooldownFromDurationObject = noop,
}

local modelOnly = {
    ClearTransform = noop,
    MakeCurrentCameraCustom = noop,
    SetCameraTarget = noop,
    GetCameraTarget = function() return 0, 0, 0 end,
    GetModelFileID = function() return nil end,
    PlayAnimKit = noop,
    SetFacingLeft = noop,
    SetPaused = noop,
}

local messageOnly = {
    ResetAllFadeTimes = noop,
    RemoveAllMessageGroups = function(self) if ChatFrame_RemoveAllMessageGroups then ChatFrame_RemoveAllMessageGroups(self) end end,
    AddMessageGroup = function(self, group) if ChatFrame_AddMessageGroup then ChatFrame_AddMessageGroup(self, group) end end,
    RemoveMessageGroup = function(self, group) if ChatFrame_RemoveMessageGroup then ChatFrame_RemoveMessageGroup(self, group) end end,
    RemoveAllChannels = function(self) if ChatFrame_RemoveAllChannels then ChatFrame_RemoveAllChannels(self) end end,
    AddChannel = function(self, channel) if ChatFrame_AddChannel then ChatFrame_AddChannel(self, channel) end end,
    RemoveChannel = function(self, channel) if ChatFrame_RemoveChannel then ChatFrame_RemoveChannel(self, channel) end end,
}

GW.VanillaWidgetPolyfills = { common = common, frame = frameOnly }

---------------------------------------------------------------------------------------------------
-- 1.12 gives every script object (frames, regions, fonts, animations) ONE shared metatable,
-- _G.__framescript_meta, whose __index is a C function that resolves methods through the object's vtable.
-- There is no method table to add to. The __index is therefore wrapped once: the engine's lookup runs
-- first, and a method it does not know is looked up in GW.VanillaSharedMethods. Engine methods can never be
-- shadowed this way, and every widget type, including ones created later, sees the additions.
---------------------------------------------------------------------------------------------------
--
-- The same wrapper fixes file paths: 1.12 does not accept "/" as a path separator (the texture comes out as a
-- solid green "Solid Texture", a font is not set), and the shared code writes nearly every path with "/".
-- For the engine setters listed in pathMethods a cached wrapper is returned that turns "/" into "\".
---------------------------------------------------------------------------------------------------
-- file data IDs (modern clients) of the few textures the shared code passes by number
local FILE_IDS = {
    -- the square minimap mask: any plain white square does
    [130937] = "Interface\\Buttons\\WHITE8X8",
    [133633] = "Interface\\Buttons\\Button-Backpack-Up", -- the bank's base container icon
    [186178] = "Interface\\CharacterFrame\\TempPortraitAlphaMask", -- the round unit frame portrait mask
}

local function fixPath(path)
    if type(path) == "number" and FILE_IDS[path] then
        return FILE_IDS[path]
    end
    if type(path) == "string" and string.find(path, "/", 1, true) then
        return (string.gsub(path, "/", "\\"))
    end
    return path
end
GW.VanillaFixPath = fixPath

-- 1.12's C SetBackdrop indexes backdrop.insets unconditionally and does not know newer fields; the modern code
-- often leaves insets out. A plain copy (the engine may read it raw) of every field, inherited ones included,
-- with the gaps filled.
local ZERO_INSETS = { left = 0, right = 0, top = 0, bottom = 0 }
local BACKDROP_KEYS = { "bgFile", "edgeFile", "tile", "tileSize", "edgeSize", "insets", "tileEdge" }
local function fixBackdrop(backdrop)
    if type(backdrop) ~= "table" then return backdrop end
    local copy = {}
    for k, v in pairs(backdrop) do copy[k] = v end
    for i = 1, table.getn(BACKDROP_KEYS) do
        local k = BACKDROP_KEYS[i]
        if copy[k] == nil then copy[k] = backdrop[k] end
    end
    copy.bgFile = fixPath(backdrop.bgFile)
    copy.edgeFile = fixPath(backdrop.edgeFile)
    if type(backdrop.insets) ~= "table" then
        copy.insets = ZERO_INSETS
    end
    if backdrop.tileSize == nil then copy.tileSize = 0 end
    if backdrop.edgeSize == nil then copy.edgeSize = 0 end
    return copy
end

local pathMethods = {
    SetTexture = true, SetNormalTexture = true, SetPushedTexture = true, SetHighlightTexture = true, SetDisabledTexture = true,
    SetCheckedTexture = true, SetDisabledCheckedTexture = true, SetStatusBarTexture = true, SetThumbTexture = true,
    SetMask = true, SetMaskTexture = true, SetFont = true,
    SetPlayerTexture = true, SetBlipTexture = true, SetIconTexture = true, SetPOIArrowTexture = true,
    SetCorpsePOIArrowTexture = true, SetStaticPOIArrowTexture = true, SetArrowModel = true, SetPlayerModel = true, SetModel = true, SetSwipeTexture = true, SetEdgeTexture = true, SetBlingTexture = true,
    SetBackdrop = "backdrop",
    SetUnit = "unit",
    SetNormalFontObject = "fontobject", SetHighlightFontObject = "fontobject", SetDisabledFontObject = "fontobject",
    CreateFontString = "fontstring",
    SetToDefaults = "defaults",
    RegisterEvent = "event", RegisterUnitEvent = "event", UnregisterEvent = "event",
}

-- ClassicAPI's menu recycles textures through SetToDefaults(), which on 1.12 keeps the texture coordinates,
-- colour and blend mode of the previous use: a reused radio button kept its sheet coordinates and drew as
-- white rings on the next opening of a dropdown. Reset those too (modern clients reset everything).
local function wrapSetToDefaults(engine)
    return function(self, ...)
        local kind = self.GetObjectType and self:GetObjectType()
        if kind == "FontString" then
            -- the engine reset unlinks the font, and on this client the font object the menu sets next
            -- does not come back: a pooled font string then shows no text. Reset it in Lua, keeping the font.
            self:ClearAllPoints()
            self:SetWidth(0)
            self:SetHeight(0)
            self:SetAlpha(1)
            self:Show()
            if not self:GetFont() and GameFontHighlight then
                self:SetFontObject(GameFontHighlight)
            end
            if self:GetFont() then self:SetText("") end
            self:SetTextColor(1, 1, 1, 1)
            self:SetShadowColor(0, 0, 0, 1)
            self:SetShadowOffset(0, 0)
            self:SetJustifyH("CENTER")
            self:SetJustifyV("MIDDLE")
            return
        end
        local a, b = engine(self, ...)
        if kind == "Texture" then
            rawset(self, "SetAlpha", nil) -- hooks GW put on a menu highlight stay on the pooled texture otherwise
            self:SetTexCoord(0, 1, 0, 1)
            self:SetVertexColor(1, 1, 1, 1)
            self:SetBlendMode("BLEND")
            self:SetAlpha(1)
        end
        return a, b
    end
end

-- 1.12 PlayerModel:SetUnit errors on a token that names no unit ("none", a missing target); modern clients clear
local function wrapSetUnit(engine)
    return function(self, unit, ...)
        if type(unit) ~= "string" or unit == "none" or unit == "" or not UnitExists(unit) then
            if self.ClearModel then self:ClearModel() end
            return
        end
        return engine(self, unit, ...)
    end
end

-- 1.12 errors on SetText for a font string that has no font yet; modern clients use a default font
local function wrapCreateFontString(engine)
    return function(self, ...)
        local fs = engine(self, ...)
        local template = select(3, ...)
        if fs and template == nil and fs.GetFont and not fs:GetFont() then
            fs:SetFontObject(GameFontHighlight)
        end
        return fs
    end
end

local sharedMethods
do
    local meta = getmetatable(UIParent)
    local engineIndex = meta and meta.__index
    if type(engineIndex) == "function" then
        if meta.__gwVanillaShared then
            sharedMethods = meta.__gwVanillaShared
        else
            sharedMethods = {}
            meta.__gwVanillaShared = sharedMethods
            local wrapped = setmetatable({}, { __mode = "k" })
            meta.__index = function(object, key)
                local value = engineIndex(object, key)
                if value == nil then
                    return sharedMethods[key]
                end
                local kind = pathMethods[key]
                if kind and type(value) == "function" then
                    local wrapper = wrapped[value]
                    if not wrapper then
                        local engine = value
                        if kind == "unit" then
                            wrapper = wrapSetUnit(engine)
                        elseif kind == "fontobject" then
                            -- 1.12 refuses a button font object that is (or follows) the one of its own label
                            -- ("Can't create a font object loop"); modern clients accept it. Keep the current one.
                            wrapper = function(self, ...)
                                local ok, err = pcall(engine, self, ...)
                                if not ok and not string.find(tostring(err), "font object loop", 1, true) then
                                    error(err, 2)
                                end
                            end
                        elseif kind == "fontstring" then
                            wrapper = wrapCreateFontString(engine)
                        elseif kind == "event" then
                            -- ClassicAPI (since 2026-11-24) throws on an event 1.12 does not have; the Era code
                            -- registers some unguarded (PLAYER_SPECIALIZATION_CHANGED), which aborted the file
                            wrapper = function(self, ...)
                                local ok, err = pcall(engine, self, ...)
                                if not ok then
                                    if string.find(tostring(err), "unknown event", 1, true) then return false end
                                    error(err, 2)
                                end
                                return err
                            end
                        elseif kind == "defaults" then
                            wrapper = wrapSetToDefaults(engine)
                        elseif kind == "backdrop" then
                            -- forward exactly the caller's arguments: 1.12's C methods look at the argument count
                            wrapper = function(self, backdrop, ...)
                                return engine(self, fixBackdrop(backdrop), ...)
                            end
                        else
                            wrapper = function(self, path, ...)
                                return engine(self, fixPath(path), ...)
                            end
                        end
                        wrapped[value] = wrapper
                    end
                    return wrapper
                end
                return value
            end
        end
    end
end
GW.VanillaSharedMethods = sharedMethods

-- the table new methods for this widget's type go into (used by Core\API\toolkit.lua as well)
function GW.WidgetMethodTable(object)
    local mt = object and getmetatable(object)
    local index = mt and mt.__index
    if type(index) == "table" then
        return index
    end
    return sharedMethods
end

local function install(object, ...)
    if not object then return end
    local index = GW.WidgetMethodTable(object)
    if type(index) ~= "table" then return end
    for i = 1, select("#", ...) do
        local methods = select(i, ...)
        for name, func in pairs(methods) do
            if index[name] == nil then
                index[name] = func
            end
        end
    end
end
GW.VanillaInstallWidgetMethods = install

local function try(frameType, name, template)
    local ok, object = pcall(CreateFrame, frameType, name, UIParent, template)
    if ok and object then
        object:Hide()
        return object
    end
end

local host = CreateFrame("Frame", nil, UIParent)
host:Hide()

install(host, common, frameOnly)
install(host:CreateTexture(), common, textureOnly)
install(host:CreateFontString(), common, fontStringOnly)
install(try("Button"), common, frameOnly, buttonOnly)
install(try("CheckButton"), common, frameOnly, buttonOnly, checkOnly)
install(try("StatusBar"), common, frameOnly)
install(try("Slider"), common, frameOnly, sliderOnly)
install(try("EditBox"), common, frameOnly)
install(try("ScrollFrame"), common, frameOnly)
install(try("MessageFrame"), common, frameOnly)
install(try("ScrollingMessageFrame"), common, frameOnly, messageOnly)
install(try("SimpleHTML"), common, frameOnly)
install(try("ColorSelect"), common, frameOnly)
install(try("Model"), common, frameOnly, modelOnly)
install(try("PlayerModel"), common, frameOnly, modelOnly)
install(try("DressUpModel"), common, frameOnly, modelOnly)
install(try("TabardModel"), common, frameOnly, modelOnly)
install(try("Cooldown"), common, frameOnly, cooldownOnly)
install(try("GameTooltip", "GW2_UIVanillaProbeTooltip", "GameTooltipTemplate"), common, frameOnly)
install(Minimap, common, frameOnly)
install(WorldFrame, common, frameOnly)

-- every other widget type the Blizzard UI has already created (Minimap, TaxiRouteFrame, MovieFrame, ...)
if EnumerateFrames then
    local frame = EnumerateFrames()
    while frame do
        install(frame, common, frameOnly)
        frame = EnumerateFrames(frame)
    end
end
-- the shared tooltips: give them the most used polyfill directly as a field as well, in case a tooltip's
-- method table differs from the one probed above
for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "WorldMapTooltip" }) do
    local tip = getfenv(0)[name]
    if tip and tip.IsForbidden == nil then
        tip.IsForbidden = common.IsForbidden
    end
end

-- font objects (GameFontNormal & co.) share their own method table
install(GameFontNormal, { IsForbidden = common.IsForbidden })
if DropdownButton == nil then
    install(try("DropdownButton"), common, frameOnly, buttonOnly)
end
install(try("EventFrame"), common, frameOnly)
install(try("EventButton"), common, frameOnly, buttonOnly)
if host.CreateMaskTexture then
    local ok, mask = pcall(host.CreateMaskTexture, host)
    if ok then install(mask, common, textureOnly) end
end
if host.CreateAnimationGroup then
    local ok, group = pcall(host.CreateAnimationGroup, host)
    if ok and group then
        install(group, { IsForbidden = common.IsForbidden, SetParentKey = common.SetParentKey, GetParentKey = common.GetParentKey })
    end
end
