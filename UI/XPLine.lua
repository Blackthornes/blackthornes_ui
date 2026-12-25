--------------------------------------------------------------------------------
-- XPLine: the XP line along the bar's bottom edge, on a dark track. Gold is
-- the XP earned toward the next level. Quests ready to hand in come next, in
-- a dimmer striped gold (Farmer knows them: left out without Farmer). The
-- game's rested blue comes after that. A dark tick marks every 10%. Out of
-- sight at the level cap, when XP gain is turned off, or when XP can't be
-- read. The mouse over it shows the numbers; clicks go through it.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local XPLine = ns.NewModule("XPLine")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes

local CAP = 60 -- when the client can't say
XPLine.TICKS = 9

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

--- Where each part ends, as fractions of the whole: earned, then quests
--- ready to hand in, then rested. A part that isn't there ends where the
--- one before it does.
function XPLine.Fill(xp, max, rested, ready)
    if type(xp) ~= "number" or type(max) ~= "number" or max <= 0 then return 0, 0, 0 end
    local earned = Clamp(xp / max, 0, 1)
    if type(ready) ~= "number" or ready < 0 then ready = 0 end
    if type(rested) ~= "number" or rested < 0 then rested = 0 end
    local readyTo = Clamp((xp + ready) / max, earned, 1)
    local restedTo = Clamp((xp + ready + rested) / max, readyTo, 1)
    return earned, readyTo, restedTo
end

--- Should the line show? Not at the cap, nor with XP gain turned off.
function XPLine.Wanted(levelHint)
    local okOff, off = pcall(IsXPUserDisabled)
    if okOff and off then return false end
    local okMax, cap = pcall(GetMaxPlayerLevel)
    if not okMax or type(cap) ~= "number" then cap = CAP end
    local level = levelHint
    if type(level) ~= "number" then
        local okLevel, value = pcall(UnitLevel, "player")
        level = okLevel and value or nil
    end
    if type(level) == "number" and level >= cap then return false end
    return true
end

function XPLine:Build()
    local bar = ns.Bar and ns.Bar.frame
    if self.track or not bar then return end
    local height = Glass.Px(bar, 6)

    -- The dark track along the bar's foot, fading out at its end.
    local track = bar:CreateTexture(nil, "BORDER", nil, 0)
    Glass.Fill(track, "xpTrack")
    track:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -Z.barFade, 0)
    track:SetHeight(height)
    local trackEnd = bar:CreateTexture(nil, "BORDER", nil, 0)
    Glass.Art(trackEnd, "fade_right", "xpTrack")
    trackEnd:SetPoint("BOTTOMLEFT", track, "BOTTOMRIGHT", 0, 0)
    trackEnd:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    trackEnd:SetHeight(height)

    -- Earned: gold, light at the top. Ready to hand in: the same gold,
    -- dimmer, under thin light stripes. Rested: the game's blue, a pixel
    -- in from the track's top and foot.
    local earned = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    Glass.Vertical(earned, "goldLight", "goldDeep")
    earned:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0)
    earned:SetHeight(height)
    local ready = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    Glass.Vertical(ready, "readyTop", "readyBottom")
    ready:SetHeight(height)
    local stripes = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    stripes:SetTexture(Theme.MEDIA .. "stripes", "REPEAT", "REPEAT")
    stripes:SetVertexColor(Glass.Color("readyStripe"))
    stripes:SetPoint("TOPLEFT", ready, "TOPLEFT", 0, 0)
    stripes:SetPoint("BOTTOMRIGHT", ready, "BOTTOMRIGHT", 0, 0)
    local px = Glass.Pixel(bar)
    local rested = bar:CreateTexture(nil, "ARTWORK", nil, 0)
    Glass.Fill(rested, "rested")
    rested:SetHeight(math.max(px, height - 2 * px))

    -- A dark tick every 10%, over the gold too.
    local ticks = {}
    for i = 1, XPLine.TICKS do
        local tick = bar:CreateTexture(nil, "ARTWORK", nil, 4)
        Glass.Fill(tick, "xpTick")
        tick:SetSize(Glass.Px(bar, 2), height)
        ticks[i] = tick
    end
    -- A small bright tip where the earned gold ends.
    local tip = bar:CreateTexture(nil, "ARTWORK", nil, 5)
    Glass.Fill(tip, "xpTip")
    tip:SetSize(Glass.Px(bar, 4), Glass.Px(bar, 8))

    self.track, self.trackEnd, self.earned, self.ready, self.stripes = track, trackEnd, earned, ready, stripes
    self.rested, self.ticks, self.tip, self.height = rested, ticks, tip, height
    self:BuildHover(bar)
    bar:HookScript("OnSizeChanged", function() XPLine:Draw() end)
end

--- What hears the mouse for the line: a little past it on both sides, so
--- it is easy to find, over the readouts. Clicks go through to them.
function XPLine:BuildHover(bar)
    local hit = CreateFrame("Frame", nil, bar)
    local reach = Glass.Px(bar, 8)
    hit:SetPoint("TOPLEFT", self.track, "TOPLEFT", 0, reach)
    hit:SetPoint("BOTTOMRIGHT", self.track, "BOTTOMRIGHT", 0, -reach)
    hit:SetFrameLevel(bar:GetFrameLevel() + 20)
    hit:SetScript("OnEnter", function() XPLine:ShowTip() end)
    hit:SetScript("OnLeave", function() XPLine:HideTip() end)
    hit:SetScript("OnHide", function() XPLine:HideTip() end)
    hit:SetMouseClickEnabled(false)
    hit:SetMouseMotionEnabled(true)
    self.hit = hit
end

local function SetShown(self, shown)
    self.track:SetShown(shown)
    self.hit:SetShown(shown)
    self.trackEnd:SetShown(shown)
    for _, tick in ipairs(self.ticks) do tick:SetShown(shown) end
    if not shown then
        self.earned:Hide()
        self.ready:Hide()
        self.stripes:Hide()
        self.rested:Hide()
        self.tip:Hide()
    end
end

-- A place along the track on a whole screen pixel.
local function Snap(value, px)
    return math.floor(value / px + 0.5) * px
end

--- Sizes the parts from the last read.
function XPLine:Draw()
    local bar = ns.Bar and ns.Bar.frame
    if not self.track or not bar or not self.fill then return end
    local px = Glass.Pixel(bar)
    local width = math.max(0, (bar:GetWidth() or 0) - Z.barFade)
    local earned, readyTo, restedTo = self.fill[1], self.fill[2], self.fill[3]
    local earnedW = Snap(width * earned, px)
    local readyR = Snap(width * readyTo, px)
    local restedR = Snap(width * restedTo, px)

    self.earned:SetWidth(math.max(px, earnedW))
    self.earned:SetShown(earnedW >= px)

    local readyW = readyR - earnedW
    self.ready:ClearAllPoints()
    self.ready:SetPoint("BOTTOMLEFT", self.track, "BOTTOMLEFT", earnedW, 0)
    self.ready:SetWidth(math.max(px, readyW))
    self.ready:SetShown(readyW >= px)
    self.stripes:SetShown(readyW >= px)
    -- The stripes keep one texel to a screen pixel and run on from the
    -- track's start, so they don't slide as the part grows.
    local unit = px * 128
    self.stripes:SetTexCoord(earnedW / unit, readyR / unit, 0, self.height / unit)

    local restedW = restedR - readyR
    self.rested:ClearAllPoints()
    self.rested:SetPoint("BOTTOMLEFT", self.track, "BOTTOMLEFT", readyR, px)
    self.rested:SetWidth(math.max(px, restedW))
    self.rested:SetShown(restedW >= px)

    local tickW = Glass.Px(bar, 2)
    for i, tick in ipairs(self.ticks) do
        tick:ClearAllPoints()
        tick:SetPoint("BOTTOMLEFT", self.track, "BOTTOMLEFT", Snap(width * i / 10 - tickW / 2, px), 0)
    end
    self.tip:ClearAllPoints()
    self.tip:SetPoint("BOTTOMRIGHT", self.track, "BOTTOMLEFT", earnedW + px, -px)
    self.tip:SetShown(earnedW >= px)
end

--- XP from quests ready to hand in, from Farmer; 0 without it.
local function Ready()
    local read = ns.Read and ns.Read.Farmer
    if not (read and read.ReadyXP) then return 0 end
    local ok, ready = pcall(read.ReadyXP, read)
    return ok and type(ready) == "number" and ready or 0
end

local function TipUp()
    local tip = rawget(_G, "GameTooltip")
    return tip and tip:IsOwned(XPLine.hit) and tip or nil
end

-- "XP:" and its number, each in its own color.
local function TipLine(tip, label, value, color)
    local r, g, b = Theme.Unpack("label")
    local vr, vg, vb = Theme.Unpack(color)
    tip:AddDoubleLine(label, value, r, g, b, vr, vg, vb)
end

--- The hover: the level, XP, rested XP, and quests ready to hand in when
--- there are some. It opens under the bar where the mouse is (over it when
--- the bar sits low). `again`: the numbers moved while it was up.
function XPLine:ShowTip(again)
    local tip, bar = rawget(_G, "GameTooltip"), ns.Bar and ns.Bar.frame
    if not (tip and bar) then return end
    local ok, level, xp, max, rested = pcall(function()
        local xp, max, rested = UnitXP("player"), UnitXPMax("player"), GetXPExhaustion()
        return (XPLine.level or UnitLevel("player")) + 0, xp + 0, max + 0, (rested or 0) + 0
    end)
    if not ok then return self:HideTip() end
    if not again then self.tipX = ns.Bar.CursorX(bar) end
    tip:SetOwner(self.hit, "ANCHOR_NONE")
    tip:ClearAllPoints()
    local x = (self.tipX or 0) - (bar:GetLeft() or 0)
    if ns.Bar.Low() then
        tip:SetPoint("BOTTOM", bar, "TOPLEFT", x, Z.rowPad)
    else
        tip:SetPoint("TOP", bar, "BOTTOMLEFT", x, -Z.rowPad)
    end
    local r, g, b = Theme.Unpack("accentHi")
    tip:AddLine(L.Format("Level %d", level), r, g, b)
    TipLine(tip, L["XP:"], L.Format("%s of %s", Glass.Big(xp), Glass.Big(max)), "text")
    if rested > 0 then TipLine(tip, L["Rested:"], Glass.Big(rested), "restedWords") end
    local ready = Ready()
    if ready > 0 then TipLine(tip, L["Quests to Hand In:"], Glass.Big(ready), "accentHi") end
    tip:Show()
end

function XPLine:HideTip()
    local tip = TipUp()
    if tip then tip:Hide() end
end

--- Reads XP again and redraws; out of sight when it can't be read.
function XPLine:Update(levelHint)
    if not self.track then return end
    -- A new level may come in its message before the game counts it.
    self.level = type(levelHint) == "number" and levelHint or nil
    local ok, shown, earned, readyTo, restedTo = pcall(function()
        if not XPLine.Wanted(levelHint) then return false end
        local e, q, r = XPLine.Fill(UnitXP("player"), UnitXPMax("player"), GetXPExhaustion(), Ready())
        return true, e, q, r
    end)
    if not ok or not shown then
        self.fill = nil
        SetShown(self, false)
        return
    end
    -- The quest log talks often with no XP moved: nothing to draw then. A
    -- bar of a new size draws the line itself; one of a new scale is drawn
    -- here.
    local fill, px = self.fill, Glass.Pixel(ns.Bar.frame)
    if not (fill and fill[1] == earned and fill[2] == readyTo and fill[3] == restedTo and self.drawnPx == px) then
        self.drawnPx = px
        self.fill = { earned, readyTo, restedTo }
        SetShown(self, true)
        self:Draw()
    end
    if TipUp() then self:ShowTip(true) end
end

function XPLine:UpdateSoon(levelHint)
    if levelHint then self.levelHint = levelHint end
    ns.Coalesce("xp", 0.1, function()
        local hint = XPLine.levelHint
        XPLine.levelHint = nil
        XPLine:Update(hint)
    end)
end

function XPLine:OnLogin()
    self:Build()
    self:Update()
    ns.RegisterEvent("PLAYER_XP_UPDATE", function() XPLine:UpdateSoon() end)
    ns.RegisterEvent("UPDATE_EXHAUSTION", function() XPLine:UpdateSoon() end)
    ns.RegisterEvent("PLAYER_ENTERING_WORLD", function() XPLine:UpdateSoon() end)
    ns.RegisterEvent("PLAYER_LEVEL_UP", function(_, level) XPLine:UpdateSoon(level) end)
    ns.RegisterEvent("ENABLE_XP_GAIN", function() XPLine:UpdateSoon() end)
    ns.RegisterEvent("DISABLE_XP_GAIN", function() XPLine:UpdateSoon() end)
    -- A quest done or handed in moves the striped part. The quest log
    -- talks often in a fight, so these wait a little longer.
    local function Quests()
        ns.Coalesce("xp:quests", 0.5, function() XPLine:Update() end)
    end
    ns.RegisterEvent("QUEST_LOG_UPDATE", Quests)
    ns.RegisterEvent("QUEST_TURNED_IN", Quests)
end
