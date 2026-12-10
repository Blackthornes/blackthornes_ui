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

--- One screen pixel in the region's own units, so a 1 pixel line stays one
--- pixel at any UI scale. 1 when the client can't say.
function Glass.Pixel(region)
    local ok, _, height = pcall(function() return GetPhysicalScreenSize() end)
    if not ok or type(height) ~= "number" or height <= 0 then return 1 end
    local scale
    if type(region) == "table" and type(region.GetEffectiveScale) == "function" then
        local done, value = pcall(region.GetEffectiveScale, region)
        if done then scale = value end
    end
    if type(scale) ~= "number" or scale <= 0 then
        local parent = rawget(_G, "UIParent")
        local done, value = pcall(function() return parent:GetEffectiveScale() end)
        scale = done and value or 1
    end
    if type(scale) ~= "number" or scale <= 0 then return 1 end
    return 768 / height / scale
end

local function Color(key)
    local color = type(key) == "table" and key or C[key]
    if type(color) ~= "table" then return 1, 1, 1, 1 end
    return color[1], color[2], color[3], color[4] or 1
end
Glass.Color = Color

local function MakeColor(key, alpha)
    local r, g, b, a = Color(key)
    local maker = rawget(_G, "CreateColor")
    local value = alpha or a
    if type(maker) == "function" then return maker(r, g, b, value) end
    return { r = r, g = g, b = b, a = value }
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

--- Our own art, tinted with a color key.
function Glass.Art(texture, name, key, alpha)
    texture:SetTexture(MEDIA .. name)
    local r, g, b, a = Color(key or "text")
    if key == nil then r, g, b, a = 1, 1, 1, 1 end
    texture:SetVertexColor(r, g, b, alpha or a)
    return texture
end

--- A font string in the game's font.
function Glass.Text(parent, size, colorKey, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    Theme.Font(fs, size or Z.font, colorKey or "text")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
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
    local parts = { frame = frame, corners = {}, edges = {}, radius = r }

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

    local function Fit()
        local height = (frame:GetHeight() or 0) - 2 * inset
        local midAt = parts.mid and (parts.midAt or 0.55) or 0
        local upperHeight = math.max(px, height * midAt - r)
        if not parts.mid then upperHeight = px end
        upper:SetHeight(upperHeight)
    end
    parts.Fit = Fit

    -- How much of the glass shows, 1 whole (See-Through paints it thinner).
    parts.fade = 1

    function parts:SetBody(top, bottom, topAlpha, bottomAlpha, mid, midAlpha, midAt)
        self.top, self.bottom, self.mid = top, bottom, mid
        self.topAlpha, self.bottomAlpha, self.midAlpha = topAlpha, bottomAlpha, midAlpha
        self.midAt = midAt
        local k = self.fade or 1
        local _, _, _, ta = Color(top)
        local _, _, _, ba = Color(bottom)
        ta, ba = (topAlpha or ta) * k, (bottomAlpha or ba) * k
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
        Glass.Fill(topStrip, top, ta)
        Glass.Fill(bottomStrip, bottom, ba)
        if mid then
            local _, _, _, ma = Color(mid)
            ma = (midAlpha or ma) * k
            Glass.Vertical(upper, top, mid, ta, ma)
            Glass.Vertical(lower, mid, bottom, ma, ba)
        else
            -- One gradient: the upper piece is a pixel of the top color.
            Glass.Fill(upper, top, ta)
            Glass.Vertical(lower, top, bottom, ta, ba)
        end
        Fit()
    end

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

    function parts:SetEdge(key, alpha)
        self.edgeKey, self.edgeAlpha = key, alpha
        local er, eg, eb, ea = Color(key)
        ea = (alpha or ea) * (self.fade or 1)
        for _, tex in ipairs(self.edges) do
            if tex._ring then
                tex:SetVertexColor(er, eg, eb, ea)
            else
                tex:SetColorTexture(er, eg, eb, ea)
            end
        end
    end

    --- Paints the body and edge again at `k` of their strength. The game
    --- ignores SetAlpha on the shaded body, so a fade is a new coat.
    function parts:SetFade(k)
        k = math.max(0, math.min(1, tonumber(k) or 1))
        self.fade = k
        if self.top then
            self:SetBody(self.top, self.bottom, self.topAlpha, self.bottomAlpha, self.mid, self.midAlpha, self.midAt)
        end
        if self.edgeKey then self:SetEdge(self.edgeKey, self.edgeAlpha) end
    end

    function parts:SetShown(shown)
        for _, tex in ipairs(self.corners) do tex:SetShown(shown) end
        for _, tex in ipairs(self.edges) do tex:SetShown(shown) end
        topStrip:SetShown(shown)
        bottomStrip:SetShown(shown)
        upper:SetShown(shown)
        lower:SetShown(shown)
    end

    parts:SetBody(opts.top or "bodyTop", opts.bottom or opts.top or "bodyBottom",
        opts.topAlpha, opts.bottomAlpha, opts.mid, opts.midAlpha, opts.midAt)
    if opts.edge ~= false then parts:SetEdge(opts.edge or "edge") end
    frame:HookScript("OnSizeChanged", Fit)
    return parts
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
--- widths across and four plus the drop tall.
function Glass.Halo(frame, key, sigma, drop, layer, sublevel)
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
                tex:SetTexture(MEDIA .. "shadow_corner")
                tex:SetPoint("TOPLEFT", frame, y[1] .. x[1], x[2], y[2])
                tex:SetPoint("BOTTOMRIGHT", frame, y[3] .. x[3], x[4], y[4])
                tex:SetTexCoord(U(x[5]), U(x[6]), U(y[5]), U(y[6]))
                tex:SetVertexColor(r, g, b, a)
                pieces[#pieces + 1] = tex
            end
        end
    end

    pieces.color, pieces.fade = { r, g, b, a }, 1
    function pieces:SetShown(shown)
        for _, tex in ipairs(self) do tex:SetShown(shown) end
    end
    local function Paint(self)
        local c = self.color
        for _, tex in ipairs(self) do tex:SetVertexColor(c[1], c[2], c[3], c[4] * self.fade) end
    end
    function pieces:SetColor(colorKey, alpha)
        local cr, cg, cb, ca = Color(colorKey)
        self.color = { cr, cg, cb, alpha or ca }
        Paint(self)
    end
    --- Its tint again at `k` of its strength.
    function pieces:SetFade(k)
        self.fade = math.max(0, math.min(1, tonumber(k) or 1))
        Paint(self)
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
-- Pieces that See-Through paints thinner
--------------------------------------------------------------------------------

--- Paints `texture` with paint(texture, k) at its full strength (k = 1),
--- and keeps it in `list` so Glass.FadePieces can paint it again thinner.
--- The game ignores SetAlpha on a shaded texture (one with SetGradient), so
--- glass is faded by painting it again, never by its alpha.
function Glass.Piece(list, texture, paint)
    list[#list + 1] = { texture, paint }
    paint(texture, 1)
    return texture
end

--- Every piece in `list` painted again at `k` of its strength.
function Glass.FadePieces(list, k)
    k = math.max(0, math.min(1, tonumber(k) or 1))
    for _, piece in ipairs(list or {}) do piece[2](piece[1], k) end
end

--------------------------------------------------------------------------------
-- Panels
--------------------------------------------------------------------------------

--- A glass panel. opts: big (the auction house: less see-through), radius,
--- squareTop (a drop-down hanging from the bar, with a gold line on top),
--- noShadow, name, strata.
--- The frame has .glass (its RoundRect parts), .sheen and .shadow, and
--- frame:SetGlassFade(k) paints all its glass at k of its strength.
function Glass.Panel(parent, opts)
    opts = opts or {}
    local frame = CreateFrame("Frame", opts.name, parent or rawget(_G, "UIParent"))
    if opts.strata then frame:SetFrameStrata(opts.strata) end
    local alpha = opts.big and C.bigAlpha or C.bodyAlpha
    local midAlpha = opts.big and C.bigMidAlpha or C.bodyMidAlpha
    frame.glass = Glass.RoundRect(frame, {
        radius = opts.radius or Z.radius,
        top = "bodyTop", mid = "bodyMid", bottom = "bodyBottom", midAt = 0.55,
        topAlpha = alpha, midAlpha = midAlpha, bottomAlpha = alpha,
        squareTop = opts.squareTop,
    })
    frame.bodyAlpha = alpha
    local pieces = {}
    local function Flat(key)
        local _, _, _, a = Color(key)
        return function(tex, k) Glass.Fill(tex, key, a * k) end
    end

    local px = Glass.Pixel(frame)
    -- A light line just inside the top edge, and a dark one inside the rest.
    local inner = frame:CreateTexture(nil, "BORDER", nil, 1)
    Glass.Piece(pieces, inner, Flat("edgeInner"))
    local innerInset = opts.squareTop and 0 or frame.glass.radius
    inner:SetPoint("TOPLEFT", frame, "TOPLEFT", innerInset, -px)
    inner:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -innerInset, -px)
    inner:SetHeight(px)
    frame.innerLine = inner
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local dark = frame:CreateTexture(nil, "BORDER", nil, 1)
        Glass.Piece(pieces, dark, Flat("edgeDark"))
        dark:SetPoint("TOP" .. side, frame, "TOP" .. side, side == "LEFT" and px or -px, -frame.glass.radius)
        dark:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, side == "LEFT" and px or -px, frame.glass.radius)
        dark:SetWidth(px)
    end
    local darkBottom = frame:CreateTexture(nil, "BORDER", nil, 1)
    Glass.Piece(pieces, darkBottom, Flat("edgeDark"))
    darkBottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", frame.glass.radius, px)
    darkBottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -frame.glass.radius, px)
    darkBottom:SetHeight(px)

    -- A drop-down hangs from the bar by a thin gold line, bright on the left.
    if opts.squareTop then
        local gold = frame:CreateTexture(nil, "BORDER", nil, 3)
        gold:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        gold:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
        gold:SetHeight(math.max(px, Z.pickedLine))
        Glass.Horizontal(gold, "accentHi", "accent", 1, 0.25)
        frame.goldTop = gold
    end

    -- The sheen: a little light at the top, fading to nothing.
    local sheen = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    sheen:SetPoint("TOPLEFT", frame, "TOPLEFT", px, -px)
    sheen:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -px, -px)
    sheen:SetHeight(Z.sheen)
    local sheenAlpha = C.sheen[4]
    Glass.Piece(pieces, sheen, function(tex, k) Glass.Vertical(tex, "sheen", "sheen", sheenAlpha * k, 0) end)
    frame.sheen = sheen
    frame:HookScript("OnSizeChanged", function(self)
        local height = self:GetHeight() or 0
        sheen:SetHeight(math.max(px, math.min(Z.sheen, height - 2 * px)))
    end)

    if not opts.noShadow then
        frame.shadow = Glass.Halo(frame, "shadow", Z.shadowReach / 2, Z.shadowDrop)
    end

    --- All the panel's own glass at `k` of its strength (See-Through); the
    --- gold line a drop-down hangs by stays.
    function frame:SetGlassFade(k)
        k = math.max(0, math.min(1, tonumber(k) or 1))
        self.glassFade = k
        self.glass:SetFade(k)
        Glass.FadePieces(pieces, k)
        if self.shadow then self.shadow:SetFade(k) end
    end
    return frame
end

--------------------------------------------------------------------------------
-- Buttons
--------------------------------------------------------------------------------

-- Bronze Plate in glass (the owner's pick for every button, 2026-12-04; and
-- 2026-12-10, never solid gold): a solid dark face with gold words, the main
-- one bronze. Under the mouse the edge lights gold and the words brighten,
-- and the main one's face lights a step. The same faces the five addons'
-- buttons wear while this addon is loaded (their UI/GlassLook.lua).
local BUTTON_STYLES = {
    plain = { top = "plateTop", bottom = "plateBottom", edge = "buttonEdge", text = "accent",
        litEdge = "accent", litText = "accentHi" },
    picked = { top = "pickedTop", bottom = "pickedBottom", edge = "pickedEdge", text = "text",
        litEdge = "accentHi", litText = "text" },
    main = { top = "bronzeTop", bottom = "bronzeBottom", edge = "bronzeEdge", text = "accentHi",
        litTop = "bronzeLitTop", litBottom = "bronzeLitBottom", litEdge = "accent", litText = "accentHi" },
}

--- A glass button. opts: main (the bronze one), width (else it fits its
--- words), height, size (font), onClick.
function Glass.Button(parent, label, opts)
    opts = opts or {}
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(opts.height or Z.button)
    button.glass = Glass.RoundRect(button, { radius = Z.radiusSmall, top = "plateTop", bottom = "plateBottom", edge = "buttonEdge" })

    local text = Glass.Text(button, opts.size or Z.fontButton, "accent")
    text:SetPoint("CENTER", button, "CENTER", 0, 0)
    text:SetJustifyH("CENTER")
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
    button.label = text
    button.fixedWidth = opts.width

    if opts.main then
        -- A faint light just inside the top edge; no glow round it.
        local shine = button:CreateTexture(nil, "BORDER", nil, 2)
        Glass.Fill(shine, "bronzeShine")
        shine:SetPoint("TOPLEFT", button, "TOPLEFT", Z.radiusSmall, -Glass.Pixel(button))
        shine:SetPoint("TOPRIGHT", button, "TOPRIGHT", -Z.radiusSmall, -Glass.Pixel(button))
        shine:SetHeight(Glass.Pixel(button))
        button.shine = shine
    end

    --- Paints the button in `style` ("plain", "picked" or "main"), lit while
    --- the mouse is on it.
    function button:SetStyle(style, lit)
        self.style = style
        local enabled = self:IsEnabled() and true or false
        local on = lit and enabled or false
        self.lit = lit and true or false
        local look = BUTTON_STYLES[style] or BUTTON_STYLES.plain
        self.glass:SetBody(on and look.litTop or look.top, on and look.litBottom or look.bottom)
        self.glass:SetEdge(on and look.litEdge or look.edge)
        self.label:SetTextColor(Color(enabled and (on and look.litText or look.text) or "disabled"))
    end

    function button:SetLabel(words)
        self.label:SetText(words or "")
        if not self.fixedWidth then
            local width = (self.label:GetStringWidth() or 0) + 2 * Z.buttonPad
            self:SetWidth(math.max(width, Z.button))
        else
            self:SetWidth(self.fixedWidth)
        end
    end

    function button:SetPicked(picked)
        if self.style == "main" then return end
        self:SetStyle(picked and "picked" or "plain", self.lit)
    end

    button:SetScript("OnEnter", function(self) self:SetStyle(self.style, true) end)
    button:SetScript("OnLeave", function(self) self:SetStyle(self.style, false) end)
    button:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() then self.label:SetPoint("CENTER", self, "CENTER", 0, -Glass.Pixel(self)) end
    end)
    button:SetScript("OnMouseUp", function(self)
        self.label:SetPoint("CENTER", self, "CENTER", 0, 0)
    end)
    button:HookScript("OnDisable", function(self) self:SetStyle(self.style, self.lit) end)
    button:HookScript("OnEnable", function(self) self:SetStyle(self.style, self.lit) end)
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

--- A list row. Every other row is a touch lighter; the row under the mouse
--- lights with a gold edge (no animation); a picked row has a gold tint
--- fading right and a bright gold left edge.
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
        row.line = Glass.Line(row, "BOTTOM", "rowLine", "BORDER")
    end

    local picked = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    picked:SetAllPoints(row)
    Glass.Horizontal(picked, "rowPickedFrom", "rowPickedTo")
    picked:Hide()
    local pickedEdge = row:CreateTexture(nil, "BORDER", nil, 2)
    Glass.Fill(pickedEdge, "accentHi")
    pickedEdge:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    pickedEdge:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    pickedEdge:SetWidth(Z.pickedEdge)
    pickedEdge:Hide()
    row.picked, row.pickedEdge = picked, pickedEdge

    local hover = row:CreateTexture(nil, "BACKGROUND", nil, 2)
    hover:SetAllPoints(row)
    Glass.Fill(hover, "rowHover")
    hover:Hide()
    row.hover = { hover }
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local edge = Glass.Line(row, side, "rowHoverEdge", "BORDER", 0, 3)
        edge:Hide()
        row.hover[#row.hover + 1] = edge
    end
    row._px = px

    function row:SetIndex(i)
        self.index = i
        self.band:SetShown(not opts.noBand and i and i % 2 == 0)
    end

    function row:SetPicked(on)
        self.isPicked = on and true or false
        self.picked:SetShown(self.isPicked)
        self.pickedEdge:SetShown(self.isPicked)
    end

    function row:SetHover(on)
        for _, tex in ipairs(self.hover) do tex:SetShown(on and not self.isPicked) end
    end

    row:SetScript("OnEnter", function(self) self:SetHover(true) end)
    row:SetScript("OnLeave", function(self) self:SetHover(false) end)
    row:SetIndex(index or 1)
    row:SetPicked(false)
    return row
end

--- A column heading row: bright gold words and a gold line under it.
function Glass.Heading(parent, opts)
    opts = opts or {}
    local heading = CreateFrame("Frame", nil, parent)
    heading:SetHeight(opts.height or Z.heading)
    heading.line = Glass.Line(heading, "BOTTOM", "headingLine", "BORDER")
    return heading
end

--------------------------------------------------------------------------------
-- Boxes
--------------------------------------------------------------------------------

--- A typing box: dark, with a gold edge while it has the keyboard.
--- opts: icon ("magnifier"), width, numeric, size (font).
function Glass.Input(parent, opts)
    opts = opts or {}
    local box = CreateFrame("EditBox", nil, parent)
    box:SetHeight(opts.height or Z.input)
    if opts.width then box:SetWidth(opts.width) end
    box:SetAutoFocus(false)
    box:EnableMouse(true)
    pcall(box.SetFont, box, Theme.FontPath(), opts.size or Z.fontButton, "")
    box:SetTextColor(Color("text"))
    if opts.numeric then box:SetNumeric(true) end

    -- The outer ring shows only while typing.
    local ring = CreateFrame("Frame", nil, box)
    ring:SetPoint("TOPLEFT", box, "TOPLEFT", -S(3), S(3))
    ring:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", S(3), -S(3))
    ring:SetFrameLevel(math.max(0, (box:GetFrameLevel() or 1) - 1))
    ring.glass = Glass.RoundRect(ring, { radius = Z.radiusSmall + S(3), top = "inputRing", bottom = "inputRing", edge = false })
    ring:Hide()
    box.ring = ring

    box.glass = Glass.RoundRect(box, { radius = Z.radiusSmall, top = "input", bottom = "input", edge = "inputEdge" })
    -- A shade inside the top, as if the box were pressed in.
    local shade = box:CreateTexture(nil, "BACKGROUND", nil, 2)
    shade:SetPoint("TOPLEFT", box, "TOPLEFT", Z.radiusSmall, -Glass.Pixel(box))
    shade:SetPoint("TOPRIGHT", box, "TOPRIGHT", -Z.radiusSmall, -Glass.Pixel(box))
    shade:SetHeight(S(8))
    Glass.Vertical(shade, "inputShade", "inputShade", nil, 0)

    local left = Z.inputPad
    if opts.icon then
        local icon = box:CreateTexture(nil, "ARTWORK")
        icon:SetSize(S(26), S(26))
        icon:SetPoint("LEFT", box, "LEFT", Z.inputPad, 0)
        Glass.Art(icon, opts.icon, "label")
        box.icon = icon
        left = Z.inputPad + S(26) + S(12)
    end
    box:SetTextInsets(left, Z.inputPad, 0, 0)

    local function Focus(self, on)
        self.glass:SetEdge(on and "inputFocus" or "inputEdge")
        self.ring:SetShown(on)
    end
    box:HookScript("OnEditFocusGained", function(self) Focus(self, true) end)
    box:HookScript("OnEditFocusLost", function(self) Focus(self, false) end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

--- A quiet pane inside a window (the item's side of the Buy tab).
function Glass.Pane(parent)
    local pane = CreateFrame("Frame", nil, parent)
    pane.glass = Glass.RoundRect(pane, { radius = S(8), top = "pane", bottom = "pane", edge = "paneEdge" })
    return pane
end

--------------------------------------------------------------------------------
-- Gems and the emblem
--------------------------------------------------------------------------------

--- How much of the close gem's width its X is drawn.
Glass.CLOSE_MARK = 0.66

--- A round gem: "close" (red, with an X), "fold" (glass, with a dash) or
--- "see" (glass, with a ring half filled in gold: See-Through, as the five
--- addons' round button). gem:SetLit(on) brightens a "see" gem's gold.
function Glass.Gem(parent, kind, onClick)
    local gem = CreateFrame("Button", nil, parent)
    gem:SetSize(Z.gem, Z.gem)
    local fill = gem:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(gem)
    local ring = gem:CreateTexture(nil, "BORDER")
    ring:SetAllPoints(gem)
    Glass.Art(ring, "ring", kind == "close" and "closeEdge" or "foldEdge")
    local mark = gem:CreateTexture(nil, "ARTWORK")
    if kind == "close" then
        Glass.Art(fill, "disc", "closeFill")
        -- The X's art spans 46% of the gem when drawn at this size
        -- (tools/make_glass_art.py, CLOSE_MARK).
        mark:SetSize(Z.gem * Glass.CLOSE_MARK, Z.gem * Glass.CLOSE_MARK)
        Glass.Art(mark, "close_x", "gemMark")
    elseif kind == "see" then
        Glass.Art(fill, "disc", "foldFill")
        local size = Z.seeMark
        mark:SetSize(size, size)
        Glass.Art(mark, "ring", "foldMark")
        local half = gem:CreateTexture(nil, "ARTWORK", nil, 1)
        half:SetSize(size / 2, size)
        half:SetPoint("RIGHT", gem, "CENTER", 0, 0)
        half:SetTexture(MEDIA .. "disc")
        half:SetTexCoord(0, 0.5, 0, 1)
        gem.half = half
        function gem:SetLit(on)
            self.lit = on and true or false
            Glass.Art(self.half, "disc", on and "accentHi" or "seeOff")
            self.half:SetTexCoord(0, 0.5, 0, 1)
        end
        gem:SetLit(false)
    else
        Glass.Art(fill, "disc", "foldFill")
        mark:SetSize(S(12), math.max(Glass.Pixel(gem) * 2, S(2)))
        Glass.Fill(mark, "foldMark")
    end
    mark:SetPoint("CENTER", gem, "CENTER", 0, 0)
    gem.fill, gem.ring, gem.mark = fill, ring, mark
    gem:SetScript("OnEnter", function(self) self.ring:SetVertexColor(Color("accentHi")) end)
    gem:SetScript("OnLeave", function(self)
        self.ring:SetVertexColor(Color(kind == "close" and "closeEdge" or "foldEdge"))
    end)
    if onClick then gem:SetScript("OnClick", onClick) end
    return gem
end

--- The Blackthornes emblem: a gold diamond with a B.
function Glass.Emblem(parent, size)
    size = size or Z.emblemCell
    local emblem = CreateFrame("Button", nil, parent)
    emblem:SetSize(size, size)
    local glow = emblem:CreateTexture(nil, "BACKGROUND")
    glow:SetAllPoints(emblem)
    Glass.Art(glow, "emblem_glow", "accent", 0.35)
    local fill = emblem:CreateTexture(nil, "BORDER")
    fill:SetAllPoints(emblem)
    fill:SetTexture(MEDIA .. "emblem_fill")
    local ok = pcall(fill.SetGradient, fill, "VERTICAL", MakeColor("bodyBottom", 0.4), MakeColor("accent", 0.25))
    if not ok then fill:SetVertexColor(0, 0, 0, 0.4) end
    local ring = emblem:CreateTexture(nil, "ARTWORK")
    ring:SetAllPoints(emblem)
    Glass.Art(ring, "emblem_ring", "accent")
    -- The B is our own art, bold as in the mockups (the game's font has no
    -- bold face).
    local letter = emblem:CreateTexture(nil, "OVERLAY")
    letter:SetAllPoints(emblem)
    Glass.Art(letter, "emblem_b", "accentHi")
    emblem.glow, emblem.fill, emblem.ring, emblem.letter = glow, fill, ring, letter
    emblem:SetScript("OnEnter", function(self) self.ring:SetVertexColor(Color("accentHi")) end)
    emblem:SetScript("OnLeave", function(self) self.ring:SetVertexColor(Color("accent")) end)
    return emblem
end

--------------------------------------------------------------------------------
-- Switches (Settings use switches, never check boxes)
--------------------------------------------------------------------------------

--- A row with its label on the left and a round-ended switch on the right.
--- control:SetOn(on) sets it quietly; a click flips it and calls
--- control.OnChange(on). control:IsOn() says where it stands.
function Glass.Switch(parent, label, opts)
    opts = opts or {}
    local control = CreateFrame("Button", nil, parent)
    control:SetHeight(opts.height or Z.switchRow)
    local text = Glass.Text(control, opts.size or Z.fontRow, "text")
    text:SetPoint("LEFT", control, "LEFT", 0, 0)
    text:SetPoint("RIGHT", control, "RIGHT", -(Z.switchWidth + Z.rowPad), 0)
    text:SetWordWrap(true)
    text:SetText(label)
    control.label = text

    local track = CreateFrame("Frame", nil, control)
    track:SetSize(Z.switchWidth, Z.switchHeight)
    track:SetPoint("RIGHT", control, "RIGHT", 0, 0)
    track.glass = Glass.RoundRect(track, { radius = Z.switchHeight / 2, top = "input", bottom = "input" })
    control.track = track

    local knob = track:CreateTexture(nil, "ARTWORK")
    knob:SetSize(Z.switchKnob, Z.switchKnob)
    knob:SetTexture(MEDIA .. "disc")
    control.knob = knob
    local inset = (Z.switchHeight - Z.switchKnob) / 2

    function control:SetOn(on)
        self.on = on and true or false
        knob:ClearAllPoints()
        if self.on then
            track.glass:SetBody("bronzeTop", "bronzeBottom")
            track.glass:SetEdge("accent")
            knob:SetPoint("RIGHT", track, "RIGHT", -inset, 0)
            knob:SetVertexColor(Color("accentHi"))
        else
            track.glass:SetBody("input", "input")
            track.glass:SetEdge("inputEdge")
            knob:SetPoint("LEFT", track, "LEFT", inset, 0)
            knob:SetVertexColor(Color("muted"))
        end
    end

    function control:IsOn() return self.on == true end

    control:SetScript("OnClick", function(self)
        self:SetOn(not self.on)
        if self.OnChange then pcall(self.OnChange, self.on) end
    end)
    control:SetScript("OnEnter", function() track.glass:SetEdge("accentHi") end)
    control:SetScript("OnLeave", function(self) self:SetOn(self.on) end)
    control:SetOn(false)
    return control
end

--------------------------------------------------------------------------------
-- Money
--------------------------------------------------------------------------------

local COIN_ICONS = {
    gold = "Interface\\MoneyFrame\\UI-GoldIcon",
    silver = "Interface\\MoneyFrame\\UI-SilverIcon",
    copper = "Interface\\MoneyFrame\\UI-CopperIcon",
}

--- The game's own coin picture for "gold", "silver" or "copper".
function Glass.CoinTexture(kind)
    return COIN_ICONS[kind]
end

-- Coins inside words are our own, drawn as the mockups draw them: the
-- game's coin pictures came out small and muddy beside them in game.
local TEXT_COINS = {
    gold = MEDIA .. "coin_gold",
    silver = MEDIA .. "coin_silver",
    copper = MEDIA .. "coin_copper",
}

local function Coin(kind)
    return "|T" .. TEXT_COINS[kind] .. ":0:0:0:0|t"
end

local function Big(n)
    local fn = rawget(_G, "BreakUpLargeNumbers")
    if type(fn) == "function" then
        local ok, text = pcall(fn, n)
        if ok and type(text) == "string" then return text end
    end
    return tostring(n)
end

--- Copper as the game draws money: gold, silver and copper numbers each
--- beside its own coin. Copper is left off when there is gold and no
--- copper. nil for anything that is not a plain number.
function Glass.Coins(copper)
    if type(copper) ~= "number" then return nil end
    local ok = pcall(function() return copper + 0 end)
    if not ok then return nil end
    local negative = copper < 0
    copper = math.floor(math.abs(copper) + 0.5)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = Theme.Paint("gold", Big(gold)) .. Coin("gold")
    end
    if gold > 0 or silver > 0 then
        parts[#parts + 1] = Theme.Paint("silver", silver) .. Coin("silver")
    end
    if not (gold > 0 and rest == 0) then
        parts[#parts + 1] = Theme.Paint("copper", rest) .. Coin("copper")
    end
    local text = table.concat(parts, " ")
    if negative then text = "-" .. text end
    return text
end

--- Copper as whole gold beside its coin once there is a gold ("159g"),
--- else as Coins does. For the bar, where a long number crowds the rest.
function Glass.Gold(copper)
    if type(copper) ~= "number" then return nil end
    local ok, whole = pcall(function() return math.floor(math.abs(copper) / 10000) end)
    if not ok then return nil end
    if whole < 1 then return Glass.Coins(copper) end
    return (copper < 0 and "-" or "") .. Theme.Paint("gold", Big(whole)) .. Coin("gold")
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

--------------------------------------------------------------------------------
-- See-Through (the owner, 2026-12-10: as the five addons' panels have it)
--
-- A panel's glass thins so the world shows through: Some, More or Most keep
-- half, 30% or 15% of it (db.seeThrough[key]; 0 is Off, the default). Its
-- words get a black shadow and a thin outline so they still read. The glass
-- comes back while the mouse is on the panel. The panel paints its pieces
-- again to thin them (Glass.Piece), since the game ignores SetAlpha on
-- shaded textures.
--
-- Nothing polls: the panel's own frames say when the mouse comes and goes,
-- and a leave looks again a moment later, so crossing a gap never flickers.
-- No animation: the glass changes at once, as a hover does.
--------------------------------------------------------------------------------

--- How much of the glass stays, by level: Some, More, Most.
Glass.SEE_THROUGH = { 0.5, 0.3, 0.15 }
--- How long after the mouse leaves the panel looks again, in seconds.
Glass.SEE_THROUGH_WAIT = 0.25
--- The round gem's level until the player picks one: More.
Glass.SEE_THROUGH_LAST = 2

--- The levels' names as a player reads them, from 0 (Off).
function Glass.SeeThroughNames()
    local L = ns.L
    return { [0] = L["Off"], L["Some"], L["More"], L["Most"] }
end

-- Each word's own look before the shadow and outline went on.
local wordsBefore = setmetatable({}, { __mode = "k" })

local function IsWords(region)
    if type(region) ~= "table" or type(region.GetObjectType) ~= "function" then return false end
    local ok, kind = pcall(region.GetObjectType, region)
    return ok and kind == "FontString"
end

local function WordLook(fs, on)
    local okFont, path, size, flags = pcall(fs.GetFont, fs)
    if not okFont then path, size, flags = nil, nil, nil end
    if on then
        if not wordsBefore[fs] then
            local okColor, r, g, b, a = pcall(fs.GetShadowColor, fs)
            local okOffset, x, y = pcall(fs.GetShadowOffset, fs)
            wordsBefore[fs] = {
                flags = flags or "",
                color = okColor and { tonumber(r) or 0, tonumber(g) or 0, tonumber(b) or 0, tonumber(a) or 0 }
                    or { 0, 0, 0, 0 },
                offset = okOffset and { tonumber(x) or 0, tonumber(y) or 0 } or { 0, 0 },
            }
        end
        -- Again on every pass: a word set to a new font since then lost it.
        local now = tostring(flags or "")
        if path and size and not now:find("OUTLINE") then
            pcall(fs.SetFont, fs, path, size, now == "" and "OUTLINE" or (now .. ",OUTLINE"))
        end
        pcall(fs.SetShadowColor, fs, 0, 0, 0, 1)
        pcall(fs.SetShadowOffset, fs, 1, -1)
        return
    end
    local was = wordsBefore[fs]
    if not was then return end
    wordsBefore[fs] = nil
    if path and size then pcall(fs.SetFont, fs, path, size, was.flags) end
    pcall(fs.SetShadowColor, fs, unpack(was.color))
    pcall(fs.SetShadowOffset, fs, was.offset[1], was.offset[2])
end

--- A black shadow and a thin outline on every word on `frame` and in the
--- frames inside it while `on`; their own look again when not.
function Glass.WordsOverWorld(frame, on)
    if type(frame) ~= "table" then return end
    if IsWords(frame) then
        WordLook(frame, on)
        return
    end
    if type(frame.GetRegions) == "function" then
        local regions = { pcall(frame.GetRegions, frame) }
        for i = 2, #regions do
            if IsWords(regions[i]) then WordLook(regions[i], on) end
        end
    end
    if type(frame.GetChildren) == "function" then
        local children = { pcall(frame.GetChildren, frame) }
        for i = 2, #children do Glass.WordsOverWorld(children[i], on) end
    end
end

local Unit = {}
Unit.__index = Unit

--- A panel that can be see-through. def = {
---   key     its place in db.seeThrough and db.seeThroughLast ("bar"),
---   fade    function(k): paints its glass at k of its strength,
---   over    function() -> true while the mouse is on it,
---   words   function() -> the frame whose words get the shadow,
---   changed function(level): after its level changed (optional),
--- }
--- Hook(frame) for each frame of the panel that takes the mouse.
function Glass.SeeThrough(def)
    return setmetatable({
        def = def, key = def.key, strength = 1, wordsOn = false,
        hooked = setmetatable({}, { __mode = "k" }),
    }, Unit)
end

local function Saved(field)
    local db = ns.DB()
    if type(db[field]) ~= "table" then db[field] = {} end
    return db[field]
end

--- Its level: 0 (Off) to #Glass.SEE_THROUGH.
function Unit:Level()
    local level = tonumber(Saved("seeThrough")[self.key])
    if not level or not Glass.SEE_THROUGH[level] then return 0 end
    return level
end

function Unit:On()
    return self:Level() > 0
end

function Unit:Over()
    local ok, over = pcall(self.def.over)
    return ok and over == true
end

--- Paints the panel as its level and the mouse say; nothing when nothing
--- changed.
function Unit:Apply()
    local level = self:Level()
    local thin = level > 0 and not self:Over()
    local strength = thin and Glass.SEE_THROUGH[level] or 1
    if strength ~= self.strength then
        self.strength = strength
        local ok, err = pcall(self.def.fade, strength)
        if not ok then ns.Debug("see-through:", tostring(err)) end
    end
    if thin ~= self.wordsOn then
        self.wordsOn = thin
        local ok, root = pcall(self.def.words)
        if ok and root then Glass.WordsOverWorld(root, thin) end
    end
end

--- The mouse came onto the panel (`entered`) or left a piece of it. A
--- leave looks again a moment later: the mouse may only be crossing.
function Unit:Touch(entered)
    if self:Level() == 0 and self.strength == 1 and not self.wordsOn then return end
    if entered then
        self:Apply()
        return
    end
    local unit = self
    ns.Coalesce("seeThrough:" .. self.key, Glass.SEE_THROUGH_WAIT, function() unit:Apply() end)
end

--- Tells the panel when the mouse comes onto `frame` or leaves it.
function Unit:Hook(frame)
    if type(frame) ~= "table" or self.hooked[frame] or type(frame.HookScript) ~= "function" then return end
    self.hooked[frame] = true
    local unit = self
    frame:HookScript("OnEnter", function() unit:Touch(true) end)
    frame:HookScript("OnLeave", function() unit:Touch(false) end)
    if self.wordsOn then Glass.WordsOverWorld(frame, true) end
end

--- Hooks `root` and every frame inside it that takes the mouse.
function Unit:HookAll(root)
    if type(root) ~= "table" then return end
    local ok, mouse = pcall(root.IsMouseEnabled, root)
    if ok and mouse then self:Hook(root) end
    if type(root.GetChildren) == "function" then
        local children = { pcall(root.GetChildren, root) }
        for i = 2, #children do self:HookAll(children[i]) end
    end
end

--- Sets its level, 0 (Off) to #Glass.SEE_THROUGH. False for one it lacks.
function Unit:SetLevel(level)
    level = tonumber(level)
    if not level or (level ~= 0 and not Glass.SEE_THROUGH[level]) then return false end
    Saved("seeThrough")[self.key] = level
    self:Apply()
    if self.gem then pcall(self.gem.SetLit, self.gem, level > 0) end
    if self.def.changed then pcall(self.def.changed, level) end
    return true
end

--- The round gem: Off, or back to the last level picked (More until one is).
function Unit:Flip()
    local level = self:Level()
    if level > 0 then
        Saved("seeThroughLast")[self.key] = level
        return self:SetLevel(0)
    end
    local last = tonumber(Saved("seeThroughLast")[self.key])
    if not (last and Glass.SEE_THROUGH[last]) then last = Glass.SEE_THROUGH_LAST end
    return self:SetLevel(last)
end

--- The gem's hover: "See-Through: More".
function Unit:ShowTip(owner, anchor)
    local tip = rawget(_G, "GameTooltip")
    if not tip then return end
    local names = Glass.SeeThroughNames()
    tip:SetOwner(owner, anchor or "ANCHOR_BOTTOM")
    tip:SetText(ns.L["See-Through:"] .. " " .. (names[self:Level()] or names[0]), Color("accentHi"))
    tip:Show()
end

--- A See-Through gem for `unit` on `parent`: a click flips it, the hover
--- names its level, and it lights while on.
function Glass.SeeGem(parent, unit, anchor)
    local gem = Glass.Gem(parent, "see", function() unit:Flip() end)
    gem:HookScript("OnEnter", function(self) unit:ShowTip(self, anchor) end)
    gem:HookScript("OnLeave", function(self)
        local tip = rawget(_G, "GameTooltip")
        if tip and tip:IsOwned(self) then tip:Hide() end
    end)
    gem:HookScript("OnClick", function(self)
        local tip = rawget(_G, "GameTooltip")
        if tip and tip:IsOwned(self) then unit:ShowTip(self, anchor) end
    end)
    gem:SetLit(unit:On())
    unit.gem = gem
    unit:Hook(gem)
    return gem
end
