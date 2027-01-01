--------------------------------------------------------------------------------
-- Settings: Blackthornes UI's page in the five addons' one Settings window
-- (the owner, 2026-12-10). With none of
-- them loaded, a glass window of its own instead. /bui and the emblem
-- menu's Settings row open it.
--
--   Show the Bar:                  db.bar.shown (true)
--   Unlock Bar:                    db.bar.unlocked (false; UI/Bar.lua)
--   Bar Location: Set Default      clears db.bar.spot and db.bar.width
--   one switch per readout         db.bar.hidden[readoutKey] (nil = shown),
--                                  for the addons that are loaded
--   Use the Game's Auction House:  db.useGameAH (false; our auction house
--                                  reads it)
--   Open on the Last Tab:          db.openLastTab (false; our auction house
--                                  keeps the tab as db.lastTab)
--   Window Size:                   db.auctionHouseSize (100; our auction
--                                  house, UI/AuctionWindow.lua)
--
-- The one window is the five's (their UI/OneSettings.lua, shared through
-- _G.BlackthornesOneSettings). This addon joins it as an entry with one
-- page, built with the drawing copy's own rows, and opens it through the
-- copy that draws it. Nothing in the five changes.
--
-- Its own window's spot is kept as db.windowSpots.settings. Never rename
-- these keys.
--
-- "Window Locations: Set Default" on the five's All Addons page puts every
-- addon's windows back: each signs up with SharedWindow.AddSpotReset on the
-- shared _G.BlackthornesWindow (their UI/SharedWindow.lua). Ours signs up
-- as "Blackthornes UI" with ns.ResetSpots.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Settings = ns.NewModule("Settings")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes

Settings.switches = {}
Settings.steppers = {}

local NAME = "BlackthornesUISettings"
--- Its key and place in the one Settings window's left column (after the
--- five addons, 1 to 5).
Settings.KEY, Settings.ORDER, Settings.PAGE = "ui", 6, "settings"

local function DB() return ns.DB() end

-- Is the addon a readout reads loaded? Its switch shows only then: with
-- the addon away the readout never shows, so the switch would do nothing.
-- What the player picked stays in the save either way.
local function Loaded(def)
    local reader = ns.Read[ns.Read.FILES[def.group] or ""]
    return reader == nil or reader:Present() == true
end

-- Each row: a switch; its label, how it reads the save and what a change
-- does. A row with kind "button" is a button instead: its words (text),
-- its hover and what a click does (click). One with kind "stepper" is a
-- number with a button on each side: min, max, step, get and set.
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
        {
            label = L["Unlock Bar:"],
            get = function() return DB().bar.unlocked == true end,
            set = function(on) ns.Bar:SetUnlocked(on, true) end,
        },
        {
            kind = "button",
            label = L["Bar Location:"],
            hover = L["Puts the bar back where it started."],
            text = L["Set Default"],
            click = function()
                if ns.Bar and ns.Bar.SetDefault then ns.Bar:SetDefault() end
            end,
        },
    }
    local readouts = ns.Readouts and ns.Readouts.list or {}
    local first = true
    for _, def in ipairs(readouts) do
        if def.label and Loaded(def) then
            local key = def.key
            rows[#rows + 1] = {
                label = def.label,
                lineBefore = first,
                section = first and L["Show on the Bar:"] or nil,
                ownHeading = first,
                get = function() return not DB().bar.hidden[key] end,
                set = function(on)
                    DB().bar.hidden[key] = (not on) or nil
                    if ns.Readouts then ns.Readouts:Refresh(key) end
                end,
            }
            first = false
        end
    end
    rows[#rows + 1] = {
        label = L["Use the Game's Auction House:"],
        lineBefore = true,
        section = L["Auction House"],
        ownHeading = true,
        get = function() return DB().useGameAH == true end,
        set = function(on)
            local AH = ns.AuctionHouse
            pcall(AH.UseGame, AH, on, true)
        end,
    }
    rows[#rows + 1] = {
        label = L["Open on the Last Tab:"],
        get = function() return DB().openLastTab == true end,
        set = function(on) DB().openLastTab = on and true or false end,
    }
    local Window = ns.AuctionWindow
    rows[#rows + 1] = {
        kind = "stepper",
        label = L["Window Size:"],
        min = Window.SIZE_MIN, max = Window.SIZE_MAX, step = Window.SIZE_STEP,
        get = function() return Window:Size() end,
        set = function(size) Window:SetSize(size) end,
    }
    return rows
end
Settings.Rows = Rows

--------------------------------------------------------------------------------
-- The page in the one Settings window
--------------------------------------------------------------------------------

local function Percent(value) return tostring(value) .. "%" end

--- Builds the page with the one window's own rows (`kit`, from the copy
--- that draws it).
function Settings.BuildPage(kit)
    for _, row in ipairs(Rows()) do
        if row.section then
            kit:Section(row.section)
        elseif row.lineBefore then
            kit:Space(10)
        end
        if row.kind == "button" then
            kit:Button(row.label, row.hover, row.text, function() row.click() end)
        elseif row.kind == "stepper" then
            kit:Stepper(row.label, nil, { min = row.min, max = row.max, step = row.step, format = Percent },
                row.get, row.set)
        else
            kit:Switch(row.label, nil, row.get, function(on) row.set(on and true or false) end)
        end
    end
end

local function Hub()
    local hub = rawget(_G, "BlackthornesOneSettings")
    if type(hub) ~= "table" then return nil end
    return hub
end

--- Joins the one Settings window: its entry beside the five addons'.
function Settings:Join()
    local hub = Hub()
    if not hub then
        hub = {}
        _G.BlackthornesOneSettings = hub
    end
    hub.copies = type(hub.copies) == "table" and hub.copies or {}
    hub.entries = type(hub.entries) == "table" and hub.entries or {}
    hub.entries[Settings.KEY] = {
        key = Settings.KEY,
        name = "Blackthornes UI",
        order = Settings.ORDER,
        icon = Theme.MEDIA .. "emblem",
        pages = { { key = Settings.PAGE, text = L["Settings"] } },
        page = function(_, kit) Settings.BuildPage(kit) end,
    }
end

--- The copy of the one window's file that draws it: the highest version,
--- the first loaded on a tie (as the five pick it). Nil with none loaded.
function Settings.Drawer()
    local hub = Hub()
    if not hub or type(hub.copies) ~= "table" then return nil end
    local best
    for _, copy in ipairs(hub.copies) do
        if type(copy) == "table" and type(copy.api) == "table"
            and (not best or (tonumber(copy.version) or 0) > (tonumber(best.version) or 0)) then
            best = copy
        end
    end
    return best
end

-- Calls the drawing copy's `method` on this page; true when it worked.
local function Shared(method)
    local drawer = Settings.Drawer()
    local api = drawer and drawer.api
    if not (api and type(api[method]) == "function") then return false end
    return (pcall(api[method], api, Settings.KEY, Settings.PAGE))
end

--------------------------------------------------------------------------------
-- Its own window (when none of the five is loaded)
--------------------------------------------------------------------------------

--- A button row in its own window: the label on the left, the button on
--- the right, its hover on the button.
function Settings.ButtonRow(parent, row)
    local control = CreateFrame("Frame", nil, parent)
    control:SetHeight(Z.switchRow)
    local button = Glass.Button(control, row.text, { onClick = function() row.click() end })
    button:SetPoint("RIGHT", control, "RIGHT", 0, 0)
    local text = Glass.Text(control, Z.fontRow, "label")
    text:SetPoint("LEFT", control, "LEFT", 0, 0)
    text:SetPoint("RIGHT", button, "LEFT", -Z.rowPad, 0)
    text:SetWordWrap(true)
    text:SetText(row.label)
    if row.hover then
        button:HookScript("OnEnter", function(self) ns.Bar.ShowTip(self, row.hover, "ANCHOR_RIGHT") end)
        button:HookScript("OnLeave", ns.Bar.HideTip)
    end
    control.label, control.button = text, button
    return control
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

    local title = Glass.Text(frame, Z.fontTitle, "accent")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -Z.titleTop)
    title:SetText("Blackthornes UI")

    local close = Glass.Gem(frame, "close", function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Theme.S(18), -Theme.S(16))
    frame.close = close

    self.lines = {}
    self.headings = {}
    local y = Z.titleTop + Z.fontTitle + Z.windowPad
    for _, row in ipairs(Rows()) do
        if row.lineBefore then
            local line = Glass.Etch(frame)
            line:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -(y + Z.menuGap))
            line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.windowPad, -(y + Z.menuGap))
            self.lines[#self.lines + 1] = line
            y = y + 2 * Z.menuGap
        end
        if row.section and row.ownHeading then
            -- The same headings as on the one window's page.
            local heading = Glass.Text(frame, Z.fontRow, "accent")
            heading:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -y)
            heading:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.windowPad, -y)
            heading:SetHeight(Z.switchRow)
            heading:SetText(row.section)
            self.headings[#self.headings + 1] = heading
            y = y + Z.switchRow
        end
        local control
        if row.kind == "button" then
            control = Settings.ButtonRow(frame, row)
        elseif row.kind == "stepper" then
            control = Glass.Stepper(frame, row.label, {
                min = row.min, max = row.max, step = row.step, format = Percent, onChange = row.set,
            })
            self.steppers[#self.steppers + 1] = control
            control.get = row.get
        else
            control = Glass.Switch(frame, row.label)
            self.switches[#self.switches + 1] = control
            control.get = row.get
            control.OnChange = row.set
        end
        control:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -y)
        control:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.windowPad, -y)
        y = y + Z.switchRow
    end
    frame:SetHeight(y + Z.windowPad)
    return frame
end

--- Sets every switch and number from the save.
function Settings:Sync()
    for _, switch in ipairs(self.switches) do
        local ok, on = pcall(switch.get)
        switch:SetOn(ok and on)
    end
    for _, stepper in ipairs(self.steppers) do
        local ok, value = pcall(stepper.get)
        if ok then stepper:SetValue(value) end
    end
end

--- Its own window, built and read from the save.
function Settings:Show()
    self:Build()
    self:Sync()
    self.frame:Show()
end

--- Opens Blackthornes UI's page in the one Settings window, or its own
--- window when none of the five addons is loaded.
function Settings:Open()
    if Shared("Open") then
        if self.frame then self.frame:Hide() end
        return
    end
    self:Show()
end

--- /bui: the page opens, or closes when it shows.
function Settings:Toggle()
    if Shared("Toggle") then
        if self.frame then self.frame:Hide() end
        return
    end
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:Show()
    end
end

--- Reads every row again after a change made elsewhere.
function Settings:Refresh()
    if self.frame and self.frame:IsShown() then self:Sync() end
    local drawer = Settings.Drawer()
    local api = drawer and drawer.api
    if api and type(api.Refresh) == "function" then pcall(api.Refresh, api) end
end

--- Signs up our windows for the five's "Window Locations: Set Default".
--- Nothing to do with none of them loaded.
function Settings:JoinSpotReset()
    local hub = rawget(_G, "BlackthornesWindow")
    if type(hub) ~= "table" or type(hub.copies) ~= "table" then return false end
    for _, copy in ipairs(hub.copies) do
        local api = type(copy) == "table" and copy.api
        if type(api) == "table" and type(api.AddSpotReset) == "function"
            and pcall(api.AddSpotReset, "Blackthornes UI", function() ns.ResetSpots() end) then
            return true
        end
    end
    return false
end

function Settings:OnLoad()
    self:Join()
end

-- Every addon is loaded by now, so their shared window hub is there.
function Settings:OnLogin()
    self:JoinSpotReset()
end
