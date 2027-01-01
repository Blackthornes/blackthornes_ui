-- Settings: Blackthornes UI's page in the five addons' one Settings window,
-- or with none of them loaded its own glass window: Show the Bar, Unlock
-- Bar and Bar Location, one switch per readout, Use the Game's Auction
-- House, Open on the Last Tab and Window Size. /bui and the emblem menu open it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("settings")

-- Farmer with its numbers; the other four only loaded, so each readout has
-- its switch (a readout's switch shows while its addon is loaded).
local function Farmer()
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        TrackerUI = { PerHour = function() return 193000 end },
        XP = { Summary = function() return { level = 24, cap = 60, toLevel = 3840 } end },
    }
    for _, name in ipairs({ "BlackthornesTS", "BlackthornesEquipment", "BlackthornesPets", "BlackthornesButler" }) do
        _G[name] = {}
    end
end
local ns = env.Load(nil, { before = Farmer })
local Settings, Glass, Bar, Readouts = ns.Settings, ns.Glass, ns.Bar, ns.Readouts
local db = ns.DB()

suite.check("a fresh save shows the bar", db.bar.shown == true)
local anyHidden = false
for _ in pairs(db.bar.hidden) do anyHidden = true end
suite.check("a fresh save shows every readout", not anyHidden)
suite.check("a fresh save uses our auction house", db.useGameAH == false)

-- /bui opens the window.
ns.HandleSlash("")
local frame = Settings.frame
suite.check("/bui opens Settings", frame and frame:IsVisible())
suite.check("the window names itself in its top left", env.HasText(frame, "Blackthornes UI"))
local labels = {}
for _, s in ipairs(Settings.switches) do labels[#labels + 1] = env.Plain(s.label._text) end
local all = table.concat(labels, "|")
suite.check("Show the Bar is first", labels[1] == "Show the Bar:", labels[1])
suite.check("Unlock Bar right under it", labels[2] == "Unlock Bar:", labels[2])
suite.check("Unlock Bar starts off", not Settings.switches[2]:IsOn() and db.bar.unlocked == false)
-- Bar Location: a button row under Unlock Bar, the button saying what it does.
local locationRow
for _, child in ipairs({ frame:GetChildren() }) do
    if child.button and child.label and env.Plain(child.label._text) == "Bar Location:" then locationRow = child end
end
suite.check("a Bar Location row in its own window", locationRow ~= nil)
suite.check("its button says Set Default", locationRow
    and env.Plain(locationRow.button.label._text) == "Set Default")
suite.check("under Unlock Bar", locationRow and Settings.switches[2]:GetTop() > locationRow:GetTop()
    and locationRow:GetTop() > Settings.switches[3]:GetTop())
suite.check("a switch per readout", all:find("Kills & Loot:", 1, true) and all:find("Grind to 60:", 1, true)
    and all:find("Goblin Gold:", 1, true) and all:find("Craft Queue:", 1, true) and all:find("Sales:", 1, true)
    and all:find("My Gear:", 1, true) and all:find("Pet:", 1, true) and all:find("Butler:", 1, true), all)
suite.check("the auction house switches are last", labels[#labels - 1] == "Use the Game's Auction House:"
    and labels[#labels] == "Open on the Last Tab:", labels[#labels])
local heading = Settings.headings and Settings.headings[1]
suite.check("its own window heads the readout switches with Show on the Bar:",
    heading ~= nil and env.Plain(heading._text) == "Show on the Bar:", heading and heading._text)
suite.check("the heading sits between Bar Location and the first readout switch", heading and locationRow
    and locationRow:GetTop() > heading:GetTop() and heading:GetTop() > Settings.switches[3]:GetTop())
suite.check("and does not lie over that switch", heading
    and heading:GetBottom() >= Settings.switches[3]:GetTop() - 0.01)
suite.check("and the auction house rows with Auction House", #Settings.headings == 2
    and env.Plain(Settings.headings[2]._text) == "Auction House", #Settings.headings)
local sizeRow = Settings.steppers[1]
suite.check("Window Size last, under the auction house switches", #Settings.steppers == 1
    and env.Plain(sizeRow.label._text) == "Window Size:"
    and sizeRow:GetTop() <= Settings.switches[#Settings.switches]:GetBottom() + 0.01)
suite.check("inside the window", sizeRow:GetBottom() > frame:GetBottom())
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
local kl = Find("Kills & Loot:")
suite.check("Kills & Loot starts on", kl:IsOn())
kl:GetScript("OnClick")(kl)
suite.check("off hides that readout at once", not Shown("farmer.hour"))
suite.check("and leaves the rest", Shown("farmer.level"))
suite.check("saved by its key", db.bar.hidden["farmer.hour"] == true)
kl:GetScript("OnClick")(kl)
suite.check("on shows it again", Shown("farmer.hour") and db.bar.hidden["farmer.hour"] == nil)

-- The auction house switch.
local ah = Find("Use the Game's Auction House:")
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

-- No See-Through on the bar or our auction house (the owner, 2026-12-10:
-- it is for the windows used out in the world).
suite.check("no See-Through gem on the bar", ns.Bar.seeGem == nil and ns.Bar.see == nil)
for _, switch in ipairs(Settings.switches) do
    suite.check("no See-Through row: " .. env.Plain(switch.label._text),
        not env.Plain(switch.label._text):find("See", 1, true))
end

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
    function kit:Button(label, hover, text, onClick)
        rows[#rows + 1] = { kind = "button", label = label, hover = hover, text = text, click = onClick }
    end
    function kit:Stepper(label, hover, opts, get, set)
        rows[#rows + 1] = { kind = "stepper", label = label, hover = hover, opts = opts, get = get, set = set }
    end
    entry.page("settings", kit)
    local list = {}
    for _, row in ipairs(rows) do list[#list + 1] = row.kind .. ":" .. row.label end
    local all = table.concat(list, "|")
    suite.check("Show the Bar first", list[1] == "switch:Show the Bar:", all)
    suite.check("then Unlock Bar", list[2] == "switch:Unlock Bar:", all)
    suite.check("then Bar Location, a Set Default button", list[3] == "button:Bar Location:"
        and rows[3].text == "Set Default", all)
    suite.check("Bar Location's hover", rows[3].hover == "Puts the bar back where it started.")
    suite.check("a switch per readout", all:find("switch:Kills & Loot:", 1, true) ~= nil, all)
    suite.check("the auction house last, under its own heading",
        list[#list - 3] == "section:Auction House" and list[#list - 2] == "switch:Use the Game's Auction House:"
            and list[#list - 1] == "switch:Open on the Last Tab:" and list[#list] == "stepper:Window Size:", all)
    local size = rows[#rows]
    suite.check("Window Size starts at 100%", size.get() == 100 and size.opts.format(100) == "100%")
    size.set(70)
    suite.check("and keeps what is picked", ns3.DB().auctionHouseSize == 70 and size.get() == 70)
    size.set(100)
    suite.check("no See-Through row", not all:find("See", 1, true), all)
    local headingAt, firstReadout
    for i, text in ipairs(list) do
        if text == "section:Show on the Bar:" then headingAt = i end
        if not firstReadout and i > 3 and text:find("^switch:") then firstReadout = i end
    end
    suite.check("Show on the Bar: heads the readout switches",
        headingAt ~= nil and firstReadout == headingAt + 1, all)
    local hovers = false
    for _, row in ipairs(rows) do if row.kind == "switch" and row.hover then hovers = true end end
    suite.check("no hover words on the switches", not hovers)
    rows[2].set(true)
    suite.check("Unlock Bar on unlocks the bar", ns3.DB().bar.unlocked == true and ns3.Bar.mover:IsVisible())
    rows[2].set(false)
    suite.check("off locks it", ns3.DB().bar.unlocked == false and not ns3.Bar.mover:IsVisible())
    ns3.DB().bar.spot, ns3.DB().bar.width = { "TOPLEFT", "TOPLEFT", 40, -300 }, 900
    rows[3].click()
    suite.check("Set Default clears the bar's spot and length",
        ns3.DB().bar.spot == nil and ns3.DB().bar.width == nil)
    rows[1].set(false)
    suite.check("Show the Bar off hides it", ns3.DB().bar.shown == false and not ns3.Bar.frame:IsVisible())
    rows[1].set(true)

end

suite.done()
