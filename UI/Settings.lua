--------------------------------------------------------------------------------
-- Settings: one glass window of switches, opened by /bui or the emblem
-- menu's Settings row.
--
--   Show the Bar:                  db.bar.shown (true)
--   one switch per readout         db.bar.hidden[readoutKey] (nil = shown)
--   Use the Game's Auction House:  db.useGameAH (false; our auction house
--                                  reads it)
--
-- Its spot is kept as db.windowSpots.settings. Never rename these keys.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Settings = ns.NewModule("Settings")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes

Settings.switches = {}

local NAME = "BlackthornesUISettings"

local function DB() return ns.DB() end

-- Each switch: its label, how it reads the save, and what a flip does.
local function Rows()
    local rows = {
        {
            label = L["Show the Bar:"],
            get = function() return DB().bar.shown ~= false end,
            set = function(on)
                DB().bar.shown = on
                if ns.Bar then ns.Bar:Apply() end
            end,
        },
    }
    local readouts = ns.Readouts and ns.Readouts.list or {}
    for i, def in ipairs(readouts) do
        if def.label then
            local key = def.key
            rows[#rows + 1] = {
                label = def.label,
                lineBefore = i == 1,
                get = function() return not DB().bar.hidden[key] end,
                set = function(on)
                    DB().bar.hidden[key] = (not on) or nil
                    if ns.Readouts then ns.Readouts:Refresh(key) end
                end,
            }
        end
    end
    rows[#rows + 1] = {
        label = L["Use the Game's Auction House:"],
        lineBefore = true,
        get = function() return DB().useGameAH == true end,
        set = function(on)
            DB().useGameAH = on
            local AH = ns.AuctionHouse
            if AH and AH.Apply then pcall(AH.Apply, AH) end
        end,
    }
    return rows
end

function Settings:Build()
    if self.frame then return self.frame end
    local frame = Glass.Panel(rawget(_G, "UIParent"), { name = NAME, strata = "DIALOG" })
    frame:SetWidth(Z.settingsWidth)
    frame:SetPoint("CENTER", rawget(_G, "UIParent"), "CENTER", 0, Theme.S(120))
    frame:SetToplevel(true)
    frame:Hide()
    ns.KeepSpot(frame, "settings")
    local special = rawget(_G, "UISpecialFrames")
    if type(special) == "table" then table.insert(special, NAME) end
    self.frame = frame

    -- The window names itself in its top left corner.
    local title = Glass.Text(frame, Z.fontTitle, "accentHi")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -Z.titleTop)
    title:SetText("Blackthornes UI")
    frame.title = title

    local close = Glass.Gem(frame, "close", function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Theme.S(18), -Theme.S(16))
    frame.close = close

    self.lines = {}
    local y = Z.titleTop + Z.fontTitle + Z.windowPad
    for _, row in ipairs(Rows()) do
        if row.lineBefore then
            local line = frame:CreateTexture(nil, "ARTWORK")
            Glass.Fill(line, "headingLine")
            line:SetHeight(Glass.Pixel(frame))
            line:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -(y + Z.menuGap))
            line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.windowPad, -(y + Z.menuGap))
            self.lines[#self.lines + 1] = line
            y = y + 2 * Z.menuGap
        end
        local switch = Glass.Switch(frame, row.label)
        switch:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -y)
        switch:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.windowPad, -y)
        switch.get = row.get
        switch.OnChange = row.set
        self.switches[#self.switches + 1] = switch
        y = y + Z.switchRow
    end
    frame:SetHeight(y + Z.windowPad)
    return frame
end

--- Sets every switch from the save.
function Settings:Sync()
    for _, switch in ipairs(self.switches) do
        local ok, on = pcall(switch.get)
        switch:SetOn(ok and on)
    end
end

function Settings:Show()
    self:Build()
    self:Sync()
    self.frame:Show()
end

function Settings:Toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:Show()
    end
end
