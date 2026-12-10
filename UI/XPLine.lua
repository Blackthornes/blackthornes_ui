--------------------------------------------------------------------------------
-- XPLine: a thin line along the bar's bottom edge. Gold shows the XP earned
-- toward the next level, soft blue the rested XP past it. Out of sight at
-- the level cap, when XP gain is turned off, or when XP can't be read.
--------------------------------------------------------------------------------

local _, ns = ...

local XPLine = ns.NewModule("XPLine")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes

local CAP = 60 -- when the client can't say

local function Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

--- How much of the line is earned and where rested XP ends, as fractions
--- of the whole (rested ends at the earned point when there is none).
function XPLine.Fill(xp, max, rested)
    if type(xp) ~= "number" or type(max) ~= "number" or max <= 0 then return 0, 0 end
    local earned = Clamp(xp / max, 0, 1)
    if type(rested) ~= "number" or rested < 0 then rested = 0 end
    local restedTo = Clamp((xp + rested) / max, earned, 1)
    return earned, restedTo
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
    local px = Glass.Pixel(bar)
    local height = math.max(px, Z.xpLine)

    -- The track: faint white across the bar, fading out at its end.
    local track = bar:CreateTexture(nil, "BORDER", nil, 0)
    Glass.Fill(track, "xpBack")
    track:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, px)
    track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -Z.barFade, px)
    track:SetHeight(height)
    local trackEnd = bar:CreateTexture(nil, "BORDER", nil, 0)
    Glass.Horizontal(trackEnd, "xpBack", "xpBack", Theme.colors.xpBack[4], 0)
    trackEnd:SetPoint("BOTTOMLEFT", track, "BOTTOMRIGHT", 0, 0)
    trackEnd:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, px)
    trackEnd:SetHeight(height)

    -- Earned, in gold with a soft glow; rested, in soft blue after it.
    local earned = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    Glass.Fill(earned, "accent")
    earned:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0)
    earned:SetHeight(height)
    local rested = bar:CreateTexture(nil, "ARTWORK", nil, 0)
    Glass.Fill(rested, "rested")
    rested:SetHeight(height)
    local glow = Glass.LineGlow(bar, earned, "accent", Theme.S(5), "ARTWORK", -1, height)

    self.track, self.trackEnd, self.earned, self.rested, self.glow = track, trackEnd, earned, rested, glow
    bar:HookScript("OnSizeChanged", function() XPLine:Draw() end)
end

local function SetShown(self, shown)
    self.track:SetShown(shown)
    self.trackEnd:SetShown(shown)
    if not shown then
        self.earned:Hide()
        self.rested:Hide()
        self.glow:SetShown(false)
    end
end

--- Sizes the earned and rested pieces from the last read.
function XPLine:Draw()
    local bar = ns.Bar and ns.Bar.frame
    if not self.track or not bar or not self.fill then return end
    local px = Glass.Pixel(bar)
    local width = math.max(0, (bar:GetWidth() or 0) - Z.barFade)
    local earned, restedTo = self.fill[1], self.fill[2]
    local earnedW = width * earned
    local restedW = width * (restedTo - earned)
    self.earned:SetWidth(math.max(px, earnedW))
    self.earned:SetShown(earnedW >= px)
    self.glow:SetShown(earnedW >= px)
    self.rested:ClearAllPoints()
    self.rested:SetPoint("BOTTOMLEFT", self.track, "BOTTOMLEFT", earnedW, 0)
    self.rested:SetWidth(math.max(px, restedW))
    self.rested:SetShown(restedW >= px)
end

--- Reads XP again and redraws; out of sight when it can't be read.
function XPLine:Update(levelHint)
    if not self.track then return end
    local ok, shown, earned, restedTo = pcall(function()
        if not XPLine.Wanted(levelHint) then return false end
        local e, r = XPLine.Fill(UnitXP("player"), UnitXPMax("player"), GetXPExhaustion())
        return true, e, r
    end)
    if not ok or not shown then
        self.fill = nil
        SetShown(self, false)
        return
    end
    self.fill = { earned, restedTo }
    SetShown(self, true)
    self:Draw()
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
end
