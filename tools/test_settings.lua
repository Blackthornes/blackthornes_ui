-- Settings: Blackthornes UI's page in the five addons' one Settings window,
-- or with none of them loaded its own glass window: Show the Bar and
-- See-Through, one switch per readout, Use the Game's Auction House and its
-- See-Through. /bui and the emblem menu open it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("settings")

local function Farmer()
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        TrackerUI = { PerHour = function() return 193000 end },
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3840 } end },
    }
end
local ns = env.Load(nil, { before = Farmer })
local Settings, Glass, Bar, Readouts = ns.Settings, ns.Glass, ns.Bar, ns.Readouts
local db = ns.DB()

suite.check("a fresh save shows the bar", db.bar.shown == true)
local anyHidden = false
for _ in pairs(db.bar.hidden) do anyHidden = true end
suite.check("a fresh save shows every readout", not anyHidden)
suite.check("a fresh save uses our auction house", db.useGameAH == false)

-- The switch.
local changed
local switch = Glass.Switch(UIParent, "Test Switch:")
switch.OnChange = function(on) changed = on end
switch:SetOn(true)
suite.check("a switch turned on is on", switch:IsOn() == true)
suite.check("setting it doesn't call OnChange", changed == nil)
switch:GetScript("OnClick")(switch)
suite.check("a click turns it off", switch:IsOn() == false and changed == false)
switch:GetScript("OnClick")(switch)
suite.check("a click turns it on again", switch:IsOn() == true and changed == true)
suite.check("the label is on the switch", env.Plain(switch.label._text) == "Test Switch:")

-- /bui opens the window.
ns.HandleSlash("")
local frame = Settings.frame
suite.check("/bui opens Settings", frame and frame:IsVisible())
suite.check("the window names itself in its top left", env.HasText(frame, "Blackthornes UI"))
local labels = {}
for _, s in ipairs(Settings.switches) do labels[#labels + 1] = env.Plain(s.label._text) end
local all = table.concat(labels, "|")
suite.check("Show the Bar is first", labels[1] == "Show the Bar:", labels[1])
suite.check("a switch per readout", all:find("Kills & Loot:", 1, true) and all:find("Grind to 60:", 1, true)
    and all:find("Goblin Gold:", 1, true) and all:find("Craft Queue:", 1, true) and all:find("Sales:", 1, true)
    and all:find("My Gear:", 1, true) and all:find("Pet:", 1, true) and all:find("Butler:", 1, true), all)
suite.check("the auction house switch is last", labels[#labels] == "Use the Game's Auction House:", labels[#labels])
for _, text in ipairs(labels) do
    suite.check(text .. " ends in a colon", text:sub(-1) == ":")
end

local function Find(label)
    for _, s in ipairs(Settings.switches) do
        if env.Plain(s.label._text) == label then return s end
    end
end

-- Show the Bar.
local barSwitch = Find("Show the Bar:")
suite.check("Show the Bar starts on", barSwitch:IsOn())
barSwitch:GetScript("OnClick")(barSwitch)
suite.check("off hides the bar", not Bar.frame:IsVisible() and db.bar.shown == false)

-- It stays off after a reload.
local saved = _G.BlackthornesUIDB
local ns2 = env.Load(nil, { before = function() Farmer(); _G.BlackthornesUIDB = saved end })
suite.check("off stays off after a reload", ns2.DB().bar.shown == false and not ns2.Bar.frame:IsVisible())
ns2.DB().bar.shown = true
ns2.Bar:Apply()

-- One readout off.
ns = ns2
Settings, Readouts, db = ns2.Settings, ns2.Readouts, ns2.DB()
Readouts:RefreshAll()
local function Shown(key) local w = Readouts.widgets[key]; return w and w:IsVisible() end
suite.check("both Farmer readouts show", Shown("farmer.hour") and Shown("farmer.level"))
Settings:Toggle()
local kl
for _, s in ipairs(Settings.switches) do
    if env.Plain(s.label._text) == "Kills & Loot:" then kl = s end
end
suite.check("Kills & Loot starts on", kl:IsOn())
kl:GetScript("OnClick")(kl)
suite.check("off hides that readout at once", not Shown("farmer.hour"))
suite.check("and leaves the rest", Shown("farmer.level"))
suite.check("saved by its key", db.bar.hidden["farmer.hour"] == true)
kl:GetScript("OnClick")(kl)
suite.check("on shows it again", Shown("farmer.hour") and db.bar.hidden["farmer.hour"] == nil)

-- The auction house switch.
local ah
for _, s in ipairs(Settings.switches) do
    if env.Plain(s.label._text) == "Use the Game's Auction House:" then ah = s end
end
suite.check("Use the Game's Auction House starts off", not ah:IsOn())
ah:GetScript("OnClick")(ah)
suite.check("on saves it", db.useGameAH == true)
ah:GetScript("OnClick")(ah)

-- The window's spot is kept after a drag.
local win = Settings.frame
win:GetScript("OnDragStart")(win)
win:ClearAllPoints()
win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 120, -80)
win:GetScript("OnDragStop")(win)
local spot = db.windowSpots.settings
suite.check("the spot is saved after a drag", spot and spot[1] == "TOPLEFT" and spot[3] == 120 and spot[4] == -80,
    spot and table.concat({ tostring(spot[1]), tostring(spot[2]), tostring(spot[3]), tostring(spot[4]) }, " "))

-- See-Through picks, one for the bar and one for the auction house.
suite.check("two See-Through picks", #Settings.picks == 2
    and env.Plain(Settings.picks[1].label._text) == "See-Through:"
    and env.Plain(Settings.picks[2].label._text) == "See-Through:")
local barPick = Settings.picks[1]
local words = {}
for _, entry in ipairs(barPick.buttons) do words[entry.value + 1] = env.Plain(entry.button.label._text) end
suite.check("Off, Some, More, Most", table.concat(words, "|") == "Off|Some|More|Most", table.concat(words, "|"))
suite.check("Off is picked on a fresh save", barPick.value == 0)
local function Choice(pick, value)
    for _, entry in ipairs(pick.buttons) do
        if entry.value == value then return entry.button end
    end
end
Choice(barPick, 3):GetScript("OnClick")(Choice(barPick, 3))
suite.check("a click on Most saves it for the bar", db.seeThrough.bar == 3 and barPick.value == 3)
suite.check("the bar thins at once", ns.Bar.see.strength == 0.15)
suite.check("the auction house keeps its own", db.seeThrough.auction == 0)
local ahPick = Settings.picks[2]
Choice(ahPick, 1):GetScript("OnClick")(Choice(ahPick, 1))
suite.check("Some saves for the auction house", db.seeThrough.auction == 1)
ns.Bar.seeGem:GetScript("OnClick")(ns.Bar.seeGem)
suite.check("the bar's gem moves the bar's pick", db.seeThrough.bar == 0 and barPick.value == 0)
ns.Bar.seeGem:GetScript("OnClick")(ns.Bar.seeGem)
suite.check("and back to Most", db.seeThrough.bar == 3 and barPick.value == 3)
suite.check("the label wraps beside the choices", barPick.label._wordWrap == true)

-- The close gem.
win.close:GetScript("OnClick")(win.close)
suite.check("the close gem closes it", not win:IsVisible())

-- The one Settings window: with one of the five addons loaded, this page
-- joins it beside theirs, and /bui and the menu open it there.
do
    local calls = {}
    local function Api(name)
        return {
            Open = function(_, addon, page) calls[#calls + 1] = name .. " Open " .. addon .. " " .. page end,
            Toggle = function(_, addon, page) calls[#calls + 1] = name .. " Toggle " .. addon .. " " .. page end,
            Refresh = function() calls[#calls + 1] = name .. " Refresh" end,
        }
    end
    local hub = { entries = {}, copies = {
        { version = 3, api = Api("old") }, { version = 4, api = Api("first") }, { version = 4, api = Api("second") },
    } }
    local ns3 = env.Load(nil, { before = function() Farmer(); _G.BlackthornesOneSettings = hub end })
    local entry = hub.entries.ui
    suite.check("it joins the one window", entry ~= nil and entry.name == "Blackthornes UI")
    suite.check("after the five addons", entry.order == 6)
    suite.check("with the emblem", tostring(entry.icon):find("emblem", 1, true) ~= nil)
    suite.check("one page, Settings", #entry.pages == 1 and entry.pages[1].key == "settings"
        and entry.pages[1].text == "Settings")
    suite.check("nothing of the five's shared choices", entry.db == nil and entry.get == nil and entry.write == nil)

    ns3.HandleSlash("")
    suite.check("/bui opens it in the copy that draws it (highest, first on a tie)",
        calls[#calls] == "first Toggle ui settings", calls[#calls])
    suite.check("and not its own window", not (ns3.Settings.frame and ns3.Settings.frame:IsVisible()))
    ns3.Settings:Open()
    suite.check("the menu opens it there too", calls[#calls] == "first Open ui settings", calls[#calls])

    -- The page, built with the one window's own rows.
    local rows = {}
    local kit = {}
    function kit:Section(text) rows[#rows + 1] = { kind = "section", label = text } end
    function kit:Space() end
    function kit:Switch(label, hover, get, set)
        rows[#rows + 1] = { kind = "switch", label = label, hover = hover, get = get, set = set }
    end
    function kit:Pick(label, hover, choices, get, set)
        rows[#rows + 1] = { kind = "pick", label = label, hover = hover, choices = choices, get = get, set = set }
    end
    entry.page("settings", kit)
    local list = {}
    for _, row in ipairs(rows) do list[#list + 1] = row.kind .. ":" .. row.label end
    local all = table.concat(list, "|")
    suite.check("Show the Bar, then its See-Through", list[1] == "switch:Show the Bar:" and list[2] == "pick:See-Through:", all)
    suite.check("a switch per readout", all:find("switch:Kills & Loot:", 1, true) ~= nil, all)
    suite.check("the auction house last, under its own heading",
        list[#list - 2] == "section:Auction House" and list[#list - 1] == "switch:Use the Game's Auction House:"
        and list[#list] == "pick:See-Through:", all)
    local hovers = false
    for _, row in ipairs(rows) do if row.hover then hovers = true end end
    suite.check("no hover words", not hovers)
    local barRow, ahRow = rows[2], rows[#rows]
    local names = {}
    for _, choice in ipairs(barRow.choices) do names[#names + 1] = choice.text .. "=" .. choice.value end
    suite.check("Off to Most", table.concat(names, " ") == "Off=0 Some=1 More=2 Most=3", table.concat(names, " "))
    suite.check("Off on a fresh save", barRow.get() == 0)
    barRow.set(2)
    suite.check("a pick saves the bar's level", ns3.DB().seeThrough.bar == 2 and barRow.get() == 2)
    suite.check("and thins the bar", ns3.Bar.see.strength == 0.3)
    ahRow.set(3)
    suite.check("the auction house's pick saves its own", ns3.DB().seeThrough.auction == 3 and ahRow.get() == 3)
    rows[1].set(false)
    suite.check("Show the Bar off hides it", ns3.DB().bar.shown == false and not ns3.Bar.frame:IsVisible())
    rows[1].set(true)

    -- A gem changes the level: the page reads it again.
    ns3.Bar.seeGem:GetScript("OnClick")(ns3.Bar.seeGem)
    suite.check("a gem asks the page to read again", calls[#calls] == "first Refresh", calls[#calls])
    _G.BlackthornesOneSettings = nil
end

suite.done()
