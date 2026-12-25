-- Blackthornes UI -- UI/Glass.lua
-- The pieces every screen is built from: panels, buttons, rows, boxes, gems,
-- the emblem and money, in the smoked glass look (UI/Theme.lua).
--
-- What the game can draw, and how each part of the mockups is made in it:
--   rounded corners   our own quarter-disc texture, one at each corner
--   gradients         a white texture with SetGradient (VERTICAL takes the
--                     bottom color first)
--   1 pixel edges     textures one screen pixel thick (Glass.Pixel)
--   soft shadows      a blurred box cut into corners and edges, tinted
--   glows             the same pieces, or a soft bump under a thin line
-- No blur of the world behind: the glass is see-through, never frosted.

local _, ns = ...

local Theme = ns.Theme
local C, Z = Theme.colors, Theme.sizes
local S = Theme.S

local Glass = {}
ns.Glass = Glass

local MEDIA = Theme.MEDIA

--------------------------------------------------------------------------------
-- Small helpers
--------------------------------------------------------------------------------

-- Another auction addon can shrink one of the game's windows to a dot to
-- keep it out of sight, and grow it back later (the auction house, to a
-- thousandth). A size read inside it is for the dot: one
-- pixel there is a thousand of ours, and it stays that big when the window
-- grows back. A piece under this share of the screen's scale is measured at
-- the screen's own scale instead.
local SHRUNK = 0.1

local function ScreenScale()
    local parent = rawget(_G, "UIParent")
    local done, value = pcall(function() return parent:GetEffectiveScale() end)
    if done and type(value) == "number" and value > 0 then return value end
    return 1
end

-- The region's scale on screen (its frame's, for a texture or words that
-- can't say), or nil.
local function OwnScale(region)
    if type(region) ~= "table" then return nil end
    local owner = region
    if type(owner.GetEffectiveScale) ~= "function" and type(owner.GetParent) == "function" then
        local done, parent = pcall(owner.GetParent, owner)
        owner = done and parent or nil
    end
    if type(owner) ~= "table" or type(owner.GetEffectiveScale) ~= "function" then return nil end
    local done, value = pcall(owner.GetEffectiveScale, owner)
    if done and type(value) == "number" and value > 0 then return value end
    return nil
end

--- Is the region in a window shrunk to a dot (see SHRUNK)?
function Glass.Shrunk(region)
    local own = OwnScale(region)
    return own ~= nil and own < ScreenScale() * SHRUNK
end

--- One screen pixel in the region's own units, so a 1 pixel line stays one
--- pixel at any UI scale. 1 when the client can't say.
function Glass.Pixel(region)
    local ok, _, height = pcall(function() return GetPhysicalScreenSize() end)
    if not ok or type(height) ~= "number" or height <= 0 then return 1 end
    local screen = ScreenScale()
    local scale = OwnScale(region) or screen
    if scale < screen * SHRUNK then scale = screen end
    return 768 / height / scale
end

-- Our own words under the screen, for measuring words that sit in a shrunk
-- window: the game measures those far too wide.
local measure

--- How wide the font string's words are, in its own units at full size.
function Glass.TextWidth(fs)
    if type(fs) ~= "table" or type(fs.GetStringWidth) ~= "function" then return 0 end
    if not Glass.Shrunk(fs) then return tonumber(fs:GetStringWidth()) or 0 end
    if not measure then
        local holder = CreateFrame("Frame", nil, rawget(_G, "UIParent"))
        holder:Hide()
        measure = holder:CreateFontString(nil, "OVERLAY")
        measure:SetWordWrap(false)
    end
    local face, size, flags = fs:GetFont()
    if not (face and pcall(measure.SetFont, measure, face, size, flags or "")) then
        Theme.Font(measure, size)
    end
    measure:SetText(fs:GetText() or "")
    return tonumber(measure:GetStringWidth()) or 0
end

--- `n` mockup pixels (at 4K) as whole screen pixels, in the region's own
--- units: at least one, so a thin line stays sharp at any UI scale.
function Glass.Px(region, n)
    local px = Glass.Pixel(region)
    return math.max(1, math.floor(S(n) / px + 0.5)) * px
end

local function Color(key)
    local color = type(key) == "table" and key or C[key]
    if type(color) ~= "table" then return 1, 1, 1, 1 end
    return color[1], color[2], color[3], color[4] or 1
end
Glass.Color = Color

-- The color as the game's color object. One for a key of ours is kept and
-- given again (the game only reads it): the auction house asks for the same
-- few hundreds of times as it is built.
local made = {}
local function MakeColor(key, alpha)
    local r, g, b, a = Color(key)
    local value = alpha or a
    local kept = type(key) == "string" and (made[key] or {}) or nil
    if kept and kept[value] then return kept[value] end
    local maker = rawget(_G, "CreateColor")
    local color
    if type(maker) == "function" then
        color = maker(r, g, b, value)
    else
        color = { r = r, g = g, b = b, a = value }
    end
    if kept then
        kept[value] = color
        made[key] = kept
    end
    return color
end

--- Fills a texture with a solid color key (alpha may be given apart).
function Glass.Fill(texture, key, alpha)
    local r, g, b, a = Color(key)
    texture:SetColorTexture(r, g, b, alpha or a)
    return texture
end

--- A vertical gradient, `top` color at the top, `bottom` at the bottom.
function Glass.Vertical(texture, top, bottom, topAlpha, bottomAlpha)
    texture:SetColorTexture(1, 1, 1, 1)
    local ok = pcall(texture.SetGradient, texture, "VERTICAL",
        MakeColor(bottom, bottomAlpha), MakeColor(top, topAlpha))
    if not ok then
        local r, g, b, a = Color(top)
        texture:SetColorTexture(r, g, b, topAlpha or a)
    end
    return texture
end

--- Glass.Vertical on one of our textures instead of plain white: the
--- texture's own alpha gives the shape (a fading end), the colors tint it.
function Glass.VerticalOn(texture, file, top, bottom, topAlpha, bottomAlpha)
    texture:SetTexture(MEDIA .. file)
    local ok = pcall(texture.SetGradient, texture, "VERTICAL",
        MakeColor(bottom, bottomAlpha), MakeColor(top, topAlpha))
    if not ok then
        local r, g, b, a = Color(top)
        texture:SetVertexColor(r, g, b, topAlpha or a)
    end
    return texture
end

--- A horizontal gradient, `left` color at the left, `right` at the right.
function Glass.Horizontal(texture, left, right, leftAlpha, rightAlpha)
    texture:SetColorTexture(1, 1, 1, 1)
    local ok = pcall(texture.SetGradient, texture, "HORIZONTAL",
        MakeColor(left, leftAlpha), MakeColor(right, rightAlpha))
    if not ok then
        local r, g, b, a = Color(left)
        texture:SetColorTexture(r, g, b, leftAlpha or a)
    end
    return texture
end

--- Does the client have this file of Media? Asked once a file; a client
--- that cannot say is taken at its word. A file added since the game
--- started is missing until a full restart, and the caller then draws what
--- it drew before.
local known, tester = {}, nil
function Glass.HasArt(name)
    if known[name] ~= nil then return known[name] end
    local found = true
    pcall(function()
        tester = tester or CreateFrame("Frame")
        local texture = tester:CreateTexture()
        if texture:SetTexture(MEDIA .. name) == false then found = false return end
        if type(texture.GetTextureFileID) == "function" then
            local id = texture:GetTextureFileID()
            if id == nil or id == 0 then found = false end
        end
        texture:SetTexture(nil)
    end)
    known[name] = found
    return found
end

--- Our own art, tinted with a color key.
function Glass.Art(texture, name, key, alpha)
    texture:SetTexture(MEDIA .. name)
    local r, g, b, a = Color(key or "text")
    if key == nil then r, g, b, a = 1, 1, 1, 1 end
    texture:SetVertexColor(r, g, b, alpha or a)
    return texture
end

-- Every word on the glass has a soft shadow one pixel down and right
-- (`wordShadow`), a little firmer under gold words (`wordShadowGold`): the
-- same as the five addons' glass look (their UI/GlassLook.lua, FILE_VERSION
-- 18).
Glass.GOLD_WORDS = { accent = true, accentHi = true, gold = true, goldLight = true }

--- Give `fs` the word shadow for words in `colorKey`.
function Glass.Shade(fs, colorKey)
    if type(fs) ~= "table" then return fs end
    local r, g, b, a = Color(Glass.GOLD_WORDS[colorKey] and "wordShadowGold" or "wordShadow")
    pcall(fs.SetShadowColor, fs, r, g, b, a)
    pcall(fs.SetShadowOffset, fs, 1, -1)
    return fs
end

--- A font string in the game's font, with the word shadow.
function Glass.Text(parent, size, colorKey, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    Theme.Font(fs, size or Z.font, colorKey or "text")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    Glass.Shade(fs, colorKey or "text")
    return fs
end

--- A 1 pixel line along one side of `frame`: "TOP", "BOTTOM", "LEFT" or
--- "RIGHT", inset by `inset` units at both ends.
function Glass.Line(frame, side, key, layer, inset, sublevel)
    local line = frame:CreateTexture(nil, layer or "BORDER", nil, sublevel or 0)
    Glass.Fill(line, key)
    local px = Glass.Pixel(frame)
    inset = inset or 0
    if side == "TOP" or side == "BOTTOM" then
        line:SetPoint(side .. "LEFT", frame, side .. "LEFT", inset, 0)
        line:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", -inset, 0)
        line:SetHeight(px)
    else
        line:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, -inset)
        line:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, inset)
        line:SetWidth(px)
    end
    return line
end

local SIDES = { "TOP", "BOTTOM", "LEFT", "RIGHT" }

-- The dark line round an icon's outside, `px` wide: top and bottom run
-- past the corners, the sides fill between them.
local function OuterLines(holder, px)
    local lines = {}
    local function Line(a, ax, ay, b, bx, by)
        local line = holder:CreateTexture(nil, "BACKGROUND")
        line:SetPoint(a[1], holder, a[2], ax, ay)
        line:SetPoint(b[1], holder, b[2], bx, by)
        line:SetColorTexture(0, 0, 0, 0.7)
        lines[#lines + 1] = line
    end
    Line({ "BOTTOMLEFT", "TOPLEFT" }, -px, 0, { "TOPRIGHT", "TOPRIGHT" }, px, px)
    Line({ "TOPLEFT", "BOTTOMLEFT" }, -px, 0, { "BOTTOMRIGHT", "BOTTOMRIGHT" }, px, -px)
    Line({ "TOPRIGHT", "TOPLEFT" }, 0, 0, { "BOTTOMLEFT", "BOTTOMLEFT" }, -px, 0)
    Line({ "TOPLEFT", "TOPRIGHT" }, 0, 0, { "BOTTOMRIGHT", "BOTTOMRIGHT" }, px, 0)
    return lines
end

local function SetEdgeQuality(self, quality)
    local holder = self.holder
    if not self.outer then self.outer = OuterLines(holder, Glass.Px(holder, 2)) end
    local colors = rawget(_G, "ITEM_QUALITY_COLORS")
    local c = type(quality) == "number" and quality >= 2 and type(colors) == "table" and colors[quality]
    local thick = Glass.Px(holder, 2)
    local r, g, b, a = 1, 1, 1, 0.3
    if type(c) == "table" and c.r then
        r, g, b, a = c.r, c.g, c.b, 0.7
    elseif quality == 0 then
        r, g, b, a = 0.62, 0.62, 0.62, 0.55
    end
    -- A row drawn again mostly holds an item of the same quality.
    if self.r == r and self.g == g and self.b == b and self.a == a and self.thick == thick then return end
    self.r, self.g, self.b, self.a, self.thick = r, g, b, a, thick
    for side, line in pairs(self.lines) do
        line:SetColorTexture(r, g, b, a)
        if side == "TOP" or side == "BOTTOM" then line:SetHeight(thick) else line:SetWidth(thick) end
    end
end

--- An icon's frame: a faint edge until :SetQuality(quality) is called; then
--- (the new look, 2026-12-15) a 2 pixel ring in the item's quality color
--- (white for Common, grey for Poor) inside a 2 pixel dark line.
function Glass.IconEdges(holder)
    local edge = { lines = {}, holder = holder, SetQuality = SetEdgeQuality }
    for _, side in ipairs(SIDES) do
        edge.lines[side] = Glass.Line(holder, side, "iconEdge", "OVERLAY")
    end
    return edge
end

--------------------------------------------------------------------------------
-- Rounded rectangles
--------------------------------------------------------------------------------

local CORNERS = {
    -- point, x sign, y sign, texcoords (left, right, top, bottom)
    { "TOPLEFT", 1, -1, 0, 1, 0, 1 },
    { "TOPRIGHT", -1, -1, 1, 0, 0, 1 },
    { "BOTTOMLEFT", 1, 1, 0, 1, 1, 0 },
    { "BOTTOMRIGHT", -1, 1, 1, 0, 1, 0 },
}

-- The rounded rectangle's own functions, shared by all of them.
local function FitBody(parts)
    local upperHeight = parts.px
    if parts.mid then
        local height = (parts.frame:GetHeight() or 0) - 2 * parts.inset
        upperHeight = math.max(parts.px, height * (parts.midAt or 0.55) - parts.radius)
    end
    parts.upper:SetHeight(upperHeight)
end

local function SetBody(self, top, bottom, topAlpha, bottomAlpha, mid, midAlpha, midAt)
    self.top, self.bottom, self.mid = top, bottom, mid
    self.topAlpha, self.bottomAlpha, self.midAlpha = topAlpha, bottomAlpha, midAlpha
    self.midAt = midAt
    local _, _, _, ta = Color(top)
    local _, _, _, ba = Color(bottom)
    ta, ba = topAlpha or ta, bottomAlpha or ba
    for _, tex in ipairs(self.corners) do
        local key, alpha = top, ta
        if not tex._top then key, alpha = bottom, ba end
        local cr, cg, cb = Color(key)
        if tex:GetTexture() then
            tex:SetVertexColor(cr, cg, cb, alpha)
        else
            tex:SetColorTexture(cr, cg, cb, alpha)
        end
    end
    Glass.Fill(self.topStrip, top, ta)
    Glass.Fill(self.bottomStrip, bottom, ba)
    if mid then
        Glass.Vertical(self.upper, top, mid, ta, midAlpha)
        Glass.Vertical(self.lower, mid, bottom, midAlpha, ba)
    else
        -- One gradient: the upper piece is a pixel of the top color.
        Glass.Fill(self.upper, top, ta)
        Glass.Vertical(self.lower, top, bottom, ta, ba)
    end
    FitBody(self)
end

local function SetEdge(self, key, alpha)
    local er, eg, eb, ea = Color(key)
    for _, tex in ipairs(self.edges) do
        if tex._ring then
            tex:SetVertexColor(er, eg, eb, alpha or ea)
        else
            tex:SetColorTexture(er, eg, eb, alpha or ea)
        end
    end
end

local function SetPartsShown(self, shown)
    for _, tex in ipairs(self.corners) do tex:SetShown(shown) end
    for _, tex in ipairs(self.edges) do tex:SetShown(shown) end
    self.topStrip:SetShown(shown)
    self.bottomStrip:SetShown(shown)
    self.upper:SetShown(shown)
    self.lower:SetShown(shown)
end

--- A rounded rectangle drawn on `frame`: a body (a gradient from `top` to
--- `bottom`, through `mid` at `midAt` when given) and a 1 pixel edge.
--- opts: radius, top, bottom, mid, midAt, topAlpha, bottomAlpha, midAlpha,
--- edge (color key or false), layer, sublevel, squareTop, inset.
--- Returns the parts, with :SetBody(top, bottom) and :SetEdge(key).
function Glass.RoundRect(frame, opts)
    opts = opts or {}
    local r = opts.radius or Z.radius
    local layer = opts.layer or "BACKGROUND"
    local sub = opts.sublevel or 0
    local inset = opts.inset or 0
    local px = Glass.Pixel(frame)
    local parts = { frame = frame, corners = {}, edges = {}, radius = r, inset = inset, px = px,
        SetBody = SetBody, SetEdge = SetEdge, SetShown = SetPartsShown }

    local function Tex(lay, sublevel)
        return frame:CreateTexture(nil, lay, nil, sublevel)
    end

    -- The corners and the strips between them, top and bottom.
    for i, corner in ipairs(CORNERS) do
        local point, sx, sy = corner[1], corner[2], corner[3]
        local isTop = point:find("^TOP") ~= nil
        local tex = Tex(layer, sub)
        tex:SetSize(r, r)
        tex:SetPoint(point, frame, point, sx * inset, sy * inset)
        if isTop and opts.squareTop then
            tex:SetColorTexture(1, 1, 1, 1)
        else
            tex:SetTexture(MEDIA .. "corner_fill")
            tex:SetTexCoord(corner[4], corner[5], corner[6], corner[7])
        end
        tex._top = isTop
        parts.corners[i] = tex
    end
    local topStrip = Tex(layer, sub)
    topStrip:SetPoint("TOPLEFT", parts.corners[1], "TOPRIGHT")
    topStrip:SetPoint("BOTTOMRIGHT", parts.corners[2], "BOTTOMLEFT")
    local bottomStrip = Tex(layer, sub)
    bottomStrip:SetPoint("TOPLEFT", parts.corners[3], "TOPRIGHT")
    bottomStrip:SetPoint("BOTTOMRIGHT", parts.corners[4], "BOTTOMLEFT")
    parts.topStrip, parts.bottomStrip = topStrip, bottomStrip

    -- The body between the strips, in one or two gradients.
    local upper = Tex(layer, sub)
    upper:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -(r + inset))
    upper:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -(r + inset))
    local lower = Tex(layer, sub)
    lower:SetPoint("TOPLEFT", upper, "BOTTOMLEFT")
    lower:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, r + inset)
    parts.upper, parts.lower = upper, lower

    -- The edge: four lines and a ring piece at each corner.
    if opts.edge ~= false then
        local edgeTex = r <= S(8) and "corner_edge7" or "corner_edge10"
        for i, corner in ipairs(CORNERS) do
            local point, sx, sy = corner[1], corner[2], corner[3]
            local isTop = point:find("^TOP") ~= nil
            if not (isTop and opts.squareTop) then
                local ring = Tex("BORDER", 0)
                ring:SetSize(r, r)
                ring:SetPoint(point, frame, point, sx * inset, sy * inset)
                ring:SetTexture(MEDIA .. edgeTex)
                ring:SetTexCoord(corner[4], corner[5], corner[6], corner[7])
                parts.edges[#parts.edges + 1] = ring
                ring._ring = true
            end
        end
        local top = Tex("BORDER", 0)
        local topInset = opts.squareTop and 0 or r
        top:SetPoint("TOPLEFT", frame, "TOPLEFT", inset + topInset, -inset)
        top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(inset + topInset), -inset)
        top:SetHeight(px)
        local bottom = Tex("BORDER", 0)
        bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset + r, inset)
        bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(inset + r), inset)
        bottom:SetHeight(px)
        local left = Tex("BORDER", 0)
        left:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -(inset + topInset))
        left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, inset + r)
        left:SetWidth(px)
        local right = Tex("BORDER", 0)
        right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -(inset + topInset))
        right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset + r)
        right:SetWidth(px)
        for _, line in ipairs({ top, bottom, left, right }) do
            parts.edges[#parts.edges + 1] = line
        end
        parts.edgeTop = top
    end

    parts:SetBody(opts.top or "bodyTop", opts.bottom or opts.top or "bodyBottom",
        opts.topAlpha, opts.bottomAlpha, opts.mid, opts.midAlpha, opts.midAt)
    if opts.edge ~= false then parts:SetEdge(opts.edge or "edge") end
    -- With no middle color the upper piece stays a pixel tall, whatever the
    -- frame's height.
    frame:HookScript("OnSizeChanged", function() if parts.mid then FitBody(parts) end end)
    return parts
end

--------------------------------------------------------------------------------
-- Cut shapes (the new look, 2026-12-15)
--------------------------------------------------------------------------------

-- The color `t` of the way from a to b (tables of r, g, b, a).
local function Mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t,
        a[3] + (b[3] - a[3]) * t, (a[4] or 1) + ((b[4] or 1) - (a[4] or 1)) * t }
end
Glass.Mix = Mix

--- `top` laid over `bottom`, as see-through paint lies on paint.
function Glass.Over(top, bottom)
    local ta, ba = top[4] or 1, bottom[4] or 1
    local a = ta + ba * (1 - ta)
    if a <= 0 then return { 0, 0, 0, 0 } end
    local out = { 0, 0, 0, a }
    for i = 1, 3 do out[i] = (top[i] * ta + bottom[i] * ba * (1 - ta)) / a end
    return out
end

-- A color key or table as a fresh table of four.
local function Rgba(key, alpha)
    local r, g, b, a = Color(key)
    return { r, g, b, alpha or a }
end
Glass.Rgba = Rgba

-- The color at `y` down a list of stops ({ y, color }, sorted).
local function At(stops, y)
    if y <= stops[1][1] then return stops[1][2] end
    for i = 2, #stops do
        local a, b = stops[i - 1], stops[i]
        if y <= b[1] then
            local span = b[1] - a[1]
            if span <= 0 then return b[2] end
            return Mix(a[2], b[2], (y - a[1]) / span)
        end
    end
    return stops[#stops][2]
end
Glass.At = At

-- Shades `tex` (plain or our art) from `top` to `bottom`.
local function Shade(tex, top, bottom)
    local ok = pcall(tex.SetGradient, tex, "VERTICAL", MakeColor(bottom), MakeColor(top))
    if not ok then
        local mid = Mix(top, bottom, 0.5)
        tex:SetVertexColor(mid[1], mid[2], mid[3], mid[4])
    end
end

-- A shape's corners: point, x and y signs, the art's texcoords, and
-- whether it is at the top.
local SHAPE_CORNERS = {
    { "TOPLEFT", 1, -1, 0, 1, 0, 1, true },
    { "TOPRIGHT", -1, -1, 1, 0, 0, 1, true },
    { "BOTTOMLEFT", 1, 1, 0, 1, 1, 0, false },
    { "BOTTOMRIGHT", -1, 1, 1, 0, 1, 0, false },
}

--- A shape with its corners cut on the slant, drawn on `frame` and shaded
--- down its height. opts: cut (the corner, in units; 0 for square),
--- inset (from the frame's edges), layer, sublevel, squareTop (square top
--- corners: a drop-down hanging from the bar), stops(height): the colors
--- down it, a list of { y, color } with y from 0 at its top to height.
--- Returns the shape, with :Fit(), :SetStops(fn) and :SetShown(shown).
function Glass.Shape(frame, opts)
    opts = opts or {}
    local inset = opts.inset or 0
    local layer, sub = opts.layer or "BACKGROUND", opts.sublevel or 0
    local cut = math.max(0, opts.cut or 0)
    local shape = { frame = frame, corners = {}, segments = {}, cut = cut, stops = opts.stops, shown = true }

    local function Tex()
        return frame:CreateTexture(nil, layer, nil, sub)
    end
    local function Corner(tex, corner, square)
        if square then
            tex:SetColorTexture(1, 1, 1, 1)
            tex:SetTexCoord(0, 1, 0, 1)
        else
            tex:SetTexture(MEDIA .. "cut_fill")
            tex:SetTexCoord(corner[4], corner[5], corner[6], corner[7])
        end
    end
    for i, corner in ipairs(SHAPE_CORNERS) do
        local tex = Tex()
        tex:SetSize(math.max(cut, 0.01), math.max(cut, 0.01))
        tex:SetPoint(corner[1], frame, corner[1], corner[2] * inset, corner[3] * inset)
        Corner(tex, corner, corner[8] and opts.squareTop)
        tex._top = corner[8]
        shape.corners[i] = tex
    end
    local topStrip = Tex()
    topStrip:SetPoint("TOPLEFT", shape.corners[1], "TOPRIGHT")
    topStrip:SetPoint("BOTTOMRIGHT", shape.corners[2], "BOTTOMLEFT")
    topStrip:SetColorTexture(1, 1, 1, 1)
    local bottomStrip = Tex()
    bottomStrip:SetPoint("TOPLEFT", shape.corners[3], "TOPRIGHT")
    bottomStrip:SetPoint("BOTTOMRIGHT", shape.corners[4], "BOTTOMLEFT")
    bottomStrip:SetColorTexture(1, 1, 1, 1)
    shape.topStrip, shape.bottomStrip = topStrip, bottomStrip

    function shape:Fit()
        local height = (frame:GetHeight() or 0) - 2 * inset
        if height <= 0 or type(self.stops) ~= "function" then return end
        local c = math.min(self.cut, height / 2)
        local stops = self.stops(height) or {}
        table.sort(stops, function(a, b) return a[1] < b[1] end)
        if #stops == 0 then return end
        for _, tex in ipairs(self.corners) do tex:SetSize(math.max(c, 0.01), math.max(c, 0.01)) end
        local top, under = At(stops, 0), At(stops, c)
        local over, bottom = At(stops, height - c), At(stops, height)
        for _, tex in ipairs(self.corners) do
            if tex._top then Shade(tex, top, under) else Shade(tex, over, bottom) end
            tex:SetShown(self.shown and c > 0)
        end
        Shade(topStrip, top, under)
        Shade(bottomStrip, over, bottom)
        topStrip:SetShown(self.shown and c > 0)
        bottomStrip:SetShown(self.shown and c > 0)

        -- The body between, cut where the stops are.
        local ys = { c }
        for _, stop in ipairs(stops) do
            if stop[1] > ys[#ys] + 0.01 and stop[1] < height - c - 0.01 then ys[#ys + 1] = stop[1] end
        end
        ys[#ys + 1] = height - c
        for i = 1, #ys - 1 do
            local tex = self.segments[i]
            if not tex then
                tex = Tex()
                tex:SetColorTexture(1, 1, 1, 1)
                self.segments[i] = tex
            end
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -(inset + ys[i]))
            tex:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -(inset + ys[i]))
            tex:SetHeight(math.max(0.01, ys[i + 1] - ys[i]))
            Shade(tex, At(stops, ys[i]), At(stops, ys[i + 1]))
            tex:SetShown(self.shown and ys[i + 1] > ys[i])
        end
        for i = #ys, #self.segments do self.segments[i]:Hide() end
    end

    function shape:SetStops(fn)
        self.stops = fn
        self:Fit()
    end

    --- Square top corners (a pop-up level with the bar) or cut ones.
    function shape:SetSquareTop(square)
        for i, corner in ipairs(SHAPE_CORNERS) do
            if corner[8] then Corner(self.corners[i], corner, square) end
        end
        self:Fit()
    end

    function shape:SetShown(shown)
        self.shown = shown and true or false
        if not self.shown then
            for _, tex in ipairs(self.corners) do tex:Hide() end
            for _, tex in ipairs(self.segments) do tex:Hide() end
            topStrip:Hide()
            bottomStrip:Hide()
        else
            self:Fit()
        end
    end

    frame:HookScript("OnSizeChanged", function() shape:Fit() end)
    shape:Fit()
    return shape
end

--- Flat stops: one color all the way down.
function Glass.Flat(key, alpha)
    local color = Rgba(key, alpha)
    return function(height) return { { 0, color }, { height, color } } end
end

--- A line cut into the glass: a dark line over a faint light one (side by
--- side when `vertical`). Anchor and size it along its length like any
--- frame; it is two mockup pixels of each.
function Glass.Etch(parent, vertical)
    local etch = CreateFrame("Frame", nil, parent)
    local half = Glass.Px(parent, 2)
    local dark = etch:CreateTexture(nil, "BORDER")
    Glass.Fill(dark, "etchDark")
    local light = etch:CreateTexture(nil, "BORDER")
    Glass.Fill(light, "etchLight")
    if vertical then
        etch:SetWidth(2 * half)
        dark:SetPoint("TOPLEFT", etch, "TOPLEFT")
        dark:SetPoint("BOTTOMLEFT", etch, "BOTTOMLEFT")
        dark:SetWidth(half)
        light:SetPoint("TOPRIGHT", etch, "TOPRIGHT")
        light:SetPoint("BOTTOMRIGHT", etch, "BOTTOMRIGHT")
        light:SetWidth(half)
    else
        etch:SetHeight(2 * half)
        dark:SetPoint("TOPLEFT", etch, "TOPLEFT")
        dark:SetPoint("TOPRIGHT", etch, "TOPRIGHT")
        dark:SetHeight(half)
        light:SetPoint("BOTTOMLEFT", etch, "BOTTOMLEFT")
        light:SetPoint("BOTTOMRIGHT", etch, "BOTTOMRIGHT")
        light:SetHeight(half)
    end
    etch.dark, etch.light = dark, light
    return etch
end

--------------------------------------------------------------------------------
-- Soft shadows and glows
--------------------------------------------------------------------------------

--- A soft shadow (or glow) round `frame`, drawn behind it: a box the size
--- of the frame, `drop` units lower, blurred by `sigma` units, in `key`.
--- Like a web page's box shadow, nothing is drawn under the frame itself, so
--- the world seen through the glass is not darkened.
---
--- The blur is our blurred-box corner texture (two blur widths each side of
--- the box edge). The ground round the frame is cut into cells where each
--- direction either fades or stays flat, and each cell shows the matching
--- part of the texture. Every cell is anchored to the frame's edges, so it
--- follows the frame as it grows. The frame should be at least four blur
--- widths across and four plus the drop tall. `art` "shadow_cut" follows a
--- window's cut corners.
function Glass.Halo(frame, key, sigma, drop, layer, sublevel, art)
    local reach = 2 * sigma
    drop = drop or 0
    local r, g, b, a = Color(key)
    local pieces = {}

    -- Where the shading reads its texture, from how far a point is inside
    -- the box edge (negative outside): 0 far outside, 1 well inside.
    local function U(inside)
        inside = math.max(-reach, math.min(reach, inside))
        return (inside / sigma + 2) / 4
    end

    -- Cells across: offsets from the frame's left or right edge, with how
    -- far inside the box each end is. The middle cell is flat.
    local across = {
        { "LEFT", -reach, "LEFT", 0, -reach, 0, false },
        { "LEFT", 0, "LEFT", reach, 0, reach, true },
        { "LEFT", reach, "RIGHT", -reach, reach, reach, true },
        { "RIGHT", -reach, "RIGHT", 0, reach, 0, true },
        { "RIGHT", 0, "RIGHT", reach, 0, -reach, false },
    }
    -- Cells up and down: offsets from the frame's top or bottom edge (up is
    -- plus), with how far inside the box (which sits `drop` lower) each end
    -- is, and whether the cell lies beside the frame rather than above or
    -- below it.
    local tall = {
        { "TOP", reach - drop, "TOP", 0, -reach, -drop, false },
        { "TOP", 0, "TOP", -drop, -drop, 0, true },
        { "TOP", -drop, "TOP", -drop - reach, 0, reach, true },
        { "TOP", -drop - reach, "BOTTOM", reach - drop, reach, reach, true },
        { "BOTTOM", reach - drop, "BOTTOM", 0, reach, drop, true },
        { "BOTTOM", 0, "BOTTOM", -drop, drop, 0, false },
        { "BOTTOM", -drop, "BOTTOM", -drop - reach, 0, -reach, false },
    }

    for _, x in ipairs(across) do
        for _, y in ipairs(tall) do
            -- A cell inside both the frame's width and its height is under
            -- the frame: leave it out.
            local under = x[7] and y[7]
            local width = (x[3] == x[1]) and (x[4] - x[2]) or nil
            local height = (y[3] == y[1]) and (y[2] - y[4]) or nil
            if not under and (width == nil or width > 0) and (height == nil or height > 0) then
                local tex = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or -8)
                tex:SetTexture(MEDIA .. (art or "shadow_corner"))
                tex:SetPoint("TOPLEFT", frame, y[1] .. x[1], x[2], y[2])
                tex:SetPoint("BOTTOMRIGHT", frame, y[3] .. x[3], x[4], y[4])
                tex:SetTexCoord(U(x[5]), U(x[6]), U(y[5]), U(y[6]))
                tex:SetVertexColor(r, g, b, a)
                pieces[#pieces + 1] = tex
            end
        end
    end

    function pieces:SetShown(shown)
        for _, tex in ipairs(self) do tex:SetShown(shown) end
    end
    function pieces:SetColor(colorKey, alpha)
        local cr, cg, cb, ca = Color(colorKey)
        for _, tex in ipairs(self) do tex:SetVertexColor(cr, cg, cb, alpha or ca) end
    end
    return pieces
end

--- A soft glow round a thin line (`line`, a texture or frame), `sigma`
--- units wide, drawn on `frame` behind its other pieces in `layer`.
--- `thick` is the line's height: a thin line blurred gives a faint glow,
--- about thick / (sigma * 2.5) at its middle, as the mockups' shadows do.
function Glass.LineGlow(frame, line, key, sigma, layer, sublevel, thick)
    local reach = 2 * sigma
    local r, g, b, a = Color(key)
    a = a * math.min(1, (thick or sigma) / (sigma * math.sqrt(2 * math.pi)))
    local pieces = {}
    local function Tex()
        local tex = frame:CreateTexture(nil, layer or "ARTWORK", nil, sublevel or -2)
        tex:SetVertexColor(r, g, b, a)
        pieces[#pieces + 1] = tex
        return tex
    end
    local middle = Tex()
    middle:SetTexture(MEDIA .. "bump_v")
    middle:SetPoint("TOPLEFT", line, "LEFT", 0, reach)
    middle:SetPoint("BOTTOMRIGHT", line, "RIGHT", 0, -reach)
    local leftEnd = Tex()
    leftEnd:SetTexture(MEDIA .. "bump")
    leftEnd:SetTexCoord(0, 0.5, 0, 1)
    leftEnd:SetPoint("TOPRIGHT", middle, "TOPLEFT")
    leftEnd:SetPoint("BOTTOMRIGHT", middle, "BOTTOMLEFT")
    leftEnd:SetWidth(reach)
    local rightEnd = Tex()
    rightEnd:SetTexture(MEDIA .. "bump")
    rightEnd:SetTexCoord(0.5, 1, 0, 1)
    rightEnd:SetPoint("TOPLEFT", middle, "TOPRIGHT")
    rightEnd:SetPoint("BOTTOMLEFT", middle, "BOTTOMRIGHT")
    rightEnd:SetWidth(reach)
    function pieces:SetShown(shown)
        for _, tex in ipairs(self) do tex:SetShown(shown) end
    end
    return pieces
end

--------------------------------------------------------------------------------
-- Panels
--------------------------------------------------------------------------------

--- The glass's colors down a panel `height` units tall: the smoke from top
--- to bottom through a middle stop at 45%, with the light band laid over
--- its top.
function Glass.GlassStops(big)
    local alphas = big and { C.bigAlpha, C.bigMidAlpha, C.bigBottomAlpha }
        or { C.bodyAlpha, C.bodyMidAlpha, C.bodyAlpha }
    local base0, base1, base2 = Rgba("bodyTop", alphas[1]), Rgba("bodyMid", alphas[2]), Rgba("bodyBottom", alphas[3])
    local band0, band1 = Rgba("lightBand"), Rgba("lightBandMid")
    local band2 = { band1[1], band1[2], band1[3], 0 }
    return function(height)
        local base = { { 0, base0 }, { 0.45 * height, base1 }, { height, base2 } }
        local band = { { 0, band0 }, { Z.bandTall, band1 }, { Z.bandFade, band2 } }
        local ys = { 0, Z.bandTall, Z.bandFade, 0.45 * height, height }
        table.sort(ys)
        local stops = {}
        for _, y in ipairs(ys) do
            if y >= 0 and y <= height and (#stops == 0 or y > stops[#stops][1]) then
                stops[#stops + 1] = { y, Glass.Over(At(band, y), At(base, y)) }
            end
        end
        return stops
    end
end

--- A glass panel (the new look, 2026-12-15): smoked glass, lighter at the
--- top with a faint grain, in a thin gold rim with its corners cut on the
--- slant, a dark line inside the rim, and a soft shadow that follows the
--- cut. opts: big (the auction house: less see-through), cut, squareTop (a
--- drop-down hanging from the bar, with a gold line on top), noShadow,
--- name, strata.
--- The frame has .rim, .dark and .glass (its shapes), .backing (the shade
--- under the rim), .grains (the grain, in three strips that keep off the
--- cut corners; .grain is the middle one), .topLight and .shadow, and
--- :SetSquareTop(square) for a pop-up that comes level with the bar.
function Glass.Panel(parent, opts)
    opts = opts or {}
    local frame = CreateFrame("Frame", opts.name, parent or rawget(_G, "UIParent"))
    if opts.strata then frame:SetFrameStrata(opts.strata) end
    local cut = opts.cut or (opts.big and Z.cut or Z.cutSmall)
    local rim = Glass.Px(frame, 2)
    local glassCut = cut - rim
    frame.squareTop = opts.squareTop and true or false

    -- Under the rim, the shade the shadow would lay there: the rim is
    -- partly see-through, and over a bright world it would take the
    -- world's color. A frame with no shadow has none.
    if not opts.noShadow then
        local backing = { Rgba("rimBackingTop"), Rgba("rimBackingMid"), Rgba("rimBackingBottom") }
        frame.backing = Glass.Shape(frame, {
            cut = cut, squareTop = opts.squareTop, sublevel = -8,
            stops = function(height)
                return { { 0, backing[1] }, { 0.45 * height, backing[2] }, { height, backing[3] } }
            end,
        })
    end
    local rimStops = { Rgba("rimTop"), Rgba("rimUpper"), Rgba("rimMid"), Rgba("rimBottom") }
    frame.rim = Glass.Shape(frame, {
        cut = cut, squareTop = opts.squareTop, sublevel = -7,
        stops = function(height)
            return { { 0, rimStops[1] }, { Z.rimFade, rimStops[2] }, { 0.45 * height, rimStops[3] }, { height, rimStops[4] } }
        end,
    })
    frame.dark = Glass.Shape(frame, {
        cut = cut - rim / 2, inset = rim, squareTop = opts.squareTop, sublevel = -6,
        stops = Glass.Flat("rimDark"),
    })
    frame.glass = Glass.Shape(frame, {
        cut = glassCut, inset = 2 * rim, squareTop = opts.squareTop, sublevel = -5,
        stops = Glass.GlassStops(opts.big),
    })
    frame.bodyAlpha = opts.big and C.bigBottomAlpha or C.bodyAlpha

    -- The corners cut off the foot hold a little shade, as the shadow
    -- round them does: bare, they showed as light notches.
    if not opts.noShadow then
        frame.cutShades = {}
        for i, spot in ipairs({ { "BOTTOMLEFT", 1, 0, 0, 1 }, { "BOTTOMRIGHT", 0, 1, 0, 1 } }) do
            local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
            tex:SetPoint(spot[1], frame, spot[1], 0, 0)
            tex:SetSize(cut, cut)
            Glass.Art(tex, "cut_fill", "cutShade")
            tex:SetTexCoord(spot[2], spot[3], spot[4], spot[5])
            frame.cutShades[i] = tex
        end
    end

    -- The grain, tiled one texel to a screen pixel, runs to the dark line
    -- in three strips: a top and a foot strip between the cut corners and
    -- the middle the full width. Each strip's place in the tiling is kept,
    -- so the three meet without a seam.
    local px = Glass.Pixel(frame)
    local gr, gg, gb, ga = Color("grain")
    local grains = {}
    for i = 1, 3 do
        local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
        tex:SetTexture(MEDIA .. "grain", "REPEAT", "REPEAT")
        tex:SetVertexColor(gr, gg, gb, ga)
        grains[i] = tex
    end
    frame.grains, frame.grain = grains, grains[2]

    -- A bright line along the glass's top.
    local topLight = frame:CreateTexture(nil, "BACKGROUND", nil, -3)
    Glass.Fill(topLight, "topLight")
    topLight:SetHeight(Glass.Px(frame, 2))
    frame.topLight = topLight

    local function Layout(self)
        local inset = 2 * rim
        local width = math.max(0, (self:GetWidth() or 0) - 2 * inset)
        local height = math.max(0, (self:GetHeight() or 0) - 2 * inset)
        local c = math.max(0, math.min(glassCut, height / 2, width / 2))
        local top = self.squareTop and 0 or c
        local pieces = {
            { top, 0, width - 2 * top, c },
            { 0, c, width, height - 2 * c },
            { c, height - c, width - 2 * c, c },
        }
        for i, piece in ipairs(pieces) do
            local tex, x, y, w, h = grains[i], piece[1], piece[2], piece[3], piece[4]
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", self, "TOPLEFT", inset + x, -(inset + y))
            tex:SetSize(math.max(0.01, w), math.max(0.01, h))
            local unit = px * 128
            tex:SetTexCoord(x / unit, (x + w) / unit, y / unit, (y + h) / unit)
            tex:SetShown(w > 0.01 and h > 0.01)
        end
        topLight:ClearAllPoints()
        topLight:SetPoint("TOPLEFT", self, "TOPLEFT", inset + top, -inset)
        topLight:SetPoint("TOPRIGHT", self, "TOPRIGHT", -(inset + top), -inset)
    end
    frame:HookScript("OnSizeChanged", Layout)
    Layout(frame)

    --- Square top corners for a pop-up that comes level with the bar, or
    --- cut ones again.
    function frame:SetSquareTop(square)
        square = square and true or false
        if self.squareTop == square then return end
        self.squareTop = square
        for _, shape in ipairs({ self.backing, self.rim, self.dark, self.glass }) do
            if shape then shape:SetSquareTop(square) end
        end
        Layout(self)
    end

    -- A drop-down hangs from the bar by a thin gold line, bright on the left.
    if opts.squareTop then
        local gold = frame:CreateTexture(nil, "BORDER", nil, 3)
        gold:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        gold:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
        gold:SetHeight(math.max(px, Z.pickedLine))
        Glass.Horizontal(gold, "accentHi", "accent", 1, 0.25)
        frame.goldTop = gold
    end

    if not opts.noShadow then
        frame.shadow = Glass.Halo(frame, "shadow", S(26), S(27), nil, nil, "shadow_cut")
    end
    return frame
end

--------------------------------------------------------------------------------
-- Buttons
--------------------------------------------------------------------------------

-- Bronze Plate (the owner's pick for every button, 2026-12-04; never solid
-- gold, 2026-12-10), square with a bevel lit from above (the new look,
-- 2026-12-15): a dark metal face in a thin gold edge, a light line inside
-- its top and a dark one inside its foot, gold words. The main one and the
-- picked one are bronze; "chosen" is a picked one that leaves the bronze to
-- the main button (its words lit; Snipe's Watch: adds a wash). Under the mouse the edge and face light a step;
-- held, the face sinks and the words drop. The five addons' buttons wear
-- the same while this addon is loaded (their UI/GlassLook.lua).
local BUTTON_STYLES = {
    plain = { top = "plateTop", bottom = "plateBottom", edge = "buttonEdge", bevel = "bevelLight", text = "accent",
        litTop = "plateLitTop", litBottom = "plateLitBottom", litEdge = "buttonEdgeLit", litText = "accentHi" },
    picked = { top = "pickedTop", bottom = "pickedBottom", edge = "pickedEdge", bevel = "pickedShine", text = "mainText",
        litTop = "bronzeLitMid", litBottom = "bronzeLitBottom", litEdge = "accentHi", litText = "mainText" },
    chosen = { top = "plateTop", bottom = "plateBottom", edge = "buttonEdge", bevel = "bevelLight", text = "accentHi",
        litTop = "plateLitTop", litBottom = "plateLitBottom", litEdge = "buttonEdgeLit", litText = "accentHi" },
    main = { top = "bronzeTop", mid = "bronzeMid", bottom = "bronzeBottom", edge = "bronzeEdge", bevel = "bronzeShine",
        text = "mainText", litTop = "bronzeLitTop", litMid = "bronzeLitMid", litBottom = "bronzeLitBottom",
        litEdge = "accentHi", litText = "mainText" },
}

-- How strong a button that can't be pressed is drawn (the mockups' 42%).
Glass.DIM = 0.42

-- What each look of a button is painted with, worked out the first time a
-- button wears it and shared by all of them: the face's three colors, the
-- edge, the bevel's light and dark, and the words.
local looks = {}

local function Faded(key, dim)
    local c = Rgba(key)
    c[4] = c[4] * dim
    return c
end

local function LookFor(style, on, down, enabled)
    local kept = looks[style]
    if not kept then
        kept = {}
        looks[style] = kept
    end
    local at = (on and 1 or 0) + (down and 2 or 0) + (enabled and 4 or 0)
    if kept[at] then return kept[at] end
    local look = BUTTON_STYLES[style] or BUTTON_STYLES.plain
    local dim = enabled and 1 or Glass.DIM
    local top, mid, bottom
    if down and style == "plain" then
        top, bottom = Faded("plateDownTop", dim), Faded("plateDownBottom", dim)
    else
        top = Faded(on and look.litTop or look.top, dim)
        bottom = Faded(on and look.litBottom or look.bottom, dim)
        local midKey = on and look.litMid or look.mid
        mid = midKey and Faded(midKey, dim) or nil
        if down then
            for _, c in ipairs({ top, bottom, mid }) do
                for i = 1, 3 do c[i] = c[i] * 0.7 end
            end
        end
    end
    -- Words that can't be pressed keep their color, faded with the rest.
    local words = down and style == "plain" and "downText" or (on and look.litText or look.text)
    local paint = {
        top = top, mid = mid or Mix(top, bottom, 0.3), bottom = bottom,
        edge = Faded(on and look.litEdge or look.edge, dim),
        light = Faded(down and "bevelDark" or look.bevel, dim),
        dark = Faded("bevelDark", dim),
        words = Faded(words, dim),
    }
    kept[at] = paint
    return paint
end

-- The button's own functions, shared by all of them.
local function ButtonSplit(self)
    self.faceTop:SetHeight(math.max(0.01, ((self:GetHeight() or 0) - 2 * self.edgeWidth) * 0.3))
end

--- Sizes the edge and bevel in whole screen pixels at the scale the
--- button has now. One in a window whose scale can change under it
--- (the game's auction house) asks again each time it is shown.
local function ButtonSnap(self)
    local edge = Glass.Px(self, 2)
    self.edgeWidth = edge
    for i, side in ipairs(SIDES) do
        local line = self.rims[i]
        if side == "TOP" or side == "BOTTOM" then
            line:SetPoint(side .. "LEFT", self, side .. "LEFT")
            line:SetPoint(side .. "RIGHT", self, side .. "RIGHT")
            line:SetHeight(edge)
        else
            line:SetPoint("TOP" .. side, self, "TOP" .. side, 0, -edge)
            line:SetPoint("BOTTOM" .. side, self, "BOTTOM" .. side, 0, edge)
            line:SetWidth(edge)
        end
    end
    self.faceTop:SetPoint("TOPLEFT", self, "TOPLEFT", edge, -edge)
    self.faceTop:SetPoint("TOPRIGHT", self, "TOPRIGHT", -edge, -edge)
    self.faceBottom:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -edge, edge)
    self.bevelTop:SetPoint("TOPLEFT", self, "TOPLEFT", edge, -edge)
    self.bevelTop:SetPoint("TOPRIGHT", self, "TOPRIGHT", -edge, -edge)
    self.bevelTop:SetHeight(edge)
    self.bevelBottom:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", edge, edge)
    self.bevelBottom:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -edge, edge)
    self.bevelBottom:SetHeight(edge)
    ButtonSplit(self)
end

--- Paints the button in `style` ("plain", "chosen", "picked" or "main"), lit while
--- the mouse is on it, sunk while it is held.
local function ButtonStyle(self, style, lit)
    self.style = style
    local enabled = self:IsEnabled() and not self.waiting
    local on = lit and enabled or false
    local down = self.held and enabled or false
    self.lit = lit and true or false
    local paint = LookFor(style, on, down, enabled)
    if self.paint == paint then return end
    self.paint = paint
    self.faceTop:SetColorTexture(1, 1, 1, 1)
    Shade(self.faceTop, paint.top, paint.mid)
    self.faceBottom:SetColorTexture(1, 1, 1, 1)
    Shade(self.faceBottom, paint.mid, paint.bottom)
    local c = paint.edge
    for _, line in ipairs(self.rims) do line:SetColorTexture(c[1], c[2], c[3], c[4]) end
    c = paint.light
    self.bevelTop:SetColorTexture(c[1], c[2], c[3], c[4])
    c = paint.dark
    self.bevelBottom:SetColorTexture(c[1], c[2], c[3], c[4])
    c = paint.words
    self.label:SetTextColor(c[1], c[2], c[3], c[4])
    if self.mark then self.mark:SetVertexColor(c[1], c[2], c[3], c[4]) end
end

local function ButtonLabel(self, words)
    self.label:SetText(words or "")
    if not self.fixedWidth then
        local width = Glass.TextWidth(self.label) + 2 * Z.buttonPad
        self:SetWidth(math.max(width, Z.button))
    else
        self:SetWidth(self.fixedWidth)
    end
end

--- Grey for now, and still hears its clicks: Confirm, a moment after
--- the click that brought it up (ns.HoldConfirm).
local function ButtonWaiting(self, waiting)
    waiting = waiting and true or false
    if (self.waiting or false) == waiting then return end
    self.waiting = waiting
    self:SetStyle(self.style, self.lit)
end

local function ButtonPicked(self, picked)
    if self.style == "main" then return end
    self:SetStyle(picked and "picked" or "plain", self.lit)
end

local function ButtonEnter(self) self:SetStyle(self.style, true) end
local function ButtonLeave(self) self:SetStyle(self.style, false) end
local function ButtonAgain(self) self:SetStyle(self.style, self.lit) end

local function ButtonDown(self)
    if not self:IsEnabled() or self.waiting then return end
    self.held = true
    self.label:SetPoint("CENTER", self, "CENTER", 0, -Glass.Px(self, 2))
    self:SetStyle(self.style, self.lit)
end

local function ButtonRelease(self)
    self.label:SetPoint("CENTER", self, "CENTER", 0, 0)
    if self.held then
        self.held = nil
        self:SetStyle(self.style, self.lit)
    end
end

--- A glass button. opts: main (the bronze one), width (else it fits its
--- words), height, size (font), onClick, mark (one of our pictures, drawn in
--- place of the words, in their spot and color; a client without the file
--- shows the words).
function Glass.Button(parent, label, opts)
    opts = opts or {}
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(opts.height or Z.button)
    button.edgeWidth = 0

    -- The edge: four lines round the face. Not a fill under it: a button
    -- that can't be pressed fades its face, and gold under it showed
    -- through as olive.
    local rims = {}
    for i = 1, #SIDES do rims[i] = button:CreateTexture(nil, "BACKGROUND", nil, 0) end
    -- The face, in two parts so the bronze can bend at 30%.
    local faceTop = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    local faceBottom = button:CreateTexture(nil, "BACKGROUND", nil, 1)
    faceBottom:SetPoint("TOPLEFT", faceTop, "BOTTOMLEFT")
    button:HookScript("OnSizeChanged", ButtonSplit)
    -- The bevel: light inside the top, dark inside the foot.
    button.bevelTop = button:CreateTexture(nil, "BORDER", nil, 0)
    button.bevelBottom = button:CreateTexture(nil, "BORDER", nil, 0)
    button.rim, button.rims, button.faceTop, button.faceBottom = rims[1], rims, faceTop, faceBottom
    button.Snap, button.SetStyle, button.SetLabel = ButtonSnap, ButtonStyle, ButtonLabel
    button.SetWaiting, button.SetPicked = ButtonWaiting, ButtonPicked
    button:Snap()

    local text = Glass.Text(button, opts.size or Z.fontButton, "accent")
    text:SetPoint("CENTER", button, "CENTER", 0, 0)
    text:SetJustifyH("CENTER")
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    button.label = text
    button.fixedWidth = opts.width
    if opts.mark and Glass.HasArt(opts.mark) then
        -- Held to the hidden words, so it drops with them while held.
        text:Hide()
        local mark = button:CreateTexture(nil, "OVERLAY")
        mark:SetSize(Z.buttonMark, Z.buttonMark)
        mark:SetPoint("CENTER", text, "CENTER", 0, 0)
        Glass.Art(mark, opts.mark, "accent")
        button.mark = mark
    end

    button:SetScript("OnEnter", ButtonEnter)
    button:SetScript("OnLeave", ButtonLeave)
    button:SetScript("OnMouseDown", ButtonDown)
    button:SetScript("OnMouseUp", ButtonRelease)
    button:HookScript("OnHide", ButtonRelease)
    button:HookScript("OnDisable", ButtonAgain)
    button:HookScript("OnEnable", ButtonAgain)
    if opts.onClick then
        button:SetScript("OnClick", function(self, mouse)
            local ok, err = pcall(opts.onClick, self, mouse)
            if not ok then ns.Print(tostring(err)) end
        end)
    end

    button:SetStyle(opts.main and "main" or "plain")
    button:SetLabel(label)
    return button
end

--------------------------------------------------------------------------------
-- List rows
--------------------------------------------------------------------------------

-- What a row shows while it is picked: made the first time it is, as most
-- rows never are.
local function PickedArt(row)
    -- The bronze wash, in two parts: strong to 60% of the way, then fading.
    local wash = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    wash:SetPoint("TOPLEFT", row, "TOPLEFT")
    wash:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT")
    Glass.Horizontal(wash, "rowPickedFrom", "rowPickedMid")
    local washRest = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    washRest:SetPoint("TOPLEFT", wash, "TOPRIGHT")
    washRest:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT")
    Glass.Horizontal(washRest, "rowPickedMid", "rowPickedTo")
    local function Split(self)
        wash:SetWidth(math.max(0.01, (self:GetWidth() or 0) * 0.6))
    end
    row:HookScript("OnSizeChanged", Split)
    Split(row)
    local shine = row:CreateTexture(nil, "BORDER", nil, 1)
    Glass.Fill(shine, "rowPickedShine")
    shine:SetPoint("TOPLEFT", row, "TOPLEFT")
    shine:SetPoint("TOPRIGHT", row, "TOPRIGHT")
    shine:SetHeight(Glass.Px(row, 2))
    local shade = row:CreateTexture(nil, "BORDER", nil, 1)
    Glass.Fill(shade, "rowPickedShade")
    shade:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT")
    shade:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT")
    shade:SetHeight(Glass.Px(row, 2))
    local pickedEdge = row:CreateTexture(nil, "BORDER", nil, 2)
    Glass.Vertical(pickedEdge, "pickedEdgeTop", "pickedEdgeBottom")
    pickedEdge:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    pickedEdge:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    pickedEdge:SetWidth(Glass.Px(row, 4))
    row.picked, row.pickedEdge = { wash, washRest, shine, shade }, pickedEdge
end

-- The light under the mouse, made the first time it is there.
local function HoverArt(row)
    local hover = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    hover:SetAllPoints(row)
    Glass.Fill(hover, "rowHover")
    row.hover = { hover }
end

-- The row's own functions, shared by all of them.
local function RowIndex(self, i)
    self.index = i
    self.band:SetShown(not self.noBand and i and i % 2 == 0)
end

local function RowHover(self, on)
    self.hovered = on and true or false
    local lit = self.hovered and not self.isPicked
    if lit and not self.hover then HoverArt(self) end
    if self.hover then
        for _, tex in ipairs(self.hover) do tex:SetShown(lit) end
    end
end

local function RowPicked(self, on)
    self.isPicked = on and true or false
    if self.isPicked and not self.picked then PickedArt(self) end
    if self.picked then
        for _, tex in ipairs(self.picked) do tex:SetShown(self.isPicked) end
        self.pickedEdge:SetShown(self.isPicked)
    end
    if self.hovered then self:SetHover(true) end
end

local function RowEnter(self) self:SetHover(true) end
local function RowLeave(self) self:SetHover(false) end

--- A list row (the new look, 2026-12-15). Every other row is a touch
--- lighter, with a dark line under each; the row under the mouse only gets
--- lighter (no animation, no gold edge); the picked row has a bronze wash
--- fading right, a light line inside its top and a gold left edge.
function Glass.Row(parent, index, opts)
    opts = opts or {}
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(opts.height or Z.row)
    local px = Glass.Pixel(row)

    local band = row:CreateTexture(nil, "BACKGROUND", nil, 0)
    band:SetAllPoints(row)
    Glass.Fill(band, "rowAlt")
    row.band = band

    if not opts.noLine then
        local line = row:CreateTexture(nil, "BORDER", nil, 0)
        Glass.Fill(line, "rowLine")
        line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT")
        line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT")
        line:SetHeight(Glass.Px(row, 2))
        row.line = line
    end

    row._px = px

    row.noBand = opts.noBand
    row.SetIndex, row.SetPicked, row.SetHover = RowIndex, RowPicked, RowHover
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", RowLeave)
    row:SetIndex(index or 1)
    row:SetPicked(false)
    return row
end

--- A column heading row, with a line cut into the glass under it.
function Glass.Heading(parent, opts)
    opts = opts or {}
    local heading = CreateFrame("Frame", nil, parent)
    heading:SetHeight(opts.height or Z.heading)
    local etch = Glass.Etch(heading)
    etch:SetPoint("BOTTOMLEFT", heading, "BOTTOMLEFT")
    etch:SetPoint("BOTTOMRIGHT", heading, "BOTTOMRIGHT")
    heading.line = etch
    return heading
end

--------------------------------------------------------------------------------
-- Boxes
--------------------------------------------------------------------------------

local function Focus(self, on)
    for _, line in ipairs(self.focusLine) do line:SetShown(on) end
end
local function FocusOn(self) Focus(self, true) end
local function FocusOff(self) Focus(self, false) end
local function LeaveBox(self) self:ClearFocus() end

--- A typing box, sunk into the glass (the new look, 2026-12-15): dark,
--- with no outline, a shade inside its top and a faint light along its
--- foot; a gold line along its foot while it has the keyboard.
--- opts: icon ("magnifier"), width, numeric, size (font), pad (the room
--- inside each end, Z.inputPad when not given).
function Glass.Input(parent, opts)
    opts = opts or {}
    local box = CreateFrame("EditBox", nil, parent)
    box:SetHeight(opts.height or Z.input)
    if opts.width then box:SetWidth(opts.width) end
    box:SetAutoFocus(false)
    box:EnableMouse(true)
    pcall(box.SetFont, box, Theme.FontPath(), opts.size or Z.fontButton, "")
    box:SetTextColor(Color("text"))
    Glass.Shade(box, "text")
    if opts.numeric then box:SetNumeric(true) end

    local well = box:CreateTexture(nil, "BACKGROUND", nil, 0)
    well:SetAllPoints(box)
    Glass.Fill(well, "input")
    box.well = well
    -- A shade inside the top, as if the box were pressed in.
    local shade = box:CreateTexture(nil, "BACKGROUND", nil, 2)
    shade:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    shade:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
    shade:SetHeight(S(9))
    Glass.Vertical(shade, "inputShade", "inputShade", nil, 0)
    local light = box:CreateTexture(nil, "BORDER", nil, 0)
    Glass.Fill(light, "inputLight")
    light:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT")
    light:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT")
    light:SetHeight(Glass.Px(box, 2))

    -- The gold line under it while typing: brightest in the middle.
    local focus = {}
    for i, half in ipairs({ "LEFT", "RIGHT" }) do
        local line = box:CreateTexture(nil, "BORDER", nil, 1)
        line:SetPoint("BOTTOM" .. half, box, "BOTTOM" .. half)
        line:SetPoint("TOP" .. (half == "LEFT" and "RIGHT" or "LEFT"), box, "BOTTOM", 0, Glass.Px(box, 3))
        if i == 1 then
            Glass.Horizontal(line, "inputFocusEnd", "inputFocus")
        else
            Glass.Horizontal(line, "inputFocus", "inputFocusEnd")
        end
        line:Hide()
        focus[i] = line
    end
    box.focusLine = focus

    local pad = opts.pad or Z.inputPad
    local left = pad
    if opts.icon then
        local icon = box:CreateTexture(nil, "ARTWORK")
        icon:SetSize(S(26), S(26))
        icon:SetPoint("LEFT", box, "LEFT", pad, 0)
        Glass.Art(icon, opts.icon, "label", 0.6)
        box.icon = icon
        left = pad + S(26) + S(12)
    end
    box:SetTextInsets(left, pad, 0, 0)

    box:HookScript("OnEditFocusGained", FocusOn)
    box:HookScript("OnEditFocusLost", FocusOff)
    box:SetScript("OnEscapePressed", LeaveBox)
    return box
end

--- A pane inside a window (the item's side of the Buy tab): no box drawn
--- round it, only a line cut into the glass down its left side.
function Glass.Pane(parent)
    local pane = CreateFrame("Frame", nil, parent)
    local etch = Glass.Etch(pane, true)
    etch:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    etch:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", 0, 0)
    pane.etch = etch
    return pane
end

--------------------------------------------------------------------------------
-- Gems and the emblem
--------------------------------------------------------------------------------

--- How much of the close gem's width its X is drawn.
Glass.CLOSE_MARK = 0.66

--- A round gem: "close" (red, with an X), "fold" (glass, with a bar) or
--- "lock" (glass, with an open padlock: the bar is unlocked now). The grey
--- gems' marks are the close X's white over the whole gem, one stroke the
--- X's weight with round ends (mark_fold, mark_lock_open, 2026-12-21), on a
--- smoky dark disc just under the gem. A client not restarted since that
--- art came draws the old dash and the gold padlock.
function Glass.Gem(parent, kind, onClick)
    local gem = CreateFrame("Button", nil, parent)
    gem:SetSize(Z.gem, Z.gem)
    local close = kind == "close"
    -- The body: a disc in the rim's color, with the light over it full a
    -- little above the middle and gone toward the rim.
    local fill = gem:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(gem)
    Glass.Art(fill, "disc", close and "closeRim" or "foldRim")
    if not close then
        -- The smoky disc a pixel wider than the gem, under all of it.
        local backing = gem:CreateTexture(nil, "BACKGROUND", nil, -1)
        local px = Glass.Px(gem, 1)
        backing:SetPoint("TOPLEFT", gem, "TOPLEFT", -px, px)
        backing:SetPoint("BOTTOMRIGHT", gem, "BOTTOMRIGHT", px, -px)
        Glass.Art(backing, "disc", "foldBacking")
        gem.backing = backing
    end
    local light = gem:CreateTexture(nil, "BACKGROUND", nil, 1)
    light:SetAllPoints(gem)
    Glass.Art(light, "gem_light", close and "closeLight" or "foldLight")
    local ring = gem:CreateTexture(nil, "BORDER")
    Glass.Art(ring, "ring", close and "closeEdge" or "foldEdge")
    if close then
        ring:SetAllPoints(gem)
    else
        -- A glass gem's ring lies outside it, two pixels wide, as the red
        -- gem's dark ring does: the ring's art twice, a pixel apart.
        local inner = gem:CreateTexture(nil, "BORDER")
        Glass.Art(inner, "ring", "foldEdge")
        for out, tex in pairs({ [2] = ring, [1] = inner }) do
            local px = Glass.Px(gem, out)
            tex:SetPoint("TOPLEFT", gem, "TOPLEFT", -px, px)
            tex:SetPoint("BOTTOMRIGHT", gem, "BOTTOMRIGHT", px, -px)
        end
        gem.innerRing = inner
    end
    -- A light inside the top, and round the red gem a thin dark ring, as
    -- the bevelled buttons beside it are lit from above.
    local shine = gem:CreateTexture(nil, "BORDER", nil, 1)
    shine:SetAllPoints(gem)
    Glass.Art(shine, "gem_shine", close and "closeShine" or "foldShine")
    gem.shine = shine
    if close then
        local outline = gem:CreateTexture(nil, "BACKGROUND", nil, -1)
        local out = Glass.Px(gem, 2)
        outline:SetPoint("TOPLEFT", gem, "TOPLEFT", -out, out)
        outline:SetPoint("BOTTOMRIGHT", gem, "BOTTOMRIGHT", out, -out)
        Glass.Art(outline, "disc", "closeOutline")
        gem.outline = outline
    end
    local mark = gem:CreateTexture(nil, "ARTWORK")
    local art = (kind == "lock" and "mark_lock_open") or (not close and "mark_fold") or nil
    -- The old gold padlock brightens under the mouse; the white marks stay
    -- white (gold means on).
    local goldLock = false
    if close then
        -- The X's art spans 46% of the gem when drawn at this size
        -- (tools/make_glass_art.py, CLOSE_MARK).
        mark:SetSize(Z.gem * Glass.CLOSE_MARK, Z.gem * Glass.CLOSE_MARK)
        Glass.Art(mark, "close_x", "gemMark")
        mark:SetPoint("CENTER", gem, "CENTER", 0, 0)
    elseif Glass.HasArt(art) then
        mark:SetAllPoints(gem)
        Glass.Art(mark, art, "gemMark")
    elseif kind == "lock" then
        goldLock = true
        mark:SetSize(Z.lockMark, Z.lockMark)
        Glass.Art(mark, "lock_open", "accent")
        mark:SetPoint("CENTER", gem, "CENTER", 0, 0)
    else
        -- Its top on a whole pixel: centred, three pixels would straddle two.
        mark:SetSize(Z.foldDash, Glass.Px(gem, 3))
        Glass.Fill(mark, "foldMark")
        mark:SetPoint("TOP", gem, "TOP", 0, -Glass.Px(gem, 19))
    end
    gem.fill, gem.light, gem.ring, gem.mark = fill, light, ring, mark
    gem:SetScript("OnEnter", function(self)
        self.ring:SetVertexColor(Color("accentHi"))
        if self.innerRing then self.innerRing:SetVertexColor(Color("accentHi")) end
        if goldLock then self.mark:SetVertexColor(Color("accentHi")) end
    end)
    gem:SetScript("OnLeave", function(self)
        self.ring:SetVertexColor(Color(kind == "close" and "closeEdge" or "foldEdge"))
        if self.innerRing then self.innerRing:SetVertexColor(Color("foldEdge")) end
        if goldLock then self.mark:SetVertexColor(Color("accent")) end
    end)
    if onClick then gem:SetScript("OnClick", onClick) end
    return gem
end

--- The Blackthornes emblem: a gold diamond with a B.
function Glass.Emblem(parent, size)
    size = size or Z.emblemCell
    local emblem = CreateFrame("Button", nil, parent)
    emblem:SetSize(size, size)
    -- A soft gold light round it, only under the mouse or while its menu
    -- is open.
    local glow = emblem:CreateTexture(nil, "BACKGROUND")
    glow:SetAllPoints(emblem)
    Glass.Art(glow, "emblem_glow", "accent", 0.35)
    glow:Hide()
    -- At rest: a crisp pale gold diamond on a dark fill, the B in gold.
    local fill = emblem:CreateTexture(nil, "BORDER")
    fill:SetAllPoints(emblem)
    Glass.Art(fill, "emblem_fill", "emblemFill")
    local ring = emblem:CreateTexture(nil, "ARTWORK")
    ring:SetAllPoints(emblem)
    Glass.VerticalOn(ring, "emblem_ring", "accentHi", "emblemRimLow")
    -- The B is our own art, bold as in the mockups (the game's font has no
    -- bold face).
    local letter = emblem:CreateTexture(nil, "OVERLAY")
    letter:SetAllPoints(emblem)
    Glass.Art(letter, "emblem_b", "accentHi")
    emblem.glow, emblem.fill, emblem.ring, emblem.letter = glow, fill, ring, letter

    --- Lit while its menu is open; the mouse lights it too.
    function emblem:SetLit(lit)
        self.lit = lit and true or false
        self.glow:SetShown(self.lit or self.over == true)
    end
    emblem:SetScript("OnEnter", function(self)
        self.over = true
        self.glow:Show()
    end)
    emblem:SetScript("OnLeave", function(self)
        self.over = false
        self.glow:SetShown(self.lit == true)
    end)
    return emblem
end

--------------------------------------------------------------------------------
-- Switches (Settings use switches, never check boxes)
--------------------------------------------------------------------------------

--- A row with its label on the left and a switch on the right (the new
--- look, 2026-12-15): a groove with a diamond knob, grey at the left when
--- off, gold at the right when on with the groove lit gold up to it.
--- control:SetOn(on) sets it quietly; a click flips it and calls
--- control.OnChange(on). control:IsOn() says where it stands.
function Glass.Switch(parent, label, opts)
    opts = opts or {}
    local control = CreateFrame("Button", nil, parent)
    control:SetHeight(opts.height or Z.switchRow)
    local text = Glass.Text(control, opts.size or Z.fontRow, "label")
    text:SetPoint("LEFT", control, "LEFT", 0, 0)
    text:SetPoint("RIGHT", control, "RIGHT", -(Z.switchWidth + Z.rowPad), 0)
    text:SetWordWrap(true)
    text:SetText(label)
    control.label = text

    local track = CreateFrame("Frame", nil, control)
    track:SetSize(Z.switchWidth, Z.switchHeight)
    track:SetPoint("RIGHT", control, "RIGHT", 0, 0)
    control.track = track

    local groove = track:CreateTexture(nil, "BACKGROUND", nil, 0)
    groove:SetPoint("LEFT", track, "LEFT", 0, 0)
    groove:SetPoint("RIGHT", track, "RIGHT", 0, 0)
    groove:SetHeight(Z.groove)
    Glass.Fill(groove, "groove")
    local shade = track:CreateTexture(nil, "BACKGROUND", nil, 1)
    shade:SetPoint("TOPLEFT", groove, "TOPLEFT")
    shade:SetPoint("TOPRIGHT", groove, "TOPRIGHT")
    shade:SetHeight(Glass.Px(track, 3))
    Glass.Vertical(shade, "grooveShade", "grooveShade", nil, 0)
    local lip = track:CreateTexture(nil, "BACKGROUND", nil, 1)
    lip:SetPoint("TOPLEFT", groove, "BOTTOMLEFT")
    lip:SetPoint("TOPRIGHT", groove, "BOTTOMRIGHT")
    lip:SetHeight(Glass.Pixel(track))
    Glass.Fill(lip, "grooveLight")
    control.groove = groove

    local knob = track:CreateTexture(nil, "ARTWORK")
    knob:SetSize(Z.switchKnob, Z.switchKnob)
    control.knob = knob

    local fill = track:CreateTexture(nil, "BORDER", nil, 0)
    fill:SetPoint("LEFT", track, "LEFT", 0, 0)
    fill:SetPoint("RIGHT", knob, "CENTER", 0, 0)
    fill:SetHeight(Z.grooveFill)
    Glass.Horizontal(fill, "switchFillFrom", "switchFillTo")
    control.fill = fill

    function control:SetOn(on)
        self.on = on and true or false
        knob:ClearAllPoints()
        knob:SetPoint("CENTER", track, "LEFT", self.on and Z.knobOn or Z.knobOff, 0)
        knob:SetTexture(MEDIA .. (self.on and "knob_on" or "knob_off"))
        fill:SetShown(self.on)
    end

    function control:IsOn() return self.on == true end

    control:SetScript("OnClick", function(self)
        self:SetOn(not self.on)
        if self.OnChange then pcall(self.OnChange, self.on) end
    end)
    control:SetScript("OnEnter", function() Glass.Fill(groove, "grooveLight", 0.2) end)
    control:SetScript("OnLeave", function() Glass.Fill(groove, "groove") end)
    control:SetOn(false)
    return control
end

--------------------------------------------------------------------------------
-- Money
--------------------------------------------------------------------------------

-- Coins inside words are our own, drawn as the mockups draw them: the
-- game's coin pictures came out small and muddy beside them in game.
local TEXT_COINS = {
    gold = MEDIA .. "coin_gold",
    silver = MEDIA .. "coin_silver",
    copper = MEDIA .. "coin_copper",
}

-- A coin in money words: as tall as the line, or `size` units tall, set
-- `offset` units right.
local function Coin(kind, offset, size)
    size = size and math.floor(size + 0.5) or 0
    offset = math.floor((offset or 0) + 0.5)
    return "|T" .. TEXT_COINS[kind] .. ":" .. size .. ":" .. size .. ":" .. offset .. ":0|t"
end

--- Our own coin picture for "gold", "silver" or "copper", the one money
--- words use, for a coin standing on its own (beside a price box).
function Glass.CoinArt(kind)
    return TEXT_COINS[kind]
end

local function Big(n)
    local fn = rawget(_G, "BreakUpLargeNumbers")
    if type(fn) == "function" then
        local ok, text = pcall(fn, n)
        if ok and type(text) == "string" then return text end
    end
    return tostring(n)
end
Glass.Big = Big

--- Copper as the game draws money: gold, silver and copper numbers each
--- beside its own coin. Copper is left off when there is gold and no
--- copper. nil for anything that is not a plain number. `coin` (optional):
--- { size = units, room = units } for coins smaller than the line, set off
--- the number (a large Total). `key` (optional): one Theme color for every
--- number ("bad" for more than the player has); the coins stay as they are.
function Glass.Coins(copper, coin, key)
    if type(copper) ~= "number" then return nil end
    local ok = pcall(function() return copper + 0 end)
    if not ok then return nil end
    local negative = copper < 0
    copper = math.floor(math.abs(copper) + 0.5)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    local parts = {}
    local size, room = coin and coin.size, coin and coin.room
    if gold > 0 then
        parts[#parts + 1] = Theme.Paint(key or "gold", Big(gold)) .. Coin("gold", room, size)
    end
    if gold > 0 or silver > 0 then
        parts[#parts + 1] = Theme.Paint(key or "silver", silver) .. Coin("silver", room, size)
    end
    if not (gold > 0 and rest == 0) then
        parts[#parts + 1] = Theme.Paint(key or "copper", rest) .. Coin("copper", room, size)
    end
    local text = table.concat(parts, " ")
    if negative then text = "-" .. text end
    return text
end

--- Copper for money in columns, as a list of prices lines up: the gold,
--- silver and copper words, each beside its coin, or nil where that coin
--- is 0 (nothing at all shows 0 copper). nil for no plain number. `key`: as
--- in Coins.
function Glass.CoinColumns(copper, key)
    if type(copper) ~= "number" then return nil end
    local ok = pcall(function() return copper + 0 end)
    if not ok then return nil end
    copper = math.floor(math.abs(copper) + 0.5)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    local function Part(kind, n) return Theme.Paint(key or kind, Big(n)) .. Coin(kind) end
    return gold > 0 and Part("gold", gold) or nil,
        silver > 0 and Part("silver", silver) or nil,
        (rest > 0 or copper == 0) and Part("copper", rest) or nil
end

--- Copper as whole gold beside its coin once there is a gold ("159g"),
--- else as Coins does. For the bar, where a long number crowds the rest.
--- `room` sets the coin that many units off the number, as the game's own
--- money words do (a whole number; 0 when not given).
function Glass.Gold(copper, room)
    if type(copper) ~= "number" then return nil end
    local ok, whole = pcall(function() return math.floor(math.abs(copper) / 10000) end)
    if not ok then return nil end
    if whole < 1 then return Glass.Coins(copper) end
    return (copper < 0 and "-" or "") .. Theme.Paint("gold", Big(whole)) .. Coin("gold", room)
end

local SYMBOLS = {
    { 10000, "GOLD_AMOUNT_SYMBOL", "g" },
    { 100, "SILVER_AMOUNT_SYMBOL", "s" },
    { 1, "COPPER_AMOUNT_SYMBOL", "c" },
}

--- Copper in its largest coin only, as plain words with the game's own
--- letter for it ("10g", "45s", "12c"), rounded down. nil for no number.
function Glass.Short(copper)
    if type(copper) ~= "number" then return nil end
    local ok, amount = pcall(function() return math.floor(math.abs(copper) + 0.5) end)
    if not ok then return nil end
    for _, s in ipairs(SYMBOLS) do
        if amount >= s[1] or s[1] == 1 then
            local letter = rawget(_G, s[2])
            if type(letter) ~= "string" or letter == "" then letter = s[3] end
            return Big(math.floor(amount / s[1])) .. letter
        end
    end
end
