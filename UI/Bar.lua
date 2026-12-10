--------------------------------------------------------------------------------
-- Bar: the glass bar along the top of the screen.
--
-- It runs from the widest free stretch's left end to its right end
-- (Logic/TopEdge.lua), with the emblem at its left and the readouts in
-- .strip. It fades out at its right end. When the game's frames leave no
-- room, it waits out of sight until the next fit.
--------------------------------------------------------------------------------

local _, ns = ...

local Bar = ns.NewModule("Bar")
local Theme, Glass, TopEdge = ns.Theme, ns.Glass, ns.TopEdge
local Z = Theme.sizes

-- The events that can move a game frame at the top edge.
local FIT_EVENTS = {
    "PLAYER_ENTERING_WORLD",
    "EDIT_MODE_LAYOUTS_UPDATED",
    "UI_SCALE_CHANGED",
    "DISPLAY_SIZE_CHANGED",
    -- A widget shown or gone at the top center (a zone event's bar).
    "UPDATE_UI_WIDGET",
    "UPDATE_ALL_UI_WIDGETS",
}

local function Parent()
    return rawget(_G, "UIParent")
end

--- The bar's glass pieces, each kept with how it is painted, so See-Through
--- can paint them again thinner (Glass.Piece). The gold edge, the XP line
--- and the readouts stay as they are.
Bar.glassPieces = {}

local function Piece(texture, paint)
    return Glass.Piece(Bar.glassPieces, texture, paint)
end

--- A shading piece: `top` to `bottom`, at their alphas (or the keys' own).
local function Shade(top, bottom, topAlpha, bottomAlpha)
    local C = Theme.colors
    topAlpha = topAlpha or C[top][4]
    bottomAlpha = bottomAlpha or C[bottom][4]
    return function(texture, k) Glass.Vertical(texture, top, bottom, topAlpha * k, bottomAlpha * k) end
end

--- The same on our fading texture: its own alpha falls to nothing at the
--- right end.
local function ShadeOn(file, top, bottom, topAlpha, bottomAlpha)
    local C = Theme.colors
    topAlpha = topAlpha or C[top][4]
    bottomAlpha = bottomAlpha or C[bottom][4]
    return function(texture, k) Glass.VerticalOn(texture, file, top, bottom, topAlpha * k, bottomAlpha * k) end
end

--- One slice of the bar's glass: the body gradient and the sheen over its top.
local function Slice(frame)
    local body = Piece(frame:CreateTexture(nil, "BACKGROUND", nil, 0), Shade("barTop", "barBottom"))
    local sheen = Piece(frame:CreateTexture(nil, "BACKGROUND", nil, 1), Shade("barSheen", "barSheen", nil, 0))
    sheen:SetHeight(Z.barSheen)
    return body, sheen
end

function Bar:Build()
    if self.frame then return self.frame end
    local frame = CreateFrame("Frame", "BlackthornesUIBar", Parent())
    frame:SetFrameStrata("MEDIUM")
    frame:SetHeight(Z.bar)
    frame:SetPoint("TOPLEFT", Parent(), "TOPLEFT", 0, 0)
    frame:SetWidth(Z.bar * 10)
    self.frame = frame

    -- The glass, full strength up to the fading end.
    local body, sheen = Slice(frame)
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -Z.barFade, 0)
    sheen:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    sheen:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    self.body, self.sheen = body, sheen

    -- The right end fades out in a straight line: the same glass on a
    -- texture whose alpha falls to nothing.
    local fade = Piece(frame:CreateTexture(nil, "BACKGROUND", nil, 0), ShadeOn("fade_right", "barTop", "barBottom"))
    fade:SetPoint("TOPLEFT", body, "TOPRIGHT", 0, 0)
    fade:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    local fadeSheen = Piece(frame:CreateTexture(nil, "BACKGROUND", nil, 1),
        ShadeOn("fade_right", "barSheen", "barSheen", nil, 0))
    fadeSheen:SetPoint("TOPLEFT", fade, "TOPLEFT", 0, 0)
    fadeSheen:SetPoint("TOPRIGHT", fade, "TOPRIGHT", 0, 0)
    fadeSheen:SetHeight(Z.barSheen)
    self.fade = { fade, fadeSheen }

    -- The gold line along the bottom: bright at the left, faint by the end.
    local px = Glass.Pixel(frame)
    local function EdgePiece(leftAlpha, rightAlpha)
        local tex = frame:CreateTexture(nil, "BORDER", nil, 2)
        tex:SetHeight(px)
        Glass.Horizontal(tex, "accent", "accent", leftAlpha, rightAlpha)
        return tex
    end
    local e1, e2, e3 = EdgePiece(0.9, 0.35), EdgePiece(0.35, 0.14), EdgePiece(0.14, 0)
    e1:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    e2:SetPoint("BOTTOMLEFT", e1, "BOTTOMRIGHT", 0, 0)
    e2:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
    e3:SetPoint("BOTTOMLEFT", body, "BOTTOMRIGHT", 0, 0)
    e3:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    self.edge = { e1, e2, e3 }
    local function FitEdge()
        local width = frame:GetWidth() or 0
        e1:SetWidth(math.max(px, width * 0.6))
    end
    frame:HookScript("OnSizeChanged", FitEdge)
    FitEdge()

    -- Light in the glass, so it reads as glass over a dark world too: a
    -- lit hairline along the top and the gold edge's light rising into the
    -- bottom, both brightest at the left and gone at the right end.
    local topLine = Piece(frame:CreateTexture(nil, "BORDER", nil, 1), ShadeOn("fade_right", "barTopLine", "barTopLine"))
    topLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    topLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    topLine:SetHeight(px)
    local glow = Piece(frame:CreateTexture(nil, "BACKGROUND", nil, 2), ShadeOn("fade_right", "barGlow", "barGlow", 0))
    glow:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    glow:SetHeight(Z.barGlow)
    -- A short soft shadow under the bar, so it sits above the world.
    local shadow = Piece(frame:CreateTexture(nil, "BACKGROUND", nil, -1),
        ShadeOn("fade_right", "barShadow", "barShadow", nil, 0))
    shadow:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
    shadow:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    shadow:SetHeight(Z.barShadow)
    self.topLine, self.glow, self.shadow = topLine, glow, shadow

    -- The emblem at the left end, the readouts' strip right of it.
    local emblem = Glass.Emblem(frame, Z.emblemCell)
    emblem:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    self.emblem = emblem
    local strip = CreateFrame("Frame", nil, frame)
    strip:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.emblemCell, 0)
    strip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -Z.barFade, 0)
    self.strip = strip

    -- See-Through, as the five addons' panels have it: the glass thins
    -- while the mouse is away from the emblem, the readouts, the gem and
    -- the emblem's menu. Its round gem sits just past the readouts, where
    -- the glass starts to fade out.
    self.see = Glass.SeeThrough({
        key = "bar",
        fade = function(k) Glass.FadePieces(Bar.glassPieces, k) end,
        over = function() return Bar:MouseOn() end,
        words = function() return Bar.strip end,
        changed = function()
            if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
        end,
    })
    self.see:Hook(emblem)
    local gem = Glass.SeeGem(frame, self.see)
    gem:SetPoint("LEFT", strip, "RIGHT", Z.seeGap, 0)
    self.seeGem = gem

    return frame
end

local function Over(frame)
    if type(frame) ~= "table" or type(frame.IsMouseOver) ~= "function" then return false end
    local okShown, shown = pcall(frame.IsVisible, frame)
    if okShown and not shown then return false end
    local ok, over = pcall(frame.IsMouseOver, frame)
    return ok and over == true
end

--- True while the mouse is on the emblem, a readout or the gem, or the
--- emblem's menu is open.
function Bar:MouseOn()
    if Over(self.emblem) or Over(self.seeGem) then return true end
    local menu = ns.Menu and ns.Menu.frame
    if menu and menu:IsShown() then return true end
    for _, widget in pairs(ns.Readouts and ns.Readouts.widgets or {}) do
        if Over(widget) then return true end
    end
    return false
end

--- Places the bar on the widest free stretch of the top edge.
function Bar:Fit()
    local frame = self.frame
    local parent = Parent()
    if not frame or not parent then return end
    local ok, width = pcall(parent.GetWidth, parent)
    if not ok or type(width) ~= "number" then return end
    local left, right = TopEdge.FreeStretch(width, TopEdge.Blockers(Z.bar + 4), TopEdge.GAP, TopEdge.MIN_WIDTH)
    self.room = left ~= nil
    if left and (left ~= self.left or right ~= self.right) then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", parent, "TOPLEFT", left, 0)
        frame:SetWidth(right - left)
        self.left, self.right = left, right
    end
    self:Apply()
end

function Bar:FitSoon()
    ns.Coalesce("fit", 0.2, function() Bar:Fit() end)
end

--- Shows the bar when Show the Bar is on and the top edge has room.
function Bar:Apply()
    local frame = self.frame
    if not frame then return end
    local db = ns.DB()
    local wanted = db and db.bar and db.bar.shown ~= false
    frame:SetShown(wanted and self.room and true or false)
end

function Bar:OnLogin()
    self:Build()
    self:Fit()
    self.see:Apply()
    for _, event in ipairs(FIT_EVENTS) do
        ns.RegisterEvent(event, function() Bar:FitSoon() end)
    end
    -- The buff frame grows as buffs come and go.
    ns.RegisterEvent("UNIT_AURA", function(_, unit)
        if unit == "player" then Bar:FitSoon() end
    end)
end
