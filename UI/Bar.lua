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
    -- The target frame comes and goes with a target (TopEdge.FRAMES).
    "PLAYER_TARGET_CHANGED",
}

local function Parent()
    return rawget(_G, "UIParent")
end

--- One slice of the bar's glass: the body gradient and the sheen over its
--- top, both at `scale` of their usual strength.
local function Slice(frame, scale)
    local C = Theme.colors
    local body = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
    Glass.Vertical(body, "barTop", "barBottom", C.barTop[4] * scale, C.barBottom[4] * scale)
    local sheen = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    Glass.Vertical(sheen, "barSheen", "barSheen", C.barSheen[4] * scale, 0)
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
    local body, sheen = Slice(frame, 1)
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -Z.barFade, 0)
    sheen:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    sheen:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    self.body, self.sheen = body, sheen

    -- The right end fades out in a straight line: the same glass on a
    -- texture whose alpha falls to nothing.
    local C = Theme.colors
    local fade = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
    Glass.VerticalOn(fade, "fade_right", "barTop", "barBottom", C.barTop[4], C.barBottom[4])
    fade:SetPoint("TOPLEFT", body, "TOPRIGHT", 0, 0)
    fade:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    local fadeSheen = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    Glass.VerticalOn(fadeSheen, "fade_right", "barSheen", "barSheen", C.barSheen[4], 0)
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
    local topLine = frame:CreateTexture(nil, "BORDER", nil, 1)
    Glass.VerticalOn(topLine, "fade_right", "barTopLine", "barTopLine")
    topLine:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    topLine:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    topLine:SetHeight(px)
    local glow = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    Glass.VerticalOn(glow, "fade_right", "barGlow", "barGlow", 0, C.barGlow[4])
    glow:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    glow:SetHeight(Z.barGlow)
    -- A short soft shadow under the bar, so it sits above the world.
    local shadow = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    Glass.VerticalOn(shadow, "fade_right", "barShadow", "barShadow", C.barShadow[4], 0)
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

    return frame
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
    for _, event in ipairs(FIT_EVENTS) do
        ns.RegisterEvent(event, function() Bar:FitSoon() end)
    end
    -- The buff frame grows as buffs come and go.
    ns.RegisterEvent("UNIT_AURA", function(_, unit)
        if unit == "player" then Bar:FitSoon() end
    end)
end
