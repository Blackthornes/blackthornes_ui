-- Farmer's readouts: gold an hour and time to the next level, read from
-- Farmer through Read.Call, hidden when Farmer isn't there.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("read_farmer")

local calls = {}
local function Note(what) calls[#calls + 1] = what end
local perHour, summary = 193000, { level = 24, cap = 60, toLevel = 3840 }
local function FakeFarmer()
    return {
        L = setmetatable({ ["Kills & Loot"] = "Kills & Loot" }, { __index = function(_, k) return k end }),
        db = { trackerHidden = false },
        TrackerUI = { PerHour = function() return perHour end },
        XP = { Summary = function() return summary end },
        SettingsUI = { SetTrackerShown = function(_, shown) Note("tracker " .. tostring(shown)) end },
        UI = {
            Show = function() Note("show") end,
            ShowTab = function(_, key) Note("tab " .. key) end,
            Toggle = function() Note("toggle") end,
            BringBackPanels = function() Note("bring back") end,
        },
        Grinding = { SetGives = function(_, gives) Note("gives " .. tostring(gives)) end },
        LevelUp = { IsOn = function() return true end },
        SavedFarms = { On = function() return false end },
        ZoneBoard = { IsOn = function() return true end },
        ZoneBoardUI = { Toggle = function() Note("zone board") end },
        FishingPanel = { Toggle = function() Note("fishing") end },
    }
end

local ns = env.Load(nil, { before = function() _G.BlackthornesFarmer = FakeFarmer() end })
local Readouts, Farmer = ns.Readouts, ns.Read.Farmer
suite.check("Farmer's read file loads", type(Farmer) == "table")

local function Text(key)
    local w = Readouts.widgets[key]
    if not (w and w:IsVisible()) then return nil end
    return env.Plain(w.text._text)
end

suite.check("Farmer is there", Farmer:Present())
suite.check("gold an hour", Text("farmer.hour") == "19g 30s an hour", Text("farmer.hour"))
suite.check("gold an hour is the bar's size (gold today leads)", not Readouts.defs["farmer.hour"].big)
suite.check("time to the next level", Text("farmer.level") == "Level 25 in 1h 04m", Text("farmer.level"))
local levelRaw = Readouts.widgets["farmer.level"].text._text
local white = ns.Theme.Code("text")
suite.check("the time is white, the words keep the bar's color", levelRaw:find(white .. "1h 04m", 1, true) ~= nil
    and not levelRaw:find(white .. "Level", 1, true), levelRaw)
suite.check("a readout's words are the bar's muted color", Readouts.widgets["farmer.level"].text._textColor
    and math.abs(Readouts.widgets["farmer.level"].text._textColor[1] - ns.Theme.colors.barWords[1]) < 1e-6)

perHour = 193042.6
env.Fire("LOOT_CLOSED")
env.RunTimers(1)
suite.check("copper is left off once there is gold", Text("farmer.hour") == "19g 30s an hour", Text("farmer.hour"))
perHour = 4250
env.Fire("CHAT_MSG_MONEY", "You loot 5 Copper")
env.RunTimers(1)
suite.check("under a gold shows silver and copper", Text("farmer.hour") == "42s 50c an hour", Text("farmer.hour"))
perHour = nil
env.Fire("LOOT_CLOSED")
env.RunTimers(1)
suite.check("no rate yet: it says Kills & Loot, still first", Text("farmer.hour") == "Kills & Loot", Text("farmer.hour"))
local list = Readouts.list
local firstFarmer
for _, def in ipairs(list) do if def.group == "farmer" then firstFarmer = def.key; break end end
suite.check("Kills & Loot comes before the level readout", firstFarmer == "farmer.hour", firstFarmer)
local order = {}
for _, def in ipairs(list) do if def.group == "farmer" then order[#order + 1] = def.key end end
suite.check("Farmer's order: Kills & Loot, Rankings, then the level", table.concat(order, ",") == "farmer.hour,farmer.ranks,farmer.level", table.concat(order, ","))
suite.check("Rankings says Farmer's own word", Text("farmer.ranks") == "Rankings", Text("farmer.ranks"))
suite.check("Rankings is white", Readouts.widgets["farmer.ranks"].text._text:find(white, 1, true) == 1)
local rw = Readouts.widgets["farmer.ranks"]
calls = {}
rw:GetScript("OnClick")(rw, "LeftButton")
suite.check("a click on Rankings opens that tab", table.concat(calls, ",") == "show,tab rankings", table.concat(calls, ","))
local w = Readouts.widgets["farmer.hour"]
calls = {}
w:GetScript("OnClick")(w, "LeftButton")
suite.check("with no rate a click still shows or hides Kills & Loot", calls[1] and calls[1]:find("tracker") ~= nil, calls[1])
perHour = 193000
env.Fire("LOOT_CLOSED")
env.RunTimers(1)

summary = { level = 60, cap = 60, toLevel = 100 }
env.Fire("PLAYER_LEVEL_UP", 60)
env.RunTimers(1)
suite.check("at the cap the level readout hides", Text("farmer.level") == nil)
summary = { level = 30, cap = 60 }
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
suite.check("no pace yet: the level readout hides", Text("farmer.level") == nil)
summary = { level = 24, cap = 60, toLevel = 720 }
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
suite.check("twelve minutes to level", Text("farmer.level") == "Level 25 in 12m", Text("farmer.level"))

-- Clicks open what Farmer opens today.
local function Click(key)
    calls = {}
    local w = Readouts.widgets[key]
    w:GetScript("OnClick")(w, "LeftButton")
    return table.concat(calls, ", ")
end
suite.check("gold an hour hides Kills & Loot when it's up", Click("farmer.hour") == "tracker false", table.concat(calls, ", "))
_G.BlackthornesFarmer.db.trackerHidden = true
suite.check("gold an hour brings Kills & Loot back", Click("farmer.hour") == "tracker true", table.concat(calls, ", "))
suite.check("the level opens Grind to 60", Click("farmer.level") == "gives levelup, show, tab grind", table.concat(calls, ", "))
_G.BlackthornesFarmer.LevelUp.IsOn = function() return false end
suite.check("with Grind to 60 off, the level opens the Grind tab", Click("farmer.level") == "show, tab grind", table.concat(calls, ", "))

-- Hovers name the window, in Farmer's own words.
_G.BlackthornesFarmer.L["Kills & Loot"] = "Kills & Beute"
suite.check("the hover is Farmer's own word", Readouts.defs["farmer.hour"].hover() == "Kills & Beute")

-- The windows for the menu.
local labels = {}
for _, w in ipairs(Farmer:Windows()) do labels[#labels + 1] = w.label end
suite.check("Farmer's windows", table.concat(labels, ",") == "Search,Rankings,Grind,Stats,Zone Board,Kills & Beute,Fishing", table.concat(labels, ","))
_G.BlackthornesFarmer.SavedFarms.On = function() return true end
labels = {}
for _, w in ipairs(Farmer:Windows()) do labels[#labels + 1] = w.label end
suite.check("Farms shows when it's on", table.concat(labels, ",") == "Search,Rankings,Grind,Farms,Stats,Zone Board,Kills & Beute,Fishing", table.concat(labels, ","))
calls = {}
Farmer:Windows()[2].open()
suite.check("a window opens on its tab", table.concat(calls, ", ") == "show, tab rankings", table.concat(calls, ", "))

-- A Summary that raises (a dungeon's secret values) hides only that one.
_G.BlackthornesFarmer.XP.Summary = function() error("secret") end
env.Fire("PLAYER_XP_UPDATE", "player")
env.RunTimers(1)
suite.check("a raising summary hides the level", Text("farmer.level") == nil)
suite.check("gold an hour stays", Text("farmer.hour") ~= nil)

-- No Farmer: no Farmer group at all, and it shows once Farmer is there.
local ns2 = env.Load()
local R2 = ns2.Readouts
local function Text2(key)
    local w = R2.widgets[key]
    if not (w and w:IsVisible()) then return nil end
    return env.Plain(w.text._text)
end
suite.check("no Farmer: not there", not ns2.Read.Farmer:Present())
suite.check("no Farmer: no readouts", Text2("farmer.hour") == nil and Text2("farmer.level") == nil)
local lines = 0
for _, line in ipairs(R2.dividers) do if line:IsVisible() then lines = lines + 1 end end
suite.check("no Farmer: no group line", lines == 0, lines)
suite.check("no Farmer: no windows", #ns2.Read.Farmer:Windows() == 0)
perHour, summary = 193000, { level = 24, cap = 60, toLevel = 3840 }
_G.BlackthornesFarmer = FakeFarmer()
env.Fire("LOOT_CLOSED")
env.RunTimers(1)
suite.check("Farmer later: shown on the next loot", Text2("farmer.hour") == "19g 30s an hour", Text2("farmer.hour"))

suite.done()
