-- Settings and switches to the house standard: every switch label in Buy's
-- Filter menu ends in a colon (in each language's own way), the Filter menu
-- closes on Search, Bar Location: wears the switches' label color, and a
-- readout gets a switch only while its addon is loaded.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("settings_labels")

local function Words() return setmetatable({}, { __index = function(_, k) return k end }) end
local function Sisters()
    _G.BlackthornesFarmer = {
        L = Words(),
        TrackerUI = { PerHour = function() return 193000 end },
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3840 } end },
    }
    _G.BlackthornesEquipment = {
        L = Words(),
        UI = { ReadBags = function() return {} end },
        Compare = { IsUpgrade = function() return false end },
    }
end

local function Labels(ns)
    local out = {}
    for _, row in ipairs(ns.Settings.Rows()) do out[row.label] = true end
    return out
end

local function Run(locale, colon)
    local ns = env.Load(locale, { before = function()
        fake.Install(env)
        Sisters()
    end })
    local Buy, L = ns.AuctionBuy, ns.L
    local tag = locale or "enUS"
    fake.Open()
    env.RunTimers(1)
    Buy.filterButton:GetScript("OnClick")(Buy.filterButton, "LeftButton")
    suite.check(tag .. ": the Filter menu opens", Buy.menu:IsShown())
    local switches = { Buy.upgradesSwitch }
    for _, s in ipairs(Buy.switches) do switches[#switches + 1] = s end
    suite.check(tag .. ": Upgrades Only and the game's switches are there", Buy.upgradesSwitch ~= nil and #switches >= 9,
        #switches)
    for _, s in ipairs(switches) do
        local text = env.Plain(s.label._text)
        suite.check(tag .. ": " .. text .. " ends in a colon", text:sub(-#colon) == colon, text)
    end
    local upgrades = Buy.upgradesSwitch and env.Plain(Buy.upgradesSwitch.label._text) or ""
    suite.check(tag .. ": Upgrades Only keeps its words", upgrades == L["Upgrades Only"] .. colon, upgrades)

    -- Search closes the menu, so it never covers the prices it found.
    Buy.searchButton:GetScript("OnClick")(Buy.searchButton, "LeftButton")
    suite.check(tag .. ": Search closes the Filter menu", not Buy.menu:IsShown())
    fake.Close()
    return ns
end

local ns = Run(nil, ":")
Run("deDE", ":")
Run("frFR", " :")
Run("zhCN", "：")

-- Its own Settings window: Bar Location: wears the switches' color.
ns = env.Load(nil, { before = Sisters })
local Settings = ns.Settings
Settings:Show()
local row
for _, child in ipairs({ Settings.frame:GetChildren() }) do
    if child.button and child.label and env.Plain(child.label._text) == "Bar Location:" then row = child end
end
local function Color(fs) return table.concat({ fs:GetTextColor() }, ",") end
suite.check("a Bar Location row", row ~= nil)
suite.check("Bar Location: wears the switch labels' color",
    row and Color(row.label) == Color(Settings.switches[1].label), row and Color(row.label))

-- A readout's switch shows only while its addon is loaded.
local labels = Labels(ns)
suite.check("Farmer loaded: its switches show", labels["Kills & Loot:"] and labels["Rankings:"] and labels["Grind to 60:"])
suite.check("Equipment loaded: My Gear: shows", labels["My Gear:"])
suite.check("no Tradeskills: none of its switches", not labels["Goblin Gold:"] and not labels["Craft Queue:"]
    and not labels["Sales:"])
suite.check("no Pets: no Pet:", not labels["Pet:"])
suite.check("no Butler: no Butler:", not labels["Butler:"])
suite.check("the bar's own switches stay", labels["Show the Bar:"] and labels["Unlock Bar:"]
    and labels["Use the Game's Auction House:"])

-- A readout switched off stays off in the save while its addon is away.
ns.DB().bar.hidden["butler.jobs"] = true
Settings.Rows()
suite.check("a hidden readout's save is left alone", ns.DB().bar.hidden["butler.jobs"] == true)

suite.done()
