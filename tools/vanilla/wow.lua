-- Minimal WoW 1.12 + ClassicAPI UI emulator used to smoke-test addon loading.
-- Not a faithful client: widgets store state, unknown *known-named* methods use
-- name heuristics, unknown methods are nil (so calling them errors like the client).
local H = {}
H.errors, H.missingTemplates, H.log = {}, {}, {}
H.methods = {}      -- set of method names that exist (filled from python)
H.templates = {}    -- name -> {node=, src=}
H.intrinsics = {}
H.phase = "boot"
local unpack, type, pairs, ipairs, select, tostring = unpack, type, pairs, ipairs, select, tostring
local rawget, rawset, setmetatable, getmetatable = rawget, rawset, setmetatable, getmetatable

local S = setmetatable({}, { __mode = "k" }) -- widget state
H.S = S
local W = {}                                 -- implemented methods
local generic = {}
local allEvents = {}
H.allEvents = allEvents

local function note(kind, msg)
    local k = kind .. ": " .. msg
    if not H.log[k] then H.log[k] = 0 end
    H.log[k] = H.log[k] + 1
end
H.note = note

local function traceback(e)
    return debug.traceback(tostring(e), 2)
end
function H.call(what, f, ...)
    local args, n = { ... }, select("#", ...)
    local ok, err = xpcall(function() return f(unpack(args, 1, n)) end, traceback)
    if not ok then
        local first = tostring(err):match("^[^\n]*") or "?"
        local key = first
        if not H.errors[key] then
            H.errors[key] = { count = 0, what = what, tb = err, phase = H.phase, order = (H.nerr or 0) }
            H.nerr = (H.nerr or 0) + 1
        end
        H.errors[key].count = H.errors[key].count + 1
    end
    return ok, err
end

local function genericMethod(name)
    local g = generic[name]
    if g then return g end
    if name:find("^Is") or name:find("^Has") or name:find("^Can") or name:find("^Does") then
        g = function() return false end
    elseif name:find("Width$") or name:find("Height$") or name:find("^GetNum") or name:find("Level$") or name:find("Scale$")
        or name:find("Alpha$") or name:find("Offset$") or name:find("Spacing$") or name:find("Duration$") or name:find("Progress$")
        or name:find("Left$") or name:find("Right$") or name:find("Top$") or name:find("Bottom$") or name:find("Size$")
        or name:find("Range$") or name:find("Position$") or name:find("Step$") or name:find("Letters$") or name:find("Lines$")
        or name:find("Order$") or name:find("Degrees$") or name:find("Radians$") or name:find("Elapsed$") or name:find("Rotation$") or name:find("Facing$") then
        if name:find("^Get") then g = function() return 0 end else g = function() end end
    elseif name:find("Color$") and name:find("^Get") then
        g = function() return 1, 1, 1, 1 end
    else
        g = function() end
    end
    generic[name] = g
    return g
end

local WMT = {}
WMT.__index = function(t, k) return W[k] end  -- 1.12: one shared metatable with a function __index
setmetatable(W, { __index = function(t, k)
    if type(k) == "string" and H.methods[k] then return genericMethod(k) end
    return nil
end })
H.WMT = WMT

local function new(objType, name, parent)
    local o = setmetatable({ [0] = newproxy() }, WMT)
    S[o] = { type = objType, name = name, parent = parent, scripts = {}, shown = true, children = {}, regions = {},
        attrs = {}, w = 100, h = 20, events = {}, alpha = 1, scale = 1, level = 1, text = nil, id = 0, strata = "MEDIUM", points = {} }
    if parent and S[parent] then
        local ps = S[parent]
        if objType == "Texture" or objType == "FontString" or objType == "MaskTexture" or objType == "Line" then
            ps.regions[#ps.regions + 1] = o
        elseif objType ~= "AnimationGroup" and objType ~= "Animation" then
            ps.children[#ps.children + 1] = o
        end
    end
    if name and name ~= "" then _G[name] = o end
    return o
end
H.new = new

local function sub(self, key, objType)
    local s = S[self]
    if not s[key] then s[key] = new(objType or "Texture", nil, self) end
    return s[key]
end

function W:GetName() return S[self].name end
function W:GetDebugName() return S[self].name or "anon" end
function W:GetParent() return S[self].parent end
function W:SetParent(p) if type(p) == "string" then p = _G[p] end S[self].parent = p end
function W:GetObjectType() return S[self].type end
function W:IsObjectType(t) return S[self].type == t or t == "Frame" or t == "Region" end
function W:IsForbidden() return false end
function W:Show() local s = S[self]; if not s.shown then s.shown = true; local f = s.scripts.OnShow; if f then H.call("OnShow", f, self) end end end
function W:Hide() local s = S[self]; if s.shown then s.shown = false; local f = s.scripts.OnHide; if f then H.call("OnHide", f, self) end end end
function W:SetShown(b) if b then self:Show() else self:Hide() end end
function W:IsShown() return S[self].shown end
function W:IsVisible()
    local o = self
    while o do
        if not S[o] or not S[o].shown then return false end
        o = S[o].parent
    end
    return true
end
function W:SetScript(n, f) S[self].scripts[n] = f end
function W:GetScript(n) return S[self].scripts[n] end
function W:HasScript() return true end
function W:HookScript(n, f)
    local old = S[self].scripts[n]
    if old then
        S[self].scripts[n] = function(...) old(...) return f(...) end
    else
        S[self].scripts[n] = f
    end
end
function W:RegisterEvent(e) S[self].events[e] = true; allEvents[e] = allEvents[e] or {}; allEvents[e][self] = true; return true end
function W:RegisterUnitEvent(e) return W.RegisterEvent(self, e) end
function W:UnregisterEvent(e) S[self].events[e] = nil; if allEvents[e] then allEvents[e][self] = nil end end
function W:UnregisterAllEvents() for e in pairs(S[self].events) do if allEvents[e] then allEvents[e][self] = nil end end S[self].events = {} end
function W:RegisterAllEvents() end
function W:IsEventRegistered(e) return S[self].events[e] and true or false end
function W:CreateTexture(name, layer, tpl) local t = new("Texture", name, self); if tpl then H.applyTemplates(t, tpl, true) end return t end
function W:CreateMaskTexture(name) return new("MaskTexture", name, self) end
function W:CreateLine(name) return new("Line", name, self) end
function W:CreateFontString(name, layer, tpl) local t = new("FontString", name, self); if tpl then H.applyTemplates(t, tpl, true) end return t end
function W:CreateAnimationGroup(name, tpl) local g = new("AnimationGroup", name, self); S[g].anims = {}; return g end
function W:CreateAnimation(t, name) local a = new(t or "Animation", name, self); local s = S[self]; s.anims = s.anims or {}; s.anims[#s.anims + 1] = a; return a end
function W:GetAnimations() return unpack(S[self].anims or {}) end
function W:GetAnimationGroups() return end
function W:GetChildren() return unpack(S[self].children) end
function W:GetRegions() return unpack(S[self].regions) end
function W:GetNumChildren() return #S[self].children end
function W:GetNumRegions() return #S[self].regions end
function W:SetWidth(w) S[self].w = w end
function W:SetHeight(h) S[self].h = h end
function W:SetSize(w, h) S[self].w = w; S[self].h = h or w end
function W:GetWidth() return S[self].w end
function W:GetHeight() return S[self].h end
function W:GetSize() return S[self].w, S[self].h end
function W:GetUnscaledSize() return S[self].w, S[self].h end
function W:GetUnscaledWidth() return S[self].w end
function W:GetUnscaledHeight() return S[self].h end
function W:GetLeft() return 0 end
function W:GetRight() return S[self].w end
function W:GetTop() return S[self].h end
function W:GetBottom() return 0 end
function W:GetPointByName(name) return name, S[self].parent, name, 0, 0 end
function W:GetStringWidth() return 50 end
function W:GetStringHeight() return 12 end
function W:GetUnboundedStringWidth() return 50 end
function W:GetWrappedWidth() return 50 end
function W:GetLineHeight() return 12 end
function W:GetCenter() return 500, 400 end
function W:GetRect() return 0, 0, S[self].w, S[self].h end
function W:GetScaledRect() return 0, 0, S[self].w, S[self].h end
function W:GetBoundsRect() return 0, 0, S[self].w, S[self].h end
function W:SetPoint(...) local p = S[self].points; p[#p + 1] = { ... } end
function W:ClearAllPoints() S[self].points = {} end
function W:SetAllPoints() end
function W:GetNumPoints() return #S[self].points end
function W:GetPoint(i)
    local p = S[self].points[i or 1]
    if not p then return nil end
    local point, rel, relPoint, x, y = p[1], p[2], p[3], p[4], p[5]
    if type(rel) == "number" then x, y, rel, relPoint = rel, relPoint, nil, nil end
    if type(rel) == "string" and _G[rel] then rel = _G[rel] end
    return point, rel or S[self].parent, relPoint or point, x or 0, y or 0
end
function W:SetAttribute(k, v)
    S[self].attrs[k] = v
    local f = S[self].scripts.OnAttributeChanged
    if f then H.call("OnAttributeChanged", f, self, k, v) end
end
function W:SetAttributeNoHandler(k, v) S[self].attrs[k] = v end
function W:GetAttribute(a, b, c)
    local at = S[self].attrs
    if b ~= nil or c ~= nil then
        a, c = a or "", c or ""
        local v = at[a .. b .. c]; if v ~= nil then return v end
        v = at["*" .. b .. c]; if v ~= nil then return v end
        v = at[a .. b .. "*"]; if v ~= nil then return v end
        v = at["*" .. b .. "*"]; if v ~= nil then return v end
        return at[b]
    end
    return at[a]
end
function W:ClearAttribute(k) S[self].attrs[k] = nil end
function W:SetText(t) S[self].text = t end
function W:SetFormattedText(f, ...) S[self].text = string.format(f, ...) end
function W:GetText() return S[self].text end
function W:SetID(i) S[self].id = i end
function W:GetID() return S[self].id end
function W:SetFrameLevel(l) S[self].level = l end
function W:GetFrameLevel() return S[self].level end
function W:SetFrameStrata(s) S[self].strata = s end
function W:GetFrameStrata() return S[self].strata end
function W:GetDrawLayer() return "ARTWORK", 0 end
function W:SetAlpha(a) S[self].alpha = a end
function W:GetAlpha() return S[self].alpha end
function W:GetEffectiveAlpha() return S[self].alpha end
function W:SetScale(a) S[self].scale = a end
function W:GetScale() return S[self].scale end
function W:GetEffectiveScale() return S[self].scale end
function W:SetFont(f) S[self].font = f return true end
function W:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function W:CopyFontObject(f)
    if type(f) == "string" then f = _G[f] end
    if f == nil then error("Usage: " .. tostring(S[self].name) .. ":CopyFontObject(font or \"font\")", 2) end
end
function W:GetFontObject() return GameFontNormal end
function W:GetJustifyH() return "LEFT" end
function W:GetJustifyV() return "MIDDLE" end
function W:GetShadowOffset() return 1, -1 end
function W:SetMinMaxValues(a, b) S[self].min = a; S[self].max = b end
function W:GetMinMaxValues() return S[self].min or 0, S[self].max or 1 end
function W:SetValue(v) S[self].value = v end
function W:GetValue() return S[self].value or 0 end
function W:GetValueStep() return 1 end
function W:GetStatusBarTexture() return sub(self, "bartex") end
function W:GetNormalTexture() return sub(self, "normaltex") end
function W:GetPushedTexture() return sub(self, "pushedtex") end
function W:GetHighlightTexture() return sub(self, "hltex") end
function W:GetCheckedTexture() return sub(self, "checkedtex") end
function W:GetDisabledTexture() return sub(self, "disabledtex") end
function W:GetDisabledCheckedTexture() return sub(self, "dischecktex") end
function W:GetThumbTexture() return sub(self, "thumbtex") end
function W:GetSwipeTexture() return sub(self, "swipetex") end
function W:GetFontString() return sub(self, "fontstring", "FontString") end
function W:GetCountdownFontString() return sub(self, "cdfs", "FontString") end
function W:GetTitleRegion() return sub(self, "titleregion", "Region") end
function W:CreateTitleRegion() return sub(self, "titleregion", "Region") end
function W:SetScrollChild(c) S[self].scrollchild = c end
function W:GetScrollChild() return S[self].scrollchild end
function W:GetTexture() return S[self].tex end
function W:SetTexture(t) S[self].tex = t; return true end
function W:GetAtlas() return nil end
function W:GetTexCoord() return 0, 0, 0, 1, 1, 0, 1, 1 end
function W:GetBackdrop() return S[self].backdrop end
function W:SetBackdrop(b) S[self].backdrop = b end
function W:GetBackdropColor() return 0, 0, 0, 1 end
function W:GetBackdropBorderColor() return 1, 1, 1, 1 end
function W:GetTextColor() return 1, 1, 1, 1 end
function W:GetVertexColor() return 1, 1, 1, 1 end
function W:GetStatusBarColor() return 1, 1, 1, 1 end
function W:GetShadowColor() return 0, 0, 0, 1 end
function W:GetChecked() return S[self].checked end
function W:SetChecked(c) S[self].checked = c end
function W:IsEnabled() return not S[self].disabled end
function W:Enable() S[self].disabled = nil end
function W:Disable() S[self].disabled = true end
function W:SetEnabled(e) S[self].disabled = not e or nil end
function W:IsMouseEnabled() return true end
function W:GetButtonState() return "NORMAL" end
function W:GetOrientation() return "HORIZONTAL" end
function W:GetBlendMode() return "BLEND" end
function W:GetOwner() return S[self].owner end
function W:SetOwner(o) S[self].owner = o end
function W:GetAnchorType() return "ANCHOR_NONE" end
function W:GetItem() return nil end
function W:GetUnit() return nil end
function W:GetSpell() return nil end
function W:GetHitRectInsets() return 0, 0, 0, 0 end
function W:GetClampRectInsets() return 0, 0, 0, 0 end
function W:GetTextInsets() return 0, 0, 0, 0 end
function W:GetMinResize() return 0, 0 end
function W:GetMaxResize() return 0, 0 end
function W:GetCursorPosition() return 0 end
function W:GetVerticalScroll() return 0 end
function W:GetHorizontalScroll() return 0 end
function W:GetVerticalScrollRange() return 0 end
function W:GetHorizontalScrollRange() return 0 end
function W:GetNumMessages() return 0 end
function W:GetNumLinesDisplayed() return 0 end
function W:GetMaxLines() return 100 end
function W:GetFading() return true end
function W:GetTimeVisible() return 10 end
function W:GetFadeDuration() return 3 end
function W:GetModel() return "" end
function W:GetModelScale() return 1 end
function W:GetPosition() return 0, 0, 0 end
function W:GetLooping() return "NONE" end
function W:GetSmoothing() return "NONE" end
function W:GetZoom() return 0 end
function W:GetZoomLevels() return 5 end
function W:GetPingPosition() return 0, 0 end
function W:GetCooldownTimes() return 0, 0 end
function W:GetReverseFill() return false end
function W:GetFillStyle() return "STANDARD" end
function W:GetCurrentLine() return 0 end
function W:Click(btn)
    local s = S[self].scripts
    if s.PreClick then H.call("PreClick", s.PreClick, self, btn or "LeftButton", false) end
    if s.OnClick then H.call("OnClick", s.OnClick, self, btn or "LeftButton", false) end
    if s.PostClick then H.call("PostClick", s.PostClick, self, btn or "LeftButton", false) end
end
function W:NumLines() return 0 end
function W:IsMouseOver() return false end
function W:IsProtected() return false end
function W:IsPlaying() return false end
function W:IsDone() return true end
function W:GetTarget() return S[self].parent end
function W:GetRegionParent() return S[self].parent end
function W:GetFrameRef(n) return S[self].attrs["frameref-" .. n] end

-- XML ---------------------------------------------------------------------
local scriptArgs = {
    OnEvent = "self, event, ...", OnUpdate = "self, elapsed", OnClick = "self, button, down", OnEnter = "self, motion",
    OnLeave = "self, motion", OnValueChanged = "self, value, userInput", OnMouseDown = "self, button", OnMouseUp = "self, button",
    OnMouseWheel = "self, delta", OnSizeChanged = "self, width, height", OnAttributeChanged = "self, name, value",
    OnTextChanged = "self, userInput", OnChar = "self, text", OnKeyDown = "self, key", OnKeyUp = "self, key",
    OnHyperlinkClick = "self, link, text, button", OnHyperlinkEnter = "self, link, text", OnDragStart = "self, button",
    OnVerticalScroll = "self, offset", OnHorizontalScroll = "self, offset", OnScrollRangeChanged = "self, xrange, yrange",
    OnTooltipSetItem = "self", OnFinished = "self, requested", OnPlay = "self", OnLoop = "self, loopState",
    PreClick = "self, button, down", PostClick = "self, button, down", OnDoubleClick = "self, button", OnMinMaxChanged = "self, min, max",
}

local widgetTags = { Frame = 1, Button = 1, CheckButton = 1, StatusBar = 1, Slider = 1, EditBox = 1, ScrollFrame = 1, GameTooltip = 1,
    MessageFrame = 1, ScrollingMessageFrame = 1, Model = 1, PlayerModel = 1, DressUpModel = 1, TabardModel = 1, Minimap = 1, Cooldown = 1,
    ColorSelect = 1, SimpleHTML = 1, MovieFrame = 1, WorldFrame = 1, ModelScene = 1, DropdownButton = 1, EventFrame = 1, EventButton = 1,
    EventEditBox = 1, EventScrollFrame = 1, ItemButton = 1, ModelFFX = 1, TaxiRouteFrame = 1, Browser = 1, UnitPositionFrame = 1, ArchaeologyDigSiteFrame = 1,
    QuestPOIFrame = 1, ScenarioPOIFrame = 1, CinematicModel = 1, Checkout = 1, FogOfWarFrame = 1, ContainedAlertFrame = 1, ScrollingEditBox = 1 }
H.widgetTags = widgetTags

local function resolveName(name, parent)
    if not name then return nil end
    if name:find("%$parent") then
        local p, pn = parent, nil
        while p and S[p] do
            pn = S[p].name
            if pn then break end
            p = S[p].parent
        end
        name = name:gsub("%$parent", pn or "")
    end
    return name
end

local applyNode
local function compileScript(tag, node, src)
    local a = node.attrs
    if a["function"] then
        local fn = a["function"]
        return function(...) local f = _G[fn]; if f then return f(...) else error("XML script function missing: " .. fn) end end
    elseif a.method then
        local mn = a.method
        return function(self, ...) local f = self[mn]; if f then return f(self, ...) else error("XML script method missing: " .. mn .. " on " .. tostring(S[self] and S[self].name)) end end
    else
        local body = node.text or ""
        if not body:find("%S") then return nil end
        local f, err = loadstring("return function(" .. (scriptArgs[tag] or "self, ...") .. ") local this = self; " .. body .. "\nend", "@" .. src .. "<" .. tag .. ">")
        if not f then
            H.errors["XMLSCRIPT " .. tostring(err)] = { count = 1, what = "xml script compile", tb = tostring(err), phase = H.phase, order = 0 }
            return nil
        end
        return f()
    end
end

local function setKey(obj, parent, a)
    if a.parentKey and parent then parent[a.parentKey] = obj end
    if a.parentArray and parent then
        parent[a.parentArray] = parent[a.parentArray] or {}
        table.insert(parent[a.parentArray], obj)
    end
end

local function applyMixins(obj, list)
    if not list then return end
    for mn in list:gmatch("[^,%s]+") do
        local m = _G[mn]
        if type(m) == "table" then
            for k, v in pairs(m) do obj[k] = v end
        else
            note("MISSING MIXIN", mn)
        end
    end
end

function H.applyTemplates(obj, list, active, ctx)
    if not list then return end
    for tn in list:gmatch("[^,%s]+") do
        local t = H.templates[tn]
        if t then
            applyNode(obj, t.node, t.active and active, t.src, ctx, true)
        elseif not (_G[tn] and S[_G[tn]] and S[_G[tn]].type == "Font") then
            if H.phase ~= "stock" and H.phase ~= "capi" then H.missingTemplates[tn] = (H.missingTemplates[tn] or 0) + 1 end
        end
    end
end

local function buildRegion(tag, node, parent, active, src, ctx)
    local a = node.attrs
    local o = new(tag, resolveName(a.name, parent), parent)
    if a.inherits then H.applyTemplates(o, a.inherits, active, ctx) end
    applyMixins(o, a.mixin)
    setKey(o, parent, a)
    if a.text then S[o].text = _G[a.text] or a.text end
    if a.file then S[o].tex = a.file end
    for _, c in ipairs(node.children) do
        if c.tag == "KeyValues" then
            for _, kv in ipairs(c.children) do
                local k, v, ty = kv.attrs.key, kv.attrs.value, kv.attrs.type
                if ty == "number" then v = tonumber(v) elseif ty == "boolean" then v = (v == "true") elseif ty == "global" then v = _G[v] end
                o[k] = v
            end
        elseif c.tag == "Size" then
            if c.attrs.x then S[o].w = tonumber(c.attrs.x) or 0 end
            if c.attrs.y then S[o].h = tonumber(c.attrs.y) or 0 end
        elseif c.tag == "Animations" then
            for _, g in ipairs(c.children) do
                local grp = new("AnimationGroup", resolveName(g.attrs.name, o), o)
                S[grp].anims = {}
                applyMixins(grp, g.attrs.mixin)
                setKey(grp, o, g.attrs)
                for _, an in ipairs(g.children) do
                    if an.tag ~= "Scripts" and an.tag ~= "KeyValues" then
                        local x = new(an.tag, resolveName(an.attrs.name, grp), grp)
                        setKey(x, grp, an.attrs)
                        table.insert(S[grp].anims, x)
                    end
                end
            end
        end
    end
    return o
end

applyNode = function(obj, node, active, src, ctx, isTemplate)
    local a = node.attrs
    if a.inherits then H.applyTemplates(obj, a.inherits, active, ctx) end
    applyMixins(obj, a.mixin)
    if a.hidden == "true" then S[obj].shown = false elseif a.hidden == "false" then S[obj].shown = true end
    if a.id then S[obj].id = tonumber(a.id) or 0 end
    if a.text then S[obj].text = _G[a.text] or a.text end
    if a.frameStrata then S[obj].strata = a.frameStrata end
    for _, c in ipairs(node.children) do
        local tag = c.tag
        if tag == "Size" then
            if c.attrs.x then S[obj].w = tonumber(c.attrs.x) or 0 end
            if c.attrs.y then S[obj].h = tonumber(c.attrs.y) or 0 end
            for _, d in ipairs(c.children) do
                if d.tag == "AbsDimension" then S[obj].w = tonumber(d.attrs.x) or 0; S[obj].h = tonumber(d.attrs.y) or 0 end
            end
        elseif tag == "KeyValues" then
            for _, kv in ipairs(c.children) do
                local k, v, ty = kv.attrs.key, kv.attrs.value, kv.attrs.type
                if ty == "number" then v = tonumber(v) elseif ty == "boolean" then v = (v == "true") elseif ty == "global" then v = _G[v] end
                if kv.attrs.keyType == "number" then k = tonumber(k) end
                obj[k] = v
            end
        elseif tag == "Attributes" then
            for _, kv in ipairs(c.children) do
                local k, v, ty = kv.attrs.name, kv.attrs.value, kv.attrs.type
                if ty == "number" then v = tonumber(v) elseif ty == "boolean" then v = (v == "true") end
                S[obj].attrs[k] = v
            end
        elseif tag == "Layers" then
            for _, layer in ipairs(c.children) do
                for _, r in ipairs(layer.children) do
                    if r.tag == "Texture" or r.tag == "FontString" or r.tag == "MaskTexture" or r.tag == "Line" then
                        buildRegion(r.tag, r, obj, active, src, ctx)
                    end
                end
            end
        elseif tag == "Frames" then
            for _, f in ipairs(c.children) do H.buildFrame(f, obj, active, src, ctx) end
        elseif tag == "ScrollChild" then
            for _, f in ipairs(c.children) do S[obj].scrollchild = H.buildFrame(f, obj, active, src, ctx) end
        elseif tag == "Scripts" then
            for _, sc in ipairs(c.children) do
                local f = compileScript(sc.tag, sc, src)
                if f then
                    if sc.tag == "OnLoad" then
                        if active then
                            if ctx.intr then ctx.onloadI = ctx.onloadI or {} ctx.onloadI[obj] = f else ctx.onload[obj] = f end
                        end
                    elseif active then
                        local old = S[obj].scripts[sc.tag]
                        local inh = sc.attrs.inherit
                        if old and inh == "prepend" then
                            S[obj].scripts[sc.tag] = function(...) f(...) return old(...) end
                        elseif old and inh == "append" then
                            S[obj].scripts[sc.tag] = function(...) old(...) return f(...) end
                        else
                            S[obj].scripts[sc.tag] = f
                        end
                    end
                end
            end
        elseif tag == "NormalTexture" or tag == "PushedTexture" or tag == "HighlightTexture" or tag == "CheckedTexture" or tag == "DisabledTexture"
            or tag == "DisabledCheckedTexture" or tag == "BarTexture" or tag == "ThumbTexture" or tag == "SwipeTexture" or tag == "EdgeTexture" or tag == "BlingTexture" then
            local keymap = { NormalTexture = "normaltex", PushedTexture = "pushedtex", HighlightTexture = "hltex", CheckedTexture = "checkedtex",
                DisabledTexture = "disabledtex", DisabledCheckedTexture = "dischecktex", BarTexture = "bartex", ThumbTexture = "thumbtex", SwipeTexture = "swipetex" }
            local r = buildRegion("Texture", c, obj, active, src, ctx)
            if keymap[tag] then S[obj][keymap[tag]] = r end
        elseif tag == "ButtonText" or tag == "FontString" then
            local r = buildRegion("FontString", c, obj, active, src, ctx)
            S[obj].fontstring = r
        elseif tag == "Animations" then
            for _, g in ipairs(c.children) do
                local grp = new("AnimationGroup", resolveName(g.attrs.name, obj), obj)
                S[grp].anims = {}
                applyMixins(grp, g.attrs.mixin)
                setKey(grp, obj, g.attrs)
                for _, an in ipairs(g.children) do
                    if an.tag == "Scripts" then
                        if active then
                            for _, sc in ipairs(an.children) do
                                local f = compileScript(sc.tag, sc, src)
                                if f and sc.tag ~= "OnLoad" then S[grp].scripts[sc.tag] = f end
                            end
                        end
                    elseif an.tag ~= "KeyValues" then
                        local x = new(an.tag, resolveName(an.attrs.name, grp), grp)
                        setKey(x, grp, an.attrs)
                        table.insert(S[grp].anims, x)
                    end
                end
            end
        elseif tag == "TitleRegion" then
            S[obj].titleregion = new("Region", nil, obj)
        end
    end
end

function H.buildFrame(node, parent, active, src, ctx)
    local a = node.attrs
    local top = not ctx
    ctx = ctx or { onload = {}, order = {} }
    local tag = node.tag
    local intr = H.intrinsics[tag]
    if a.parent and _G[a.parent] then parent = _G[a.parent] end
    local o = new(intr and intr.base or tag, resolveName(a.name, parent), parent)
    if a.parent and not _G[a.parent] then note("XML parent missing", a.parent .. " for " .. tostring(a.name)) end
    setKey(o, parent, a)
    if intr then ctx.intr = true applyNode(o, intr.node, active and intr.active, intr.src, ctx, true) ctx.intr = nil end
    applyNode(o, node, active, src, ctx)
    ctx.order[#ctx.order + 1] = o
    if top and active then
        for _, f in ipairs(ctx.order) do
            local oi = ctx.onloadI and ctx.onloadI[f]
            if oi then H.call("OnLoadI " .. src, oi, f) end
            local ol = ctx.onload[f]
            if ol then H.call("OnLoad " .. tostring(S[f].name) .. " " .. src, ol, f) end
        end
    end
    return o
end

-- top-level xml element from a file
function H.xmlTop(node, src, active, origin)
    local a = node.attrs
    local tag = node.tag
    if tag == "Font" or tag == "FontFamily" then
        if a.name then
            local f = new("Font", a.name, nil)
        end
        return
    end
    if a.intrinsic == "true" and a.name then
        H.intrinsics[a.name] = { node = node, src = src, active = active, base = tag }
        widgetTags[a.name] = 1
        return
    end
    if a.virtual == "true" then
        if a.name then
            if not H.templates[a.name] or origin == "gw" then
                H.templates[a.name] = { node = node, src = src, active = active, origin = origin, tag = tag }
            end
        end
        return
    end
    if tag == "Texture" or tag == "FontString" then return end
    if widgetTags[tag] then
        H.buildFrame(node, a.parent and _G[a.parent] or nil, active, src)
    end
end

function CreateFrame(ftype, name, parent, template, id)
    if type(ftype) ~= "string" then error("CreateFrame: bad frame type", 2) end
    if ftype == "Editbox" or ftype == "EDITBOX" then ftype = "EditBox" end
    if ftype == "BUTTON" then ftype = "Button" end
    if ftype == "FRAME" then ftype = "Frame" end
    if not widgetTags[ftype] then error("CreateFrame: Unknown frame type '" .. tostring(ftype) .. "'", 2) end
    if type(parent) == "string" then parent = _G[parent] end
    local intr = H.intrinsics[ftype]
    local o = new(intr and intr.base or ftype, name, parent)
    if id then S[o].id = id end
    local ctx = { onload = {}, order = {} }
    if intr then ctx.intr = true applyNode(o, intr.node, intr.active, intr.src, ctx, true) ctx.intr = nil end
    if template then H.applyTemplates(o, template, true, ctx) end
    ctx.order[#ctx.order + 1] = o
    for _, f in ipairs(ctx.order) do
        local oi = ctx.onloadI and ctx.onloadI[f]
        if oi then H.call("OnLoadI(CreateFrame)", oi, f) end
        local ol = ctx.onload[f]
        if ol then H.call("OnLoad(CreateFrame " .. tostring(template) .. ")", ol, f) end
    end
    return o
end

function CreateFont(name) return new("Font", name, nil) end

function H.runfile(path, src, addon, ns)
    local f, err = loadstring(src, "@" .. path)
    if not f then
        H.errors["COMPILE " .. tostring(err)] = { count = 1, what = "compile", tb = tostring(err), phase = H.phase, order = (H.nerr or 0) }
        H.nerr = (H.nerr or 0) + 1
        return false
    end
    return H.call("file " .. path, f, addon, ns)
end

function H.fire(event, ...)
    local list = {}
    for f in pairs(allEvents[event] or {}) do list[#list + 1] = f end
    table.sort(list, function(a, b) return tostring(a) < tostring(b) end)
    for _, f in ipairs(list) do
        local h = S[f].scripts.OnEvent
        if h and S[f].events[event] then H.call("event " .. event .. " -> " .. tostring(S[f].name), h, f, event, ...) end
    end
end

H.timers = {}
function H.runTimers(rounds)
    for _ = 1, rounds or 3 do
        local t = H.timers
        H.timers = {}
        for _, f in ipairs(t) do H.call("timer", f) end
    end
end

function H.tick(elapsed, limit)
    local n = 0
    local seen = {}
    for o, s in pairs(S) do
        if s.scripts.OnUpdate and W.IsVisible(o) then seen[#seen + 1] = o end
    end
    for _, o in ipairs(seen) do
        local f = S[o].scripts.OnUpdate
        if f then H.call("OnUpdate " .. tostring(S[o].name), f, o, elapsed or 0.05) end
        n = n + 1
        if limit and n >= limit then break end
    end
    return n
end

-- lua 5.0 style aliases the real client has
string.gfind = string.gmatch
table.getn = function(t) return #t end
table.setn = function() end
table.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
math.mod = math.fmod
getn, tinsert, tremove, sort, wipe, foreach = table.getn, table.insert, table.remove, table.sort, table.wipe, table.foreach
foreachi = table.foreachi
format, gsub, strfind, strlen, strsub, strlower, strupper, strrep, strchar, strbyte, gmatch, strmatch, gfind = string.format, string.gsub,
    string.find, string.len, string.sub, string.lower, string.upper, string.rep, string.char, string.byte, string.gmatch, string.match, string.gmatch
strrev = string.reverse
floor, ceil, abs, max, min, random, mod, sqrt, exp, log, log10, frexp, ldexp, fmod = math.floor, math.ceil, math.abs, math.max, math.min, math.random, math.fmod,
    math.sqrt, math.exp, math.log, math.log10, math.frexp, math.ldexp, math.fmod
sin = function(d) return math.sin(math.rad(d)) end
cos = function(d) return math.cos(math.rad(d)) end
tan = function(d) return math.tan(math.rad(d)) end
asin = function(x) return math.deg(math.asin(x)) end
acos = function(x) return math.deg(math.acos(x)) end
atan = function(x) return math.deg(math.atan(x)) end
atan2 = function(y, x) return math.deg(math.atan2(y, x)) end
deg, rad, PI = math.deg, math.rad, math.pi
date, time, difftime = os.date, os.time, os.difftime
function strtrim(s, chars) return (s:gsub("^[%s]+", ""):gsub("[%s]+$", "")) end
string.trim = strtrim
function strsplit(sep, s, n)
    local out = {}
    local pat = "([^" .. sep:gsub("%p", "%%%0") .. "]*)"
    local pos = 1
    while true do
        local a, b = s:find(sep, pos, true)
        if not a or (n and #out + 1 >= n) then out[#out + 1] = s:sub(pos); break end
        out[#out + 1] = s:sub(pos, a - 1)
        pos = b + 1
    end
    return unpack(out)
end
string.split = strsplit
function strsplittable(sep, s, n) return { strsplit(sep, s, n) } end
function strjoin(sep, ...) return table.concat({ ... }, sep) end
string.join = strjoin
function strconcat(...) return table.concat({ ... }) end
function strlenutf8(s) local _, c = s:gsub("[^\128-\193]", ""); return c end
function strcmputf8i(a, b) a, b = a:lower(), b:lower(); return a == b and 0 or (a < b and -1 or 1) end
function tContains(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
function debugstack() return debug.traceback() end
function debuglocals() return "" end
function debugprofilestop() return os.clock() * 1000 end
function geterrorhandler() return H.errhandler or function(e) error(e, 0) end end
function seterrorhandler(f) H.errhandler = f end
function scrub(...) return ... end
function securecall(f, ...) if type(f) == "string" then f = _G[f] end return f(...) end
securecallfunction = securecall
function hooksecurefunc(a, b, c)
    local tbl, name, hook = _G, a, b
    if type(a) == "table" then tbl, name, hook = a, b, c end
    local orig = tbl[name]
    if type(orig) ~= "function" then error("hooksecurefunc: " .. tostring(name) .. " is not a function", 2) end
    local function wrapped(...)
        local r = { orig(...) }
        hook(...)
        return unpack(r, 1, table.maxn(r))
    end
    -- method hooks on widgets must not turn into own-fields lookups failing
    rawset(tbl, name, wrapped)
end
function issecure() return true end
function issecurevariable() return true end
function forceinsecure() end
function GetTime() H.now = (H.now or 1000) + 0.001; return H.now end
function gcinfo() return 1000, 2000 end
bit = {}
local function tobits(n) n = math.floor(n % 4294967296); return n end
local function bitop(a, b, f)
    a, b = tobits(a), tobits(b)
    local r, p = 0, 1
    for _ = 1, 32 do
        local x, y = a % 2, b % 2
        if f(x, y) then r = r + p end
        a, b, p = (a - x) / 2, (b - y) / 2, p * 2
    end
    return r
end
function bit.band(a, b, ...) local r = bitop(a, b, function(x, y) return x == 1 and y == 1 end); if ... then return bit.band(r, ...) end return r end
function bit.bor(a, b, ...) local r = bitop(a, b or 0, function(x, y) return x == 1 or y == 1 end); if ... then return bit.bor(r, ...) end return r end
function bit.bxor(a, b) return bitop(a, b, function(x, y) return x ~= y end) end
function bit.bnot(a) return 4294967295 - tobits(a) end
function bit.lshift(a, n) return tobits(a * 2 ^ n) end
function bit.rshift(a, n) return math.floor(tobits(a) / 2 ^ n) end
bit.mod = math.fmod

function Mixin(object, ...)
    for i = 1, select("#", ...) do
        local m = select(i, ...)
        for k, v in pairs(m) do object[k] = v end
    end
    return object
end
function CreateFromMixins(...) return Mixin({}, ...) end
function CreateAndInitFromMixin(mixin, ...) local o = CreateFromMixins(mixin) o:Init(...) return o end
ClassicAPI = setmetatable({}, { __index = function(t, k) local v = _G[k] if v == nil then v = function() end end return v end })
_G.WOWHARNESS = H
return H
