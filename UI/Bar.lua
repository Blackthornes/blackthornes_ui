--------------------------------------------------------------------------------
-- Bar: the glass bar along the top of the screen.
--
-- It runs from the widest free stretch's left end to its right end
-- (Logic/TopEdge.lua), with the emblem at its left and the readouts in
-- .strip. It fades out at its right end. When the game's frames leave no
-- room, it waits out of sight until the next fit.
--
-- Unlock Bar (the owner, 2026-12-14, from a player who wanted the bar on a
-- second screen). Off to start. With "Unlock Bar:" on (db.bar.unlocked) a
-- thin gold line runs round the bar, a lock gem sits at its right end and a
-- grip on its right edge: drag the bar anywhere, drag the grip to make it
-- longer or shorter, click the lock (or the switch) to lock it. Where it
-- was left is kept as db.bar.spot ({ point, relativePoint, x, y } on
-- UIParent) and its length as db.bar.width; with no spot it fits along the
-- top as above. "Bar Location: Set Default" clears both. Never rename these
-- keys. While unlocked the numbers take no clicks, so a drag never opens a
-- window.
--
-- The five addons' glass look keeps their windows below the bar only while
-- the bar's top is at the screen's top, and hears the bar's SetPoint, so
-- they follow it each time it moves (their UI/GlassLook.lua, FILE_VERSION 9).
--------------------------------------------------------------------------------

local _, ns = ...

local Bar = ns.NewModule("Bar")
local L = ns.L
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
    -- The target frame comes and goes with a target (TopEdge.FRAMES).
    "PLAYER_TARGET_CHANGED",
}

-- The events that change the screen's size: a bar left at a spot is put
-- there again, so it still fits on the screen.
local SCREEN_EVENTS = {
    PLAYER_ENTERING_WORLD = true,
    UI_SCALE_CHANGED = true,
    DISPLAY_SIZE_CHANGED = true,
}

-- Shorter than this, the bar can't be made (as the narrowest stretch of the
-- top edge it waits for).
Bar.MIN_WIDTH = TopEdge.MIN_WIDTH

local function Parent()
    return rawget(_G, "UIParent")
end

-- A piece of the bar that fades out at the right end: `paint(texture)`
-- colors the full-strength part; the part over the last barFade is the
-- same paint on the fading texture. Returns both.
local function Piece(frame, layer, sublevel, paint, fadePaint)
    local full = frame:CreateTexture(nil, layer, nil, sublevel)
    paint(full)
    local fade = frame:CreateTexture(nil, layer, nil, sublevel)
    fadePaint(fade)
    full:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    full:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.barFade, 0)
    fade:SetPoint("TOPLEFT", full, "TOPRIGHT", 0, 0)
    fade:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    return full, fade
end

-- The grain over the glass, one texel to a screen pixel, in two pieces: the
-- body at full strength and the fading end, its alpha falling to nothing.
-- The tiling runs on across the two, so they meet without a seam.
local function Grain(frame)
    local MEDIA = Theme.MEDIA
    local r, g, b, a = Glass.Color("grain")
    local body = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    local fade = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    for _, tex in ipairs({ body, fade }) do
        tex:SetTexture(MEDIA .. "grain", "REPEAT", "REPEAT")
        tex:SetVertexColor(r, g, b, a)
    end
    local maker = rawget(_G, "CreateColor")
    if type(maker) == "function" then
        pcall(fade.SetGradient, fade, "HORIZONTAL", maker(r, g, b, a), maker(r, g, b, 0))
    end
    local function Layout()
        local px = Glass.Pixel(frame)
        local unit = px * 128
        local width = math.max(0, (frame:GetWidth() or 0) - Z.barFade)
        local height = Z.barBody
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        body:SetSize(math.max(0.01, width), height)
        body:SetTexCoord(0, width / unit, 0, height / unit)
        fade:ClearAllPoints()
        fade:SetPoint("TOPLEFT", frame, "TOPLEFT", width, 0)
        fade:SetSize(Z.barFade, height)
        fade:SetTexCoord(width / unit, (width + Z.barFade) / unit, 0, height / unit)
    end
    frame:HookScript("OnSizeChanged", Layout)
    Layout()
    return { body, fade }
end

function Bar:Build()
    if self.frame then return self.frame end
    local frame = CreateFrame("Frame", "BlackthornesUIBar", Parent())
    frame:SetFrameStrata("MEDIUM")
    frame:SetHeight(Z.bar)
    frame:SetPoint("TOPLEFT", Parent(), "TOPLEFT", 0, 0)
    frame:SetWidth(Z.bar * 10)
    self.frame = frame
    local C = Theme.colors

    -- The glass: smoke lighter at the top, a faint grain, a sheen over its
    -- top. It stops above the dark line and the XP line, and its right end
    -- fades out in a straight line (the same paint on a texture whose
    -- alpha falls to nothing).
    local body, fade = Piece(frame, "BACKGROUND", 0,
        function(tex) Glass.Vertical(tex, "barTop", "barBottom") end,
        function(tex) Glass.VerticalOn(tex, "fade_right", "barTop", "barBottom", C.barTop[4], C.barBottom[4]) end)
    body:SetHeight(Z.barBody)
    fade:SetHeight(Z.barBody)
    self.grain = Grain(frame)
    local sheen, fadeSheen = Piece(frame, "BACKGROUND", 2,
        function(tex) Glass.Vertical(tex, "barSheen", "barSheen", C.barSheen[4], 0) end,
        function(tex) Glass.VerticalOn(tex, "fade_right", "barSheen", "barSheen", C.barSheen[4], 0) end)
    sheen:SetHeight(Z.barSheen)
    fadeSheen:SetHeight(Z.barSheen)
    self.body, self.sheen = body, sheen
    self.fade = { fade, fadeSheen }

    -- A dark line under the glass, so the bar keeps its edge over a bright
    -- world. The XP line's dark track sits under it (UI/XPLine.lua).
    local base, fadeBase = Piece(frame, "BORDER", 0,
        function(tex) Glass.Fill(tex, "barBase") end,
        function(tex) Glass.Art(tex, "fade_right", "barBase") end)
    local line = Glass.Px(frame, 2)
    for _, tex in ipairs({ base, fadeBase }) do
        tex:ClearAllPoints()
        tex:SetHeight(line)
    end
    base:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -Z.barBody)
    base:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.barFade, -Z.barBody)
    fadeBase:SetPoint("TOPLEFT", base, "TOPRIGHT", 0, 0)
    fadeBase:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -Z.barBody)
    self.base = { base, fadeBase }

    -- The emblem at the left end, the readouts' strip right of it.
    local emblem = Glass.Emblem(frame, Z.emblemCell)
    emblem:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    self.emblem = emblem
    local strip = CreateFrame("Frame", nil, frame)
    strip:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.emblemCell, 0)
    strip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -Z.barFade, 0)
    self.strip = strip

    return frame
end

--- Where the player left the bar, or nil (along the top, fitted).
function Bar.Spot()
    local db = ns.DB()
    local spot = db and db.bar and db.bar.spot
    if type(spot) == "table" and type(spot[1]) == "string" then return spot end
    return nil
end

--- True while Unlock Bar is on.
function Bar.Unlocked()
    local db = ns.DB()
    return (db and db.bar and db.bar.unlocked == true) and true or false
end

local function ScreenSize()
    local parent = Parent()
    if not parent then return nil end
    local okW, width = pcall(parent.GetWidth, parent)
    local okH, height = pcall(parent.GetHeight, parent)
    if okW and okH and type(width) == "number" and type(height) == "number" then return width, height end
    return nil
end

-- A length the screen holds: no shorter than MIN_WIDTH, no longer than the
-- screen from `left`.
local function Length(width, left)
    local screenW = ScreenSize()
    width = tonumber(width) or Bar.MIN_WIDTH
    if screenW then width = math.min(width, screenW - math.max(0, tonumber(left) or 0)) end
    return math.max(Bar.MIN_WIDTH, width)
end

--- Puts the bar where the player left it, at the length they gave it.
function Bar:PlaceAtSpot(spot)
    local frame, parent = self.frame, Parent()
    frame:ClearAllPoints()
    frame:SetPoint(spot[1], parent, spot[2] or spot[1], tonumber(spot[3]) or 0, tonumber(spot[4]) or 0)
    local db = ns.DB()
    frame:SetWidth(Length(db.bar.width or frame:GetWidth(), spot[3]))
    -- Back along the top, it is fitted again.
    self.left, self.right = nil, nil
    self.atSpot = true
end

--- Places the bar on the widest free stretch of the top edge, or where the
--- player left it.
function Bar:Fit()
    local frame = self.frame
    local parent = Parent()
    if not frame or not parent then return end
    -- Nothing places the bar while the player drags or sizes it; the drop
    -- fits it.
    if self.dragging or self.sizing then return end
    local spot = Bar.Spot()
    if spot then
        if not self.atSpot then self:PlaceAtSpot(spot) end
        self.room = true
        self:Apply()
        return
    end
    self.atSpot = false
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

local function FitNow() Bar:Fit() end
function Bar:FitSoon()
    ns.Coalesce("fit", 0.2, FitNow)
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
    self:ApplyLock()
    for _, event in ipairs(FIT_EVENTS) do
        ns.RegisterEvent(event, function()
            if SCREEN_EVENTS[event] then Bar.atSpot = false end
            Bar:FitSoon()
        end)
    end
    -- The buff frame grows as buffs come and go.
    ns.RegisterUnitEvent("UNIT_AURA", "player", function() Bar:FitSoon() end)
end

--------------------------------------------------------------------------------
-- Unlock Bar
--------------------------------------------------------------------------------

local function ShowTip(owner, text)
    local tip = rawget(_G, "GameTooltip")
    if not tip then return end
    tip:SetOwner(owner, Bar.TipAnchor())
    tip:SetText(text)
    tip:Show()
end

local function HideTip(owner)
    local tip = rawget(_G, "GameTooltip")
    if tip and tip:IsOwned(owner) then tip:Hide() end
end

--- True when the bar sits in the lower half of the screen: its menu and
--- hovers open upward.
function Bar.Low()
    local frame, parent = Bar.frame, Parent()
    if not (frame and parent) then return false end
    local ok, low = pcall(function()
        local _, y = frame:GetCenter()
        local _, middle = parent:GetCenter()
        return y < middle
    end)
    return ok and low == true
end

--- Where a hover on the bar opens: under it, or over it when the bar is low.
function Bar.TipAnchor()
    return Bar.Low() and "ANCHOR_TOP" or "ANCHOR_BOTTOM"
end

-- The cursor's left-right place in the bar's units.
local function CursorX(frame)
    local ok, x = pcall(GetCursorPosition)
    local okScale, scale = pcall(frame.GetEffectiveScale, frame)
    if not (ok and okScale and type(x) == "number" and type(scale) == "number" and scale > 0) then return nil end
    return x / scale
end
Bar.CursorX = CursorX

local function Round(value)
    return math.floor(value * 100 + 0.5) / 100
end

--- The unlocked look and its handles, laid over the whole bar: a faint
--- gold wash, a thin gold line round it, the lock gem and the grip.
function Bar:BuildMover()
    if self.mover then return self.mover end
    local frame = self.frame
    local mover = CreateFrame("Frame", nil, frame)
    mover:SetAllPoints(frame)
    mover:SetFrameLevel((frame:GetFrameLevel() or 0) + 20)
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function() Bar:StartDrag() end)
    mover:SetScript("OnDragStop", function() Bar:StopDrag() end)
    mover:Hide()
    self.mover = mover

    local wash = mover:CreateTexture(nil, "BACKGROUND")
    wash:SetAllPoints(mover)
    Glass.Fill(wash, "barUnlocked")
    local line = math.max(Glass.Pixel(frame), Z.barOutline)
    local function Edge(a, b, across)
        local tex = mover:CreateTexture(nil, "BORDER")
        Glass.Fill(tex, "accent")
        tex:SetPoint(a, mover, a, 0, 0)
        tex:SetPoint(b, mover, b, 0, 0)
        if across then tex:SetHeight(line) else tex:SetWidth(line) end
        return tex
    end
    mover.edges = {
        Edge("TOPLEFT", "TOPRIGHT", true), Edge("BOTTOMLEFT", "BOTTOMRIGHT", true),
        Edge("TOPLEFT", "BOTTOMLEFT", false), Edge("TOPRIGHT", "BOTTOMRIGHT", false),
    }

    local lock = Glass.Gem(mover, "lock", function() Bar:SetUnlocked(false) end)
    lock:SetPoint("RIGHT", mover, "RIGHT", -Z.lockGemRight, 0)
    lock:HookScript("OnEnter", function(gem) ShowTip(gem, L["Click to lock it in place."]) end)
    lock:HookScript("OnLeave", function(gem) HideTip(gem) end)
    self.lock = lock

    local grip = CreateFrame("Button", nil, mover)
    grip:SetPoint("TOPRIGHT", mover, "TOPRIGHT", 0, 0)
    grip:SetPoint("BOTTOMRIGHT", mover, "BOTTOMRIGHT", 0, 0)
    grip:SetWidth(Z.gripWidth)
    grip.ribs = {}
    for i = 1, 3 do
        local rib = grip:CreateTexture(nil, "ARTWORK")
        Glass.Fill(rib, "accent")
        rib:SetSize(math.max(Glass.Pixel(frame), Z.gripRib), Z.gripRibHeight)
        rib:SetPoint("RIGHT", grip, "RIGHT", -(Z.gripInset + (3 - i) * Z.gripRibGap), 0)
        grip.ribs[i] = rib
    end
    local function Ribs(key)
        for _, rib in ipairs(grip.ribs) do Glass.Fill(rib, key) end
    end
    grip:SetScript("OnEnter", function(button)
        Ribs("accentHi")
        ShowTip(button, L["Drag to make it longer or shorter."])
    end)
    grip:SetScript("OnLeave", function(button)
        if not Bar.sizing then Ribs("accent") end
        HideTip(button)
    end)
    grip:SetScript("OnMouseDown", function(_, button)
        if button == nil or button == "LeftButton" then Bar:StartSizing() end
    end)
    grip:SetScript("OnMouseUp", function(button)
        Bar:StopSizing()
        if not button:IsMouseOver() then Ribs("accent") end
    end)
    grip:SetScript("OnHide", function() Bar:StopSizing() end)
    grip.Ribs = Ribs
    self.grip = grip
    return mover
end

--- Shows or hides the unlocked look as Unlock Bar says.
function Bar:ApplyLock()
    local frame = self.frame
    if not frame then return end
    local on = Bar.Unlocked()
    if on then self:BuildMover() end
    if self.mover then self.mover:SetShown(on) end
    pcall(frame.SetMovable, frame, on)
    pcall(frame.SetClampedToScreen, frame, true)
    if on then
        -- The emblem is under the wash now: its menu closes.
        if ns.Menu and ns.Menu.Close then pcall(ns.Menu.Close, ns.Menu) end
    else
        if self.dragging then self:StopDrag() end
        self:StopSizing()
    end
end

--- Unlock Bar on or off: from the switch (`fromSwitch`, which already
--- shows it) or the lock gem, which tells Settings.
function Bar:SetUnlocked(on, fromSwitch)
    local db = ns.DB()
    db.bar.unlocked = on and true or false
    self:ApplyLock()
    if not fromSwitch and ns.Settings and ns.Settings.Refresh then pcall(ns.Settings.Refresh, ns.Settings) end
end

--- Keeps where the bar is now, after a drag or a new length: its top left,
--- from the screen's top or its bottom, whichever half it sits in, and
--- lined up with the top when it was let go close to it.
function Bar:KeepSpot()
    local frame, parent = self.frame, Parent()
    if not (frame and parent) then return end
    local ok, left, top, width = pcall(function() return frame:GetLeft(), frame:GetTop(), frame:GetWidth() end)
    local okTop, screenTop = pcall(parent.GetTop, parent)
    if not (ok and okTop and type(left) == "number" and type(top) == "number"
        and type(width) == "number" and type(screenTop) == "number") then return end
    left = math.max(0, left)
    local spot
    if screenTop - top <= Z.barSnap then
        spot = { "TOPLEFT", "TOPLEFT", Round(left), 0 }
    elseif top >= screenTop / 2 then
        spot = { "TOPLEFT", "TOPLEFT", Round(left), Round(top - screenTop) }
    else
        spot = { "TOPLEFT", "BOTTOMLEFT", Round(left), Round(top) }
    end
    local db = ns.DB()
    db.bar.spot = spot
    db.bar.width = Round(Length(width, left))
    self.atSpot = false
    self:Fit()
end

function Bar:StartDrag()
    local frame = self.frame
    if not (frame and Bar.Unlocked()) or self.sizing then return end
    pcall(frame.SetMovable, frame, true)
    pcall(frame.SetClampedToScreen, frame, true)
    self.dragging = pcall(frame.StartMoving, frame)
end

function Bar:StopDrag()
    if not self.dragging then return end
    self.dragging = false
    pcall(self.frame.StopMovingOrSizing, self.frame)
    -- Ours to keep (db.bar.spot), not the game's layout file.
    pcall(self.frame.SetUserPlaced, self.frame, false)
    self:KeepSpot()
end

--- The grip is held: the bar's length follows the mouse until it is let go.
function Bar:StartSizing()
    local frame = self.frame
    if not (frame and Bar.Unlocked()) or self.sizing or self.dragging then return end
    local x = CursorX(frame)
    if not x then return end
    self.sizing = { x = x, width = frame:GetWidth() or 0 }
    self.grip:SetScript("OnUpdate", function() Bar:Sizing() end)
end

function Bar:Sizing()
    local held = self.sizing
    local frame = self.frame
    if not (held and frame) then return end
    local x = CursorX(frame)
    if not x then return end
    local width = Length(held.width + x - held.x, frame:GetLeft())
    if math.abs(width - (frame:GetWidth() or 0)) >= 0.5 then frame:SetWidth(width) end
end

function Bar:StopSizing()
    if not self.sizing then return end
    self:Sizing()
    self.sizing = nil
    if self.grip then self.grip:SetScript("OnUpdate", nil) end
    self:KeepSpot()
end

--- "Bar Location: Set Default": back along the top, fitted round the
--- game's frames.
function Bar:SetDefault()
    local db = ns.DB()
    db.bar.spot, db.bar.width = nil, nil
    self.atSpot = false
    self.left, self.right = nil, nil
    self:Fit()
end
