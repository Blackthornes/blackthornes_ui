-- "Window Locations: Set Default" (on the five addons' All Addons page)
-- put back every window but ours. Each addon signs up what puts its own
-- windows back (SharedWindow.AddSpotReset on the shared _G.BlackthornesWindow);
-- Blackthornes UI never did, so our auction house and our Settings window
-- stayed where they were dragged.
--
-- Steps: drag our auction house and our Settings window, then click Set
-- Default on Window Locations. Expected: both back in their first spots,
-- their kept spots gone. Got: both stay.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("window_spots")

-- The five's shared window hub, as their UI/SharedWindow.lua keeps it.
local function Hub()
    local hub = { entries = {}, copies = {} }
    local api = {}
    function api.AddSpotReset(name, fn)
        if type(name) ~= "string" or type(fn) ~= "function" then return end
        hub.spotResets = hub.spotResets or {}
        hub.spotResets[name] = fn
    end
    hub.copies[1] = { version = 19, api = api }
    return hub
end

-- Window Locations: Set Default, as SharedWindow.ResetAllSpots runs it.
local function SetDefault(hub)
    for _, fn in pairs(hub.spotResets or {}) do pcall(fn) end
end

-- Where `frame` stands on the screen: its left and top, rounded.
local function Point(frame)
    local left, bottom, _, height = env.Rect(frame)
    if not left then return "nowhere" end
    return math.floor(left + 0.5) .. " " .. math.floor(bottom + height + 0.5)
end

-- Drags `frame` to a new spot, as a drag ends.
local function Drag(frame, x, y)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
    frame:GetScript("OnDragStop")(frame)
end

local hub = Hub()
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesWindow = hub
end })
suite.check("Blackthornes UI signs up its windows", hub.spotResets and type(hub.spotResets["Blackthornes UI"]) == "function")

fake.Open()
local house = ns.AuctionWindow.frame
local houseFirst = Point(house)
ns.Settings:Show()
local settings = ns.Settings.frame
local settingsFirst = Point(settings)
Drag(house, 300, 100)
Drag(settings, -200, -50)
suite.check("both spots are kept", ns.DB().windowSpots.auctionHouse ~= nil and ns.DB().windowSpots.settings ~= nil)
suite.check("both moved", Point(house) ~= houseFirst and Point(settings) ~= settingsFirst)

SetDefault(hub)
suite.check("our auction house is back where it started", Point(house) == houseFirst, Point(house) .. " / " .. houseFirst)
suite.check("our Settings window is back where it started", Point(settings) == settingsFirst,
    Point(settings) .. " / " .. settingsFirst)
suite.check("their kept spots are gone", next(ns.DB().windowSpots) == nil)
suite.check("the save keeps its windowSpots table", type(ns.DB().windowSpots) == "table")
suite.check("other settings stay", ns.DB().bar.shown ~= false and ns.DB().useGameAH == false)

-- Shown again, they stay in their first spots.
settings:Hide()
settings:Show()
fake.Close()
env.RunTimers(1)
fake.Open()
suite.check("our auction house opens in its first spot", Point(house) == houseFirst, Point(house))

-- A window not built yet this session: its kept spot goes too.
fake.Close()
env.RunTimers(1)
local saved = { windowSpots = { settings = { "CENTER", "CENTER", 120, 80 }, auctionHouse = { "TOPLEFT", "TOPLEFT", 10, -10 } } }
local hub2 = Hub()
local ns2 = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesWindow = hub2
    _G.BlackthornesUIDB = saved
end })
SetDefault(hub2)
suite.check("spots of windows not built yet go too", next(ns2.DB().windowSpots) == nil)
ns2.Settings:Show()
suite.check("and the Settings window opens in its first spot", Point(ns2.Settings.frame) == settingsFirst,
    Point(ns2.Settings.frame))

-- None of the five loaded: no hub, nothing signed up, no error.
_G.BlackthornesWindow = nil
local ns3 = env.Load(nil, { before = function() fake.Install(env) end })
suite.check("without the five it loads as before", ns3.Settings ~= nil and rawget(_G, "BlackthornesWindow") == nil)

suite.done()
