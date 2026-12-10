--------------------------------------------------------------------------------
-- Settings: Blackthornes UI's page in the five addons' one Settings window
-- (the owner, 2026-12-10: "build it that way for consistency"). With none of
-- them loaded, a glass window of its own instead. /bui and the emblem
-- menu's Settings row open it.
--
--   Show the Bar:                  db.bar.shown (true)
--   See-Through:                   db.seeThrough.bar (0 Off to 3 Most)
--   one switch per readout         db.bar.hidden[readoutKey] (nil = shown)
--   Use the Game's Auction House:  db.useGameAH (false; our auction house
--                                  reads it)
--   See-Through:                   db.seeThrough.auction (0 Off to 3 Most)
--
-- The one window is the five's (their UI/OneSettings.lua, shared through
-- _G.BlackthornesOneSettings). This addon joins it as an entry with one
-- page, built with the drawing copy's own rows, and opens it through the
-- copy that draws it. Nothing in the five changes.
--
-- Its own window's spot is kept as db.windowSpots.settings. Never rename
-- these keys.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Settings = ns.NewModule("Settings")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes

Settings.switches = {}
Settings.picks = {}

local NAME = "BlackthornesUISettings"
--- Its key and place in the one Settings window's left column (after the
--- five addons, 1 to 5).
Settings.KEY, Settings.ORDER, Settings.PAGE = "ui", 6, "settings"

local function DB() return ns.DB() end

local function See(key)
    if key == "bar" then return ns.Bar and ns.Bar.see end
    return ns.AuctionWindow and ns.AuctionWindow.see
end

--- A See-Through row for the panel `key`.
local function SeeThroughRow(key, lineBefore, section)
    return {
        kind = "pick",
        label = L["See-Through:"],
        lineBefore = lineBefore,
        section = section,
        get = function()
            local level = tonumber(DB().seeThrough[key])
            return Glass.SEE_THROUGH[level or 0] and level or 0
        end,
        set = function(level)
            local unit = See(key)
            if unit then
                unit:SetLevel(level)
            elseif level == 0 or Glass.SEE_THROUGH[level] then
                DB().seeThrough[key] = level
            end
        end,
    }
end

--- The choices on a See-Through row, Off to Most.
function Settings.SeeThroughChoices()
    local names = Glass.SeeThroughNames()
    local list = {}
    for level = 0, #Glass.SEE_THROUGH do list[#list + 1] = { text = names[level], value = level } end
    return list
end

-- Each row: a switch, or a pick ("pick"); its label, how it reads the save
-- and what a change does.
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
        SeeThroughRow("bar"),
    }
    local readouts = ns.Readouts and ns.Readouts.list or {}
    local first = true
    for _, def in ipairs(readouts) do
        if def.label then
            local key = def.key
            rows[#rows + 1] = {
                label = def.label,
                lineBefore = first,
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
        get = function() return DB().useGameAH == true end,
        set = function(on)
            DB().useGameAH = on
            local AH = ns.AuctionHouse
            if AH and AH.Apply then pcall(AH.Apply, AH) end
        end,
    }
    rows[#rows + 1] = SeeThroughRow("auction")
    return rows
end
Settings.Rows = Rows

--------------------------------------------------------------------------------
-- The page in the one Settings window
--------------------------------------------------------------------------------

--- Builds the page with the one window's own rows (`kit`, from the copy
--- that draws it).
function Settings.BuildPage(kit)
    for _, row in ipairs(Rows()) do
        if row.section then
            kit:Section(row.section)
        elseif row.lineBefore then
            kit:Space(10)
        end
        if row.kind == "pick" then
            kit:Pick(row.label, nil, Settings.SeeThroughChoices(), row.get, row.set)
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

--- A label on the left and a choice of short words on the right, one
--- picked. control:SetValue(value) picks one quietly; a click picks one and
--- calls control.OnChange(value).
local function Pick(parent, label, choices)
    local control = CreateFrame("Frame", nil, parent)
    control:SetHeight(Z.switchRow)
    control.buttons = {}
    local x = 0
    for i = #choices, 1, -1 do
        local choice = choices[i]
        local button = Glass.Button(control, choice.text, {
            height = Z.pickHeight, size = Z.fontSmall,
            onClick = function()
                control:SetValue(choice.value)
                if control.OnChange then control.OnChange(choice.value) end
            end,
        })
        button:SetPoint("RIGHT", control, "RIGHT", -x, 0)
        x = x + button:GetWidth() + Z.pickGap
        control.buttons[#control.buttons + 1] = { button = button, value = choice.value }
    end
    local text = Glass.Text(control, Z.fontRow, "text")
    text:SetPoint("LEFT", control, "LEFT", 0, 0)
    text:SetPoint("RIGHT", control, "RIGHT", -(x + Z.rowPad), 0)
    text:SetWordWrap(true)
    text:SetText(label)
    control.label = text

    function control:SetValue(value)
        self.value = value
        for _, entry in ipairs(self.buttons) do entry.button:SetPicked(entry.value == value) end
    end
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
        local control
        if row.kind == "pick" then
            control = Pick(frame, row.label, Settings.SeeThroughChoices())
            self.picks[#self.picks + 1] = control
        else
            control = Glass.Switch(frame, row.label)
            self.switches[#self.switches + 1] = control
        end
        control:SetPoint("TOPLEFT", frame, "TOPLEFT", Z.windowPad, -y)
        control:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Z.windowPad, -y)
        control.get = row.get
        control.OnChange = row.set
        y = y + Z.switchRow
    end
    frame:SetHeight(y + Z.windowPad)
    return frame
end

--- Sets every switch and pick from the save.
function Settings:Sync()
    for _, switch in ipairs(self.switches) do
        local ok, on = pcall(switch.get)
        switch:SetOn(ok and on)
    end
    for _, pick in ipairs(self.picks) do
        local ok, value = pcall(pick.get)
        pick:SetValue(ok and value or 0)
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

--- Reads every row again after a change made elsewhere (a See-Through
--- gem).
function Settings:Refresh()
    if self.frame and self.frame:IsShown() then self:Sync() end
    local drawer = Settings.Drawer()
    local api = drawer and drawer.api
    if api and type(api.Refresh) == "function" then pcall(api.Refresh, api) end
end

function Settings:OnLoad()
    self:Join()
end
