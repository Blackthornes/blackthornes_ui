-- Tradeskills' Auction House tab while ours is open. At the auction house
-- Tradeskills' window wears a row of tabs that starts with Auction House,
-- which holds its drawer. Ours stands in for the drawer, so that tab showed
-- empty (the owner, 2026-12-10: "Get rid of the Auction House tab there").
-- While ours is open the tab is off the row, the tabs after it close up, and
-- the window opens on another tab. Nothing in Tradeskills changes: once ours
-- steps aside, all is as it was.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_tstab")

-- Tradeskills' window as UI/Main.lua has it: built on first open, its
-- auction house row made by Widgets.CreateTabStrip (each tab at its `left`,
-- a tab marked right flush with the row's right end, strip:Select hanging
-- every tab again from its `left`), and TSTabs:Settle picking Auction House
-- as the one window docks there.
local GAP, ROOM = 3, 700
local function MakeStrip(parent, defs)
    local strip = env.New("Frame", parent)
    strip.tabs = {}
    local x = 0
    for index, def in ipairs(defs) do
        local button = env.New("Button", strip)
        button.key, button.right = def.key, def.right or false
        button.left, button.span = x, def.width - GAP
        button:SetWidth(button.span)
        button:SetHeight(24)
        x = x + def.width
        strip.tabs[index] = button
    end
    local right = ROOM
    for index = #strip.tabs, 1, -1 do
        local button = strip.tabs[index]
        if button.right then
            right = right - button.span
            button.left = right
            right = right - GAP
        end
    end
    strip:SetWidth(ROOM)
    strip:SetHeight(24)
    function strip:Select(key)
        self.selected = key
        for _, button in ipairs(self.tabs) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self, "TOPLEFT", button.left, button.key == key and 4 or 0)
        end
    end
    return strip
end

local ts, UI, TSTabs
local selects = {}
local function NewTradeskills()
    ts = { L = setmetatable({}, { __index = function(_, key) return key end }), db = {} }
    TSTabs = { atAuction = false }
    function TSTabs.DockTab(key) return key == "auctionhouse" or key == "crafting" end
    UI = {
        tabs = {
            prices = { key = "prices" }, profit = { key = "profit" }, queue = { key = "queue" },
            deals = { key = "deals" }, settings = { key = "settings", opensWindow = function() end },
            auctionhouse = { key = "auctionhouse" }, crafting = { key = "crafting" },
        },
        MOVED_TABS = { stats = "prices" },
    }
    function UI:Build()
        if self.window then return end
        self.window = env.New("Frame", UIParent)
        self.ahTabStrip = MakeStrip(self.window, {
            { key = "auctionhouse", width = 110 }, { key = "prices", width = 70 },
            { key = "profit", width = 70 }, { key = "queue", width = 70 },
            { key = "deals", width = 70 }, { key = "settings", width = 80, right = true },
        })
    end
    function UI:SelectTab(key)
        key = self.MOVED_TABS[key] or key
        local tab = self.tabs[key]
        if not tab then return end
        if tab.opensWindow then return end
        self.activeTab = key
        selects[#selects + 1] = key
        if TSTabs.atAuction and self.ahTabStrip then self.ahTabStrip:Select(key) end
        if key ~= "auctionhouse" and not TSTabs.DockTab(key) then ts.db.lastTab = key end
    end
    -- The one window docking at the auction house (TSTabs:Settle).
    function UI:OpenFullHere()
        self:Build()
        if TSTabs.atAuction then return end
        TSTabs.beforeAH = self.activeTab ~= "auctionhouse" and self.activeTab or nil
        TSTabs.atAuction = true
        self:SelectTab("auctionhouse")
    end
    -- Leaving it.
    function UI:Undock()
        TSTabs.atAuction = false
        if self.activeTab == "auctionhouse" then self:SelectTab(TSTabs.beforeAH or "profit") end
        TSTabs.beforeAH = nil
    end
    function UI.TriggerScan() end
    ts.UI, ts.TSTabs = UI, TSTabs
    ts.Scanner = { isScanning = false }
    ts.Prices = { WatchScans = function() return true end }
    _G.BlackthornesTS = ts
end

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    NewTradeskills()
end })
local AH, Window = ns.AuctionHouse, ns.AuctionWindow

local function Tab(key)
    for _, button in ipairs(UI.ahTabStrip.tabs) do
        if button.key == key then return button end
    end
end
-- Where a tab hangs on the row now: the x its anchor gives it.
local function HungAt(button)
    local _, _, _, x = button:GetPoint(1)
    return x
end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

-- The player had Tradeskills open on Profit before walking up.
UI:Build()
UI:SelectTab("profit")
local ahTab, prices, profit, settings = Tab("auctionhouse"), Tab("prices"), Tab("profit"), Tab("settings")
local start = {}
for _, button in ipairs(UI.ahTabStrip.tabs) do start[button.key] = button.left end
suite.check("before ours opens, Auction House is on the row", ahTab:IsShown())

fake.Open()
local frame = Window.frame
suite.check("ours opens", frame and frame:IsShown())
suite.check("the Auction House tab is off the row", not ahTab:IsShown())
suite.check("the tabs after it close up: Prices takes its place", prices.left == start.auctionhouse, prices.left)
suite.check("each moves by the same step", profit.left == start.profit - (start.prices - start.auctionhouse), profit.left)
suite.check("Settings stays at the right end", settings.left == start.settings, settings.left)

-- The button names itself Tradeskills (the owner, 2026-12-10).
local button = frame.fullWindow
suite.check("the button says Tradeskills", button:IsShown() and env.Plain(button.label:GetText()) == "Tradeskills",
    button.label and button.label:GetText())

-- Its click opens Tradeskills' window, which docks and picks Auction House:
-- it opens on the tab the player had up instead.
selects = {}
Click(button)
suite.check("it opens on the tab the player had up", UI.activeTab == "profit", UI.activeTab)
suite.check("that tab is lit on the row", UI.ahTabStrip.selected == "profit", UI.ahTabStrip.selected)
suite.check("the row hangs from the closed-up spots", HungAt(prices) == start.auctionhouse, HungAt(prices))
suite.check("Auction House picked once and moved off once", #selects == 2
    and selects[1] == "auctionhouse" and selects[2] == "profit", table.concat(selects, " "))

-- Tradeskills docking again later (its own Settle) moves off it the same way.
UI:SelectTab("auctionhouse")
suite.check("Auction House picked again moves off again", UI.activeTab == "profit", UI.activeTab)

-- Leaving: the tab comes back, the row as it was.
fake.Close()
UI:Undock()
suite.check("closing ours brings the tab back", ahTab:IsShown())
suite.check("the tabs go back to their spots", prices.left == start.prices and profit.left == start.profit
    and settings.left == start.settings, prices.left .. " " .. profit.left)
UI:SelectTab("auctionhouse")
suite.check("Auction House can be picked again with ours shut", UI.activeTab == "auctionhouse")
UI:SelectTab("profit")

-- No tab up before docking: Tradeskills' last tab, else Profit. A tab that
-- opens a window, or another docked tab, is never picked; a moved tab opens
-- where it went.
fake.Open()
ts.db.lastTab = "queue"
UI.activeTab = nil
Click(frame.fullWindow)
suite.check("no tab up: its last tab", UI.activeTab == "queue", UI.activeTab)
UI:Undock()
TSTabs.beforeAH = nil
ts.db.lastTab = "settings"
UI.activeTab = nil
TSTabs.atAuction = true
UI:SelectTab("auctionhouse")
suite.check("never a tab that opens a window: Profit", UI.activeTab == "profit", UI.activeTab)
TSTabs.atAuction = false
ts.db.lastTab = "crafting"
UI.activeTab = nil
TSTabs.atAuction = true
UI:SelectTab("auctionhouse")
suite.check("never another docked tab", UI.activeTab == "profit", UI.activeTab)
TSTabs.atAuction = false
ts.db.lastTab = "stats"
UI.activeTab = nil
TSTabs.atAuction = true
UI:SelectTab("auctionhouse")
suite.check("a moved tab opens where it went", UI.activeTab == "prices", UI.activeTab)
TSTabs.atAuction = false
fake.Close()
suite.check("and the row is whole again", ahTab:IsShown() and prices.left == start.prices)

-- "Use the Game's Auction House:" while Tradeskills sits at the auction
-- house: the drawer is back, so its tab comes back and opens again.
fake.Open()
UI:SelectTab("profit")
Click(frame.fullWindow)
suite.check("at the auction house, off the Auction House tab", UI.activeTab == "profit" and not ahTab:IsShown())
ns.DB().useGameAH = true
AH:Apply()
suite.check("the switch brings the tab back", ahTab:IsShown() and prices.left == start.prices)
suite.check("and opens it, the drawer in it", UI.activeTab == "auctionhouse", UI.activeTab)
ns.DB().useGameAH = false
AH:Apply()
suite.check("the switch back takes it off again", not ahTab:IsShown() and prices.left == start.auctionhouse)
suite.check("and moves off it again", UI.activeTab == "profit", UI.activeTab)
fake.Close()
UI:Undock()
suite.check("closed, all as it was", ahTab:IsShown() and prices.left == start.prices and profit.left == start.profit)

-- The same from the buttons: Blizzard AH in ours, Blackthornes UI on the
-- game's window.
fake.Open()
UI:SelectTab("profit")
Click(frame.fullWindow)
Click(frame.gameAH)
suite.check("Blizzard AH brings the tab back", ahTab:IsShown() and prices.left == start.prices)
suite.check("and opens it, the drawer in it", UI.activeTab == "auctionhouse", UI.activeTab)
local back = Window.gameButton
suite.check("the game's window has our button", back ~= nil and back:IsShown())
Click(back)
suite.check("Blackthornes UI takes the tab off again", not ahTab:IsShown() and prices.left == start.auctionhouse)
suite.check("and moves off it", UI.activeTab == "profit", UI.activeTab)
fake.Close()
UI:Undock()

-- Many visits hook Tradeskills once.
for _ = 1, 3 do fake.Open() fake.Close() end
fake.Open()
selects = {}
Click(frame.fullWindow)
suite.check("after many visits, still one move off", #selects == 2, table.concat(selects, " "))
fake.Close()
UI:Undock()

-- Tradeskills' window not built yet when ours opens: its row comes with the
-- first open, and the tab is off it at once.
NewTradeskills()
fake.Open()
suite.check("no row yet, nothing breaks", Window.frame:IsShown())
UI.activeTab = "deals"
Click(Window.frame.fullWindow)
local lateTab = Tab("auctionhouse")
suite.check("the row built on the first open has no Auction House", lateTab and not lateTab:IsShown())
suite.check("it opens on the tab the player had up", UI.activeTab == "deals", UI.activeTab)
suite.check("the tabs closed up", Tab("prices").left == 0, Tab("prices").left)
fake.Close()
suite.check("closing ours brings it back", lateTab:IsShown() and Tab("prices").left == 110, Tab("prices").left)
UI:Undock()

-- A Tradeskills with its row shaped another way: left alone, nothing breaks.
NewTradeskills()
UI.ahTabStrip, UI.window = { tabs = "not a list" }, env.New("Frame", UIParent)
UI.Build = function() end
fake.Open()
suite.check("an odd row leaves ours open", Window.frame:IsShown())
Click(Window.frame.fullWindow)
suite.check("and Tradeskills picks its own tab", UI.activeTab == "auctionhouse", UI.activeTab)
fake.Close()

suite.done()
