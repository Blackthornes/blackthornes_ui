-- Shared test environment: enough of the WoW client to load the addon and
-- lay its frames out.
--
-- Not a test itself (runtests.py only runs tools/test_*.lua). Each suite
-- calls it for a loaded addon:
--
--   local env = dofile(lfs_cwd .. "/tools/testenv.lua")
--   local ns = env.Load()
--
-- Frames here keep everything set on them (anchors, sizes, colors,
-- gradients, textures, text), and env.Rect works out where a frame sits on
-- a 3840 x 2160 screen, as the game does from its anchors. The preview tool
-- (tools/preview.py) draws from the same record.

local env = {}

local ROOT = lfs_cwd or "."
local ADDON = "Blackthornes_UI"

-- The fake screen, in game units: UIParent is 768 tall at a UI scale of 1;
-- this is the owner's 4K screen at the scale his screenshots show.
-- The owner's game: a 4K screen at the smallest UI scale, 1.8 pixels a unit.
env.SCREEN_W, env.SCREEN_H = 3840 / 1.8, 1200
env.PHYSICAL_W, env.PHYSICAL_H = 3840, 2160

--------------------------------------------------------------------------------
-- Frames
--------------------------------------------------------------------------------

local all = {}          -- every object made, in order
env.objects = all
local eventFrames = {}  -- frames that registered events

local Object = {}
Object.__index = function(self, key)
    local method = Object[key]
    if method ~= nil then return method end
    -- Any game method a test does not care about (a name starting with a
    -- capital) answers as a no-op. The addon's own fields stay nil.
    if type(key) == "string" and key:find("^%u") then
        return function() end
    end
    return nil
end

local function New(kind, parent, name)
    local object = {
        _kind = kind,
        _children = {},
        _regions = {},
        _anchors = {},
        _scripts = {},
        _events = {},
        _shown = true,
        _alpha = 1,
        _scale = 1,
        _level = 0,
        _layer = "ARTWORK",
        _sublevel = 0,
        -- A button or a box takes the mouse from the start, as in the game.
        _mouse = kind == "Button" or kind == "CheckButton" or kind == "EditBox" or kind == "Slider",
        _calls = {},
        _name = name,
    }
    setmetatable(object, Object)
    all[#all + 1] = object
    if parent then object:SetParent(parent) end
    return object
end
env.New = New

local function Record(self, method, ...)
    local list = self._calls[method]
    if not list then
        list = {}
        self._calls[method] = list
    end
    list[#list + 1] = { ... }
end

function Object:GetObjectType() return self._kind end
function Object:IsObjectType(kind) return self._kind == kind end
function Object:GetName() return self._name end
function Object:GetDebugName() return self._name or self._kind end

function Object:SetParent(parent)
    local before = self._parent
    if before == parent then return end
    if before then
        local list = (self._region and before._regions) or before._children
        for i, child in ipairs(list) do
            if child == self then table.remove(list, i) break end
        end
    end
    self._parent = parent
    if parent then
        local list = (self._region and parent._regions) or parent._children
        list[#list + 1] = self
        if not self._region and not self._strata then
            self._level = (parent._level or 0) + 1
        end
    end
end
function Object:GetParent() return self._parent end
function Object:GetChildren() return unpack(self._children) end
function Object:GetNumChildren() return #self._children end
function Object:GetRegions() return unpack(self._regions) end

-- OnShow and OnHide run when the shown state changes, as in the game.
-- As in the game, OnShow and OnHide run when a frame comes into view or
-- goes out of it, its children's with it: a frame shown or hidden inside a
-- hidden one runs neither until its parent shows.
local function Tell(object, script)
    local fn = object._scripts and object._scripts[script]
    if fn then fn(object) end
    for _, child in ipairs({ unpack(object._children or {}) }) do
        if child._shown then Tell(child, script) end
    end
end
function Object:Show()
    Record(self, "Show")
    if self._shown then return end
    self._shown = true
    if self:IsVisible() then Tell(self, "OnShow") end
end
function Object:Hide()
    Record(self, "Hide")
    if not self._shown then return end
    local seen = self:IsVisible()
    self._shown = false
    if seen then Tell(self, "OnHide") end
end
function Object:SetShown(value) if value then self:Show() else self:Hide() end end
function Object:IsShown() return self._shown end
function Object:IsVisible()
    local current = self
    while current do
        if not current._shown then return false end
        current = current._parent
    end
    return true
end

-- The game (WoW: Forever 1.60.1) ignores SetAlpha on a texture shaded with
-- SetGradient: it keeps drawing whole and GetAlpha reads 1. So does this
-- fake game, so a fade that would not show in game does not show here.
local function OwnAlpha(object)
    if object._kind == "Texture" and object._gradient then return 1 end
    return object._alpha or 1
end
function Object:SetAlpha(value) self._alpha = value end
function Object:GetAlpha()
    if self._kind == "Texture" and self._gradient then return 1 end
    return self._alpha
end
function Object:GetEffectiveAlpha()
    local alpha, current = OwnAlpha(self), self._parent
    while current do
        alpha = alpha * (current._alpha or 1)
        current = current._parent
    end
    return alpha
end
function Object:SetScale(value) self._scale = value end
function Object:GetScale() return self._scale end
function Object:GetEffectiveScale()
    local scale, current = 1, self
    while current do
        scale = scale * (current._scale or 1)
        current = current._parent
    end
    return scale * (env.uiScale or 1)
end

-- OnSizeChanged runs when a frame's laid-out size moves, as the game runs it
-- on its next layout pass: after a size is set here, and for every frame in
-- env.Layout() (anchors can change a size too).
local function SizeChanged(self)
    local fn = self._scripts and self._scripts.OnSizeChanged
    if not fn then return end
    local ok, left, _, w, h = pcall(env.Rect, self)
    if not ok or not left or not w or not h then return end
    if self._firedW == w and self._firedH == h then return end
    self._firedW, self._firedH = w, h
    fn(self, w, h)
end

function Object:SetWidth(value) self._width = value; SizeChanged(self) end
function Object:SetHeight(value) self._height = value; SizeChanged(self) end
function Object:SetSize(w, h) self._width, self._height = w, h; SizeChanged(self) end

function env.Layout()
    for _, object in ipairs(all) do SizeChanged(object) end
end
function Object:GetWidth()
    local l, r = self:GetLeft(), self:GetRight()
    if l and r then return r - l end
    return self._width or 0
end
function Object:GetHeight()
    local t, b = self:GetTop(), self:GetBottom()
    if t and b then return t - b end
    return self._height or 0
end
function Object:GetSize() return self:GetWidth(), self:GetHeight() end

function Object:SetPoint(point, relative, relPoint, x, y)
    Record(self, "SetPoint", point, relative, relPoint, x, y)
    if type(relative) == "number" then
        relative, relPoint, x, y = nil, nil, relative, relPoint
    elseif type(relative) == "string" then
        relative = rawget(_G, relative)
    end
    if relative == nil then relative = self._parent or rawget(_G, "UIParent") end
    if type(relPoint) ~= "string" then
        x, y = relPoint, x
        relPoint = point
    end
    point = point:upper()
    self._anchors[point] = { point, relative, relPoint:upper(), x or 0, y or 0 }
end
function Object:ClearAllPoints() self._anchors = {} end
function Object:SetAllPoints(relative)
    relative = relative or self._parent
    self:SetPoint("TOPLEFT", relative, "TOPLEFT", 0, 0)
    self:SetPoint("BOTTOMRIGHT", relative, "BOTTOMRIGHT", 0, 0)
end
function Object:GetNumPoints()
    local n = 0
    for _ in pairs(self._anchors) do n = n + 1 end
    return n
end
function Object:GetPoint(index)
    local list = {}
    for _, anchor in pairs(self._anchors) do list[#list + 1] = anchor end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local a = list[index or 1]
    if not a then return nil end
    return a[1], a[2], a[3], a[4], a[5]
end

--------------------------------------------------------------------------------
-- Layout: where a frame sits, from its anchors (bottom-left origin, units)
--------------------------------------------------------------------------------

local H = { LEFT = 0, CENTER = 0.5, RIGHT = 1 }
local V = { BOTTOM = 0, CENTER = 0.5, TOP = 1 }

local function Split(point)
    if point == "CENTER" then return 0.5, 0.5 end
    local v = point:match("^(TOP)") or point:match("^(BOTTOM)")
    local h = point:match("(LEFT)$") or point:match("(RIGHT)$")
    return h and H[h] or 0.5, v and V[v] or 0.5
end

local resolving = {}

--- left, bottom, width, height of a frame, or nil when its anchors can't
--- be worked out. A frame set with _rect (a fake game frame) answers that.
function env.Rect(frame)
    if frame._rect then return unpack(frame._rect) end
    if frame == rawget(_G, "UIParent") or frame._root then
        return 0, 0, env.SCREEN_W, env.SCREEN_H
    end
    if resolving[frame] then return nil end
    resolving[frame] = true

    local scale = (frame._scale or 1)
    local xs, ys = {}, {}
    for _, a in pairs(frame._anchors) do
        local fh, fv = Split(a[1])
        local rh, rv = Split(a[3])
        local rl, rb, rw, rhgt = env.Rect(a[2])
        if rl then
            local px = rl + rw * rh + a[4]
            local py = rb + rhgt * rv + a[5]
            -- Every point fixes both: "LEFT" is the left edge's middle.
            xs[#xs + 1] = { fh, px }
            ys[#ys + 1] = { fv, py }
        end
    end
    resolving[frame] = nil

    local function Solve(list, size)
        if #list == 0 then return nil end
        local lo, hi
        for _, p in ipairs(list) do
            if p[1] == 0 then lo = p[2] elseif p[1] == 1 then hi = p[2] end
        end
        if lo and hi then return lo, hi - lo end
        for i = 2, #list do
            local a, b = list[1], list[i]
            if a[1] ~= b[1] then
                local span = (b[2] - a[2]) / (b[1] - a[1])
                return a[2] - a[1] * span, span
            end
        end
        size = size or 0
        local p = list[1]
        return p[2] - size * p[1], size
    end

    local w = frame._width
    local h = frame._height
    if frame._kind == "FontString" then
        if not w or w == 0 then w = frame:GetStringWidth() end
        if not h or h == 0 then h = frame:GetStringHeight() end
    end
    local left, width = Solve(xs, w and w * scale or nil)
    local bottom, height = Solve(ys, h and h * scale or nil)
    if not (left and bottom) then return nil end
    return left, bottom, width, height
end

function Object:GetRect() return env.Rect(self) end
function Object:GetLeft() local l = env.Rect(self) return l end
function Object:GetBottom() local _, b = env.Rect(self) return b end
function Object:GetRight()
    local l, _, w = env.Rect(self)
    return l and l + w or nil
end
function Object:GetTop()
    local _, b, _, h = env.Rect(self)
    return b and b + h or nil
end
function Object:GetCenter()
    local l, b, w, h = env.Rect(self)
    if not l then return nil end
    return l + w / 2, b + h / 2
end
function Object:GetBoundsRect() return env.Rect(self) end

--------------------------------------------------------------------------------
-- Frame behaviour
--------------------------------------------------------------------------------

function Object:SetScript(name, fn) self._scripts[name] = fn end
function Object:GetScript(name) return self._scripts[name] end
function Object:HookScript(name, fn)
    local before = self._scripts[name]
    self._scripts[name] = function(...)
        if before then before(...) end
        return fn(...)
    end
end
function Object:HasScript() return true end

function Object:RegisterEvent(event)
    if env.unknownEvents and env.unknownEvents[event] then
        error("unknown event " .. event)
    end
    self._events[event] = true
    eventFrames[self] = true
end

-- One unit's events alone: the game sends the frame nothing for the others.
function Object:RegisterUnitEvent(event, unit)
    if env.unknownEvents and env.unknownEvents[event] then
        error("unknown event " .. event)
    end
    self._events[event] = { unit = unit }
    eventFrames[self] = true
end
function Object:UnregisterEvent(event) self._events[event] = nil end
function Object:UnregisterAllEvents() self._events = {} end
function Object:IsEventRegistered(event) return self._events[event] == true end

function Object:SetFrameStrata(value) self._strata = value end
function Object:GetFrameStrata()
    local current = self
    while current do
        if current._strata then return current._strata end
        current = current._parent
    end
    return "MEDIUM"
end
function Object:SetFrameLevel(value) self._level = value end
function Object:GetFrameLevel() return self._level end
function Object:SetToplevel(value) self._toplevel = value end
function Object:Raise() self._level = (self._level or 0) + 1 end

-- As the client: EnableMouse turns clicks and mouse-over both on or off,
-- and each can be set alone after.
local function MouseFlag(self, key)
    local value = self[key]
    if value == nil then return self._mouse and true or false end
    return value
end
function Object:EnableMouse(value)
    self._mouse = value and true or false
    self._mouseClick, self._mouseMotion = nil, nil
end
function Object:IsMouseEnabled() return MouseFlag(self, "_mouseClick") or MouseFlag(self, "_mouseMotion") end
function Object:SetMouseClickEnabled(value) self._mouseClick = value and true or false end
function Object:SetMouseMotionEnabled(value) self._mouseMotion = value and true or false end
function Object:IsMouseClickEnabled() return MouseFlag(self, "_mouseClick") end
function Object:IsMouseMotionEnabled() return MouseFlag(self, "_mouseMotion") end
function Object:IsMouseOver() return self._mouseOver == true end
function Object:SetMovable(value) self._movable = value end
function Object:IsMovable() return self._movable end
function Object:SetClampedToScreen(value) self._clamped = value end
function Object:StartMoving() self._moving = true end
function Object:StopMovingOrSizing() self._moving = false end
function Object:SetUserPlaced() end
function Object:IsProtected() return self._protected == true end
function Object:SetID(id) self._id = id end
function Object:GetID() return self._id or 0 end
function Object:SetAttribute(key, value)
    self._attributes = self._attributes or {}
    self._attributes[key] = value
end
function Object:GetAttribute(key) return self._attributes and self._attributes[key] end
function Object:SetClipsChildren(value) self._clips = value end

-- Buttons
function Object:RegisterForClicks(...) self._clicks = { ... } end
function Object:Click(button)
    local fn = self._scripts.OnClick
    if fn then fn(self, button or "LeftButton", false) end
end
function Object:Enable()
    local was = self._disabled
    self._disabled = false
    if was and self._scripts.OnEnable then self._scripts.OnEnable(self) end
end
function Object:Disable()
    local was = self._disabled
    self._disabled = true
    if not was and self._scripts.OnDisable then self._scripts.OnDisable(self) end
end
function Object:SetEnabled(value) if value then self:Enable() else self:Disable() end end
function Object:IsEnabled() return not self._disabled end
function Object:SetText(value)
    if self._kind == "Button" or self._kind == "CheckButton" then
        if self._fontString then self._fontString:SetText(value) end
    end
    self._text = value ~= nil and tostring(value) or ""
    if self._kind == "EditBox" then
        local fn = self._scripts.OnTextChanged
        if fn and not self._quiet then fn(self, false) end
    end
end
function Object:GetText()
    -- An edit box with nothing typed answers "", as the game's does.
    if self._kind == "EditBox" and self._text == nil then return "" end
    return self._text
end
function Object:SetFontString(fs) self._fontString = fs end
function Object:GetFontString() return self._fontString end
function Object:SetChecked(value) self._checked = value and true or false end
function Object:GetChecked() return self._checked end

-- Edit boxes
function Object:SetFocus() self._focus = true end
function Object:ClearFocus() self._focus = false end
function Object:HasFocus() return self._focus == true end
function Object:SetNumber(n) self:SetText(tostring(n)) end
function Object:GetNumber() return tonumber(self._text) or 0 end
function Object:SetNumeric(value) self._numeric = value end
function Object:SetMaxLetters(value) self._maxLetters = value end
function Object:SetAutoFocus(value) self._autoFocus = value end
function Object:SetCursorPosition() end
function Object:SetTextInsets(l, r, t, b) self._insets = { l or 0, r or 0, t or 0, b or 0 } end
function Object:GetTextInsets() return unpack(self._insets or { 0, 0, 0, 0 }) end
function Object:HighlightText() end
function Object:EnableMouseWheel(value) self._wheel = value and true or false end
function Object:IsMouseWheelEnabled() return self._wheel == true end

--- Types `text` into an edit box as the player would (OnTextChanged hears
--- it as the player's own typing).
function env.Type(box, text)
    box._quiet = true
    box:SetText(text)
    box._quiet = false
    local fn = box._scripts.OnTextChanged
    if fn then fn(box, true) end
end

-- Scrolling
function Object:SetScrollChild(child) self._scrollChild = child end
function Object:GetScrollChild() return self._scrollChild end
function Object:SetVerticalScroll(value) self._vscroll = value end
function Object:GetVerticalScroll() return self._vscroll or 0 end
function Object:SetMinMaxValues(lo, hi) self._min, self._max = lo, hi end
function Object:GetMinMaxValues() return self._min or 0, self._max or 0 end
function Object:SetValue(value) self._value = value end
function Object:GetValue() return self._value or 0 end
function Object:SetValueStep(value) self._step = value end

-- Making regions
local function NewRegion(kind, parent, name, layer, inherits, sublevel)
    local region = New(kind, nil, name)
    region._region = true
    region:SetParent(parent)
    region._layer = layer or "ARTWORK"
    region._sublevel = sublevel or 0
    region._inherits = inherits
    return region
end
function Object:CreateTexture(name, layer, inherits, sublevel)
    return NewRegion("Texture", self, name, layer, inherits, sublevel)
end
function Object:CreateMaskTexture(name, layer)
    return NewRegion("MaskTexture", self, name, layer)
end
function Object:CreateFontString(name, layer, inherits)
    local fs = NewRegion("FontString", self, name, layer, inherits)
    fs._fontSize = 12
    fs._text = ""
    if type(inherits) == "string" then
        local font = rawget(_G, inherits)
        if type(font) == "table" and font._fontSize then fs._fontSize = font._fontSize end
    end
    return fs
end
function Object:CreateLine(name, layer, inherits, sublevel)
    return NewRegion("Line", self, name, layer, inherits, sublevel)
end
function Object:CreateAnimationGroup()
    local group = New("AnimationGroup")
    function group:CreateAnimation(kind)
        local animation = New("Animation")
        animation._animKind = kind
        return animation
    end
    return group
end

-- Textures
function Object:SetColorTexture(r, g, b, a)
    self._color = { r, g, b, a == nil and 1 or a }
    self._texture = nil
    self._gradient = nil
end
function Object:SetTexture(path, wrapH, wrapV)
    self._texture = path
    self._color = nil
    self._wrap = (wrapH or wrapV) and { wrapH, wrapV } or nil
end
function Object:GetTexture() return self._texture end
--- The game's file id for the texture: a number for our own art that is in
--- Media/, nil for a file it lacks (one added since the game started), as
--- Glass.HasArt asks. Paths outside our folder are taken as found.
function Object:GetTextureFileID()
    local path = self._texture
    if type(path) ~= "string" then return nil end
    local name = path:match("^Interface\\AddOns\\Blackthornes_UI\\Media\\(.+)$")
    if not name then return 1 end
    local handle = io.open(ROOT .. "/Media/" .. name:gsub("\\", "/") .. ".tga", "rb")
    if not handle then return nil end
    handle:close()
    return 1
end
function Object:SetAtlas(atlas) self._atlas = atlas end
function Object:SetTexCoord(...) self._texCoord = { ... } end
function Object:GetTexCoord() return unpack(self._texCoord or { 0, 1, 0, 1 }) end
function Object:SetVertexColor(r, g, b, a) self._vertex = { r, g, b, a == nil and 1 or a } end
function Object:GetVertexColor() return unpack(self._vertex or { 1, 1, 1, 1 }) end
function Object:SetGradient(orientation, from, to)
    self._gradient = { orientation,
        { from.r, from.g, from.b, from.a == nil and 1 or from.a },
        { to.r, to.g, to.b, to.a == nil and 1 or to.a } }
end
function Object:SetDrawLayer(layer, sublevel)
    self._layer = layer
    self._sublevel = sublevel or 0
end
function Object:GetDrawLayer() return self._layer, self._sublevel end
function Object:SetBlendMode(mode) self._blend = mode end
function Object:SetRotation(angle) self._rotation = angle end
function Object:SetStartPoint(...) self._lineStart = { ... } end
function Object:SetEndPoint(...) self._lineEnd = { ... } end
function Object:SetThickness(value) self._thickness = value end
--- A texture corner moved (1 top left, 2 bottom left, 3 top right, 4
--- bottom right), as the client's SetVertexOffset does. The preview draws it.
function Object:SetVertexOffset(index, x, y)
    self._vertexOffsets = self._vertexOffsets or {}
    self._vertexOffsets[index] = { x or 0, y or 0 }
end

-- Font strings
function Object:SetFont(path, size, flags)
    self._font = path
    self._fontSize = size
    self._fontFlags = flags
    return true
end
function Object:GetFont() return self._font, self._fontSize, self._fontFlags end
function Object:SetFontObject(font)
    if type(font) == "string" then font = rawget(_G, font) end
    if type(font) == "table" then
        self._fontSize = font._fontSize or self._fontSize
        self._font = font._font or self._font
    end
end
function Object:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a == nil and 1 or a } end
function Object:GetTextColor() return unpack(self._textColor or { 1, 1, 1, 1 }) end
function Object:SetJustifyH(value) self._justifyH = value end
function Object:SetJustifyV(value) self._justifyV = value end
function Object:SetWordWrap(value) self._wordWrap = value end
function Object:SetNonSpaceWrap(value) self._nonSpaceWrap = value end
function Object:SetMaxLines(value) self._maxLines = value end
function Object:SetShadowOffset(x, y) self._shadow = { x, y } end
function Object:GetShadowOffset() return unpack(self._shadow or { 0, 0 }) end
function Object:SetShadowColor(...) self._shadowColor = { ... } end
function Object:GetShadowColor() return unpack(self._shadowColor or { 0, 0, 0, 0 }) end
function Object:SetSpacing(value) self._spacing = value end

--- How wide the text draws: half the font size a letter, the whole size for
--- a Chinese character, coin icons as one size, colour codes as nothing.
function env.TextWidth(text, size)
    text = tostring(text or "")
    local width = 0
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|T.-|t", function() width = width + size; return "" end)
    for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        local byte = char:byte()
        width = width + (byte >= 0xE2 and size or size * 0.5)
    end
    return width
end

function Object:GetStringWidth() return env.TextWidth(self._text, self._fontSize or 12) end
function Object:GetUnboundedStringWidth() return env.TextWidth(self._text, self._fontSize or 12) end
function Object:GetStringHeight()
    -- Every line a wrapped text takes, as the game measures it.
    local ok, lines = pcall(self.GetNumLines, self)
    return (self._fontSize or 12) * 1.2 * math.max(1, ok and lines or 1)
end
-- Lines the text takes at its width, filled a word at a time (one line when
-- it has no width or does not wrap).
function Object:GetNumLines()
    local text = tostring(self._text or "")
    if text == "" then return 0 end
    local width = self._width
    if not width or width <= 0 or self._wordWrap == false then return 1 end
    local size = self._fontSize or 12
    local lines, used = 1, 0
    local space = env.TextWidth(" ", size)
    for word in text:gmatch("%S+") do
        local w = env.TextWidth(word, size)
        if used > 0 and used + space + w > width + 0.001 then
            lines, used = lines + 1, w
        else
            used = used + (used > 0 and space or 0) + w
        end
    end
    return lines
end
function Object:GetLineHeight() return (self._fontSize or 12) * 1.2 end
function Object:IsTruncated() return false end

--------------------------------------------------------------------------------
-- Client
--------------------------------------------------------------------------------

function env.InstallClient()
    for i = #all, 1, -1 do all[i] = nil end
    for frame in pairs(eventFrames) do eventFrames[frame] = nil end
    env.chat = {}
    env.timers = {}
    env.time = 1000
    -- The previews set defaultUiScale to the scale the screen size implies,
    -- so one screen pixel there is one pixel in the picture.
    env.uiScale = env.defaultUiScale or 1
    env.unknownEvents = nil

    local root = New("Frame", nil, "UIParent")
    root._root = true
    root._width, root._height = env.SCREEN_W, env.SCREEN_H
    _G.UIParent = root
    _G.WorldFrame = New("Frame", nil, "WorldFrame")
    _G.WorldFrame._root = true

    _G.CreateFrame = function(kind, name, parent, template)
        local frame = New(kind or "Frame", parent, name)
        frame._template = template
        if name then _G[name] = frame end
        return frame
    end
    _G.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    _G.CreateFont = function(name)
        local font = New("Font", nil, name)
        font._fontSize = 12
        function font:SetFont(path, size) self._font, self._fontSize = path, size end
        function font:GetFont() return self._font, self._fontSize end
        function font:CopyFontObject(other) self._font, self._fontSize = other._font, other._fontSize end
        _G[name] = font
        return font
    end

    local function Font(name, size)
        local font = New("Font", nil, name)
        font._font = "Fonts\\FRIZQT__.TTF"
        font._fontSize = size
        function font:GetFont() return self._font, self._fontSize, "" end
        _G[name] = font
    end
    Font("GameFontNormal", 12)
    Font("GameFontHighlight", 12)
    Font("GameFontNormalSmall", 10)
    Font("GameFontHighlightSmall", 10)
    Font("GameFontNormalLarge", 16)
    _G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

    _G.GetTime = function() return env.time end
    _G.time = function(t)
        if type(t) == "table" then return os.time(t) end
        return math.floor(env.time) + 1700000000
    end
    _G.date = function(fmt, t) return os.date(fmt, t or (1700000000 + math.floor(env.time))) end
    _G.GetLocale = function() return env.locale or "enUS" end
    _G.GetPhysicalScreenSize = function() return env.PHYSICAL_W, env.PHYSICAL_H end
    _G.GetScreenWidth = function() return env.SCREEN_W end
    _G.GetScreenHeight = function() return env.SCREEN_H end
    _G.InCombatLockdown = function() return env.inCombat == true end
    _G.IsShiftKeyDown = function() return env.shift == true end
    _G.IsControlKeyDown = function() return false end
    _G.IsAltKeyDown = function() return false end
    _G.GetCursorPosition = function() return env.cursorX or 0, env.cursorY or 0 end
    _G.PlaySound = function() env.sounds = (env.sounds or 0) + 1 end
    _G.UnitGUID = function(unit) if unit == "player" then return env.guid or "Player-1-0000ABCD" end end
    _G.UnitName = function() return "Tester" end
    _G.UnitClass = function() return "Hunter", env.class or "HUNTER" end
    _G.UnitLevel = function() return env.level or 24 end
    _G.UnitXP = function() return env.xp or 500 end
    _G.UnitXPMax = function() return env.xpMax or 1000 end
    _G.GetXPExhaustion = function() return env.rested end
    _G.GetMaxPlayerLevel = function() return 60 end
    _G.IsXPUserDisabled = function() return env.xpOff == true end
    _G.GetMoney = function() return env.money or 1246018 end
    _G.GOLD_AMOUNT_TEXTURE = "%d|TInterface\\MoneyFrame\\UI-GoldIcon:%d:%d:2:0|t"
    _G.SILVER_AMOUNT_TEXTURE = "%d|TInterface\\MoneyFrame\\UI-SilverIcon:%d:%d:2:0|t"
    _G.COPPER_AMOUNT_TEXTURE = "%d|TInterface\\MoneyFrame\\UI-CopperIcon:%d:%d:2:0|t"
    _G.BreakUpLargeNumbers = function(n)
        local s = tostring(math.floor(n))
        local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
        return (out:gsub("^,", ""))
    end
    _G.geterrorhandler = function() return function(err) error(err, 0) end end
    _G.hooksecurefunc = function(a, b, c)
        if type(a) == "table" then
            local before = a[b]
            a[b] = function(...) local r = { before(...) } c(...) return unpack(r) end
        else
            local before = _G[a]
            _G[a] = function(...) local r = { before(...) } b(...) return unpack(r) end
        end
    end
    _G.issecretvalue = nil

    -- Timers wait until the suite runs them (env.RunTimers), so a test can
    -- see a burst of events fold into one run.
    _G.C_Timer = {
        After = function(seconds, fn)
            env.timers[#env.timers + 1] = { at = env.time + (seconds or 0), fn = fn }
        end,
        NewTicker = function() error("nothing here runs on a ticker") end,
        NewTimer = function(seconds, fn)
            local timer = { at = env.time + (seconds or 0), fn = fn }
            function timer:Cancel() self.cancelled = true end
            env.timers[#env.timers + 1] = timer
            return timer
        end,
    }

    _G.DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, message) env.chat[#env.chat + 1] = message end,
    }
    _G.SlashCmdList = {}
    _G.UISpecialFrames = {}
    _G.GameTooltip = New("GameTooltip", nil, "GameTooltip")
    local tip = _G.GameTooltip
    tip._lines = {}
    function tip:SetOwner(owner) self._owner = owner; self._lines = {}; self._shown = true end
    function tip:IsOwned(owner) return self._shown ~= false and self._owner == owner end
    function tip:AddLine(text) self._lines[#self._lines + 1] = text end
    function tip:AddDoubleLine(left, right) self._lines[#self._lines + 1] = tostring(left) .. " " .. tostring(right) end
    function tip:SetText(text) self._lines = { text } end
    function tip:ClearLines() self._lines = {} end
    function tip:NumLines() return #self._lines end
    tip._shown = false

    -- Suites share one Lua state: nothing one saved may leak into the next.
    _G.BlackthornesUIDB = nil
    _G.BlackthornesUI = nil
    _G.BlackthornesSharedChoices = nil
    _G.BlackthornesOneSettings = nil
    _G.BlackthornesFarmer = nil
    _G.BlackthornesTS = nil
    _G.BlackthornesTS_API = nil
    _G.BlackthornesEquipment = nil
    _G.BlackthornesPets = nil
    _G.BlackthornesButler = nil
    _G.BlackthornesMinimap = nil
    _G.C_AuctionHouse = nil
    _G.AuctionHouseFrame = nil
    _G.C_PetInfo = nil
    -- What the fake auction house (tools/fake_ah.lua) puts in place.
    for _, name in ipairs({ "BlackthornesTSPostPanel", "BlackthornesUIAuctionHouse", "AuctionCategories",
        "AUCTION_HOUSE_FILTER_STRINGS", "AUCTION_HOUSE_DEFAULT_FILTERS", "GetAHFilterCategoryName",
        "AUCTION_DURATION_ONE", "AUCTION_DURATION_TWO", "AUCTION_DURATION_THREE",
        "AUCTION_TIME_LEFT1", "AUCTION_TIME_LEFT2", "AUCTION_TIME_LEFT3", "AUCTION_TIME_LEFT4",
        "ITEM_QUALITY_COLORS", "GetItemInfo", "C_Item", "C_Container", "ItemLocation", "C_Cursor",
        "ClearCursor", "HandleModifiedItemClick", "IsModifiedClick", "NUM_BAG_SLOTS" }) do
        _G[name] = nil
    end
    _G.Enum = { AuctionHouseNotification = { AuctionSold = 3 } }
end

--- How strongly a texture draws, 0 to 1, as the game draws it: the alpha
--- of its color or the strongest end of its shading, times its tint's, its
--- own alpha (none while it is shaded) and its parents'.
function env.Shows(texture)
    local paint = 1
    if texture._gradient then
        paint = math.max(texture._gradient[2][4], texture._gradient[3][4])
    elseif texture._color then
        paint = texture._color[4]
    end
    local tint = texture._vertex and texture._vertex[4] or 1
    return paint * tint * texture:GetEffectiveAlpha()
end

--- Runs every timer that is due, and any they start that are due too.
function env.RunTimers(seconds)
    env.time = env.time + (seconds or 1)
    local guard = 0
    while true do
        guard = guard + 1
        assert(guard < 1000, "timers keep starting timers")
        local due
        for i, timer in ipairs(env.timers) do
            if timer.at <= env.time then
                due = table.remove(env.timers, i)
                break
            end
        end
        if not due then break end
        if not due.cancelled then due.fn() end
    end
    env.Layout()
end

--- Sends an event to every frame that registered it, as the client does.
--- Every frame that hears an event.
function env.EventFrames() return eventFrames end

function env.Fire(event, ...)
    local frames = {}
    for frame in pairs(eventFrames) do
        local heard = frame._events[event]
        if type(heard) == "table" and heard.unit ~= (...) then heard = nil end
        if heard then frames[#frames + 1] = frame end
    end
    for _, frame in ipairs(frames) do
        local fn = frame._scripts.OnEvent
        if fn then fn(frame, event, ...) end
    end
end

--- A fake game frame on the top edge: shown, with a fixed rect, and every
--- Hide, Show and SetPoint on it recorded so a suite can say none came.
function env.GameFrame(name, left, bottom, width, height)
    local frame = New("Frame", _G.UIParent, name)
    frame._rect = { left, bottom, width, height }
    frame._blizzard = true
    _G[name] = frame
    return frame
end

--- Calls made on a frame: its list for one method.
function env.Calls(frame, method)
    return frame._calls[method] or {}
end

--------------------------------------------------------------------------------
-- Loading
--------------------------------------------------------------------------------

--- The Lua files the TOC loads, in order, read from the TOC itself.
function env.TocFiles()
    local files = {}
    local handle = assert(io.open(ROOT .. "/" .. ADDON .. ".toc", "r"))
    for line in handle:lines() do
        line = line:gsub("\r$", "")
        if line ~= "" and not line:find("^#") and line:find("%.lua$") then
            files[#files + 1] = (line:gsub("\\", "/"))
        end
    end
    handle:close()
    return files
end

--- Load the addon exactly as the TOC does, and return its namespace.
--- `locale` ("deDE") loads it as a client in that language would. `opts`:
--- `before(ns)` runs after the client is set up and before the files load
--- (to put fake sister addons in place); `noLogin` stops before login.
function env.Load(locale, opts)
    opts = opts or {}
    env.InstallClient()
    env.locale = locale
    if opts.before then opts.before() end

    local ns = {}
    for _, file in ipairs(env.TocFiles()) do
        local chunk = assert(loadfile(ROOT .. "/" .. file))
        chunk(ADDON, ns)
    end
    env.ns = ns
    env.Fire("ADDON_LOADED", ADDON)
    if not opts.noLogin then
        env.Fire("PLAYER_LOGIN")
        env.Fire("PLAYER_ENTERING_WORLD", true, false)
        env.RunTimers(1)
    end
    return ns
end

--- `text` with colour codes and icons taken out.
function env.Plain(text)
    if type(text) ~= "string" then return text end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|T[^|]-UI%-GoldIcon[^|]-|t", "g")
    text = text:gsub("|T[^|]-UI%-SilverIcon[^|]-|t", "s")
    text = text:gsub("|T[^|]-UI%-CopperIcon[^|]-|t", "c")
    text = text:gsub("|T[^|]-coin_gold[^|]-|t", "g")
    text = text:gsub("|T[^|]-coin_silver[^|]-|t", "s")
    text = text:gsub("|T[^|]-coin_copper[^|]-|t", "c")
    text = text:gsub("|T.-|t", "")
    return text
end

--- A row's money in coin columns (row.coins), as plain words: "3s 49c".
function env.CoinsText(row)
    local out = {}
    for _, text in ipairs(row.coins or {}) do
        local plain = env.Plain(text._text or "")
        if plain ~= "" and text:IsShown() then out[#out + 1] = plain end
    end
    return table.concat(out, " ")
end

function env.ChatText() return table.concat(env.chat, "\n") end

--- Every object under `frame` (frames and regions), depth first.
function env.Descendants(frame, into)
    into = into or {}
    for _, region in ipairs(frame._regions) do into[#into + 1] = region end
    for _, child in ipairs(frame._children) do
        into[#into + 1] = child
        env.Descendants(child, into)
    end
    return into
end

--- The visible font strings under `frame`, as plain text.
function env.Texts(frame)
    local out = {}
    for _, object in ipairs(env.Descendants(frame)) do
        if object._kind == "FontString" and object:IsVisible() and (object._text or "") ~= "" then
            out[#out + 1] = env.Plain(object._text)
        end
    end
    return out
end

--- Is there visible text under `frame` equal to `text` (colours stripped)?
function env.HasText(frame, text)
    for _, line in ipairs(env.Texts(frame)) do
        if line == text then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- Assertions
--------------------------------------------------------------------------------

function env.NewSuite(name)
    local suite = { name = name, checks = 0 }
    function suite.check(label, ok, detail)
        suite.checks = suite.checks + 1
        if not ok then
            error(("%s: %s%s"):format(name, label,
                detail ~= nil and ("  -> " .. tostring(detail)) or ""), 0)
        end
    end
    function suite.near(label, a, b, within)
        suite.check(label, type(a) == "number" and type(b) == "number"
            and math.abs(a - b) <= (within or 0.001), tostring(a) .. " vs " .. tostring(b))
    end
    function suite.done()
        print(("  %s: %d checks passed"):format(name, suite.checks))
    end
    return suite
end

return env
