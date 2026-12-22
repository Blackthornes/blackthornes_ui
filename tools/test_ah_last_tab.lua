-- "Open on the Last Tab:" off to start: the auction house opens on Buy.
-- On, it opens on the tab used last, or on Buy when that tab isn't there.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_last_tab")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Window, Settings = ns.AuctionWindow, ns.Settings
local db = ns.DB()

local function Row(label)
    for i, row in ipairs(Settings.Rows()) do
        if row.label == label then return row, i end
    end
end
local function Visit(key)
    fake.Open()
    if key then Window:SelectTab(key) end
    local on = Window.current
    fake.Close()
    return on
end

local row, at = Row("Open on the Last Tab:")
local _, game = Row("Use the Game's Auction House:")
suite.check("a switch of its own, off to start", row ~= nil and row.get() == false and db.openLastTab == false)
suite.check("right under the auction house's other switch", at == game + 1 and not row.lineBefore and not row.section)

Visit("auctions")
suite.check("off: opens on Buy", Visit() == "buy")
Visit("auctions")
row.set(true)
suite.check("on: opens on the tab used last", Visit() == "auctions", Window.current)
suite.check("and stays there on the next visit", Visit() == "auctions")
suite.check("its page is drawn", ns.AuctionOwnTabs.tabs.auctions ~= nil)
suite.check("each tab in turn", Visit("sell") == "sell" and Visit() == "sell" and Visit("bids") == "bids" and Visit() == "bids")

-- Kept over a login: only what the save holds.
suite.check("the tab is kept in the save", _G.BlackthornesUIDB.lastTab == "bids", tostring(_G.BlackthornesUIDB.lastTab))
db.lastTab = "lists"
suite.check("a tab that isn't there now: Buy", Visit() == "buy")
db.lastTab = 7
suite.check("anything else in the save: Buy", Visit() == "buy")
-- A list's Search is the first thing Buy does this visit: only its items
-- are searched for, not the favorites first.
Visit("auctions")
_G.C_AuctionHouse.SetFavoriteItem(_G.C_AuctionHouse.MakeItemKey(2852), true)
fake.Open()
for _ = 1, 5 do env.RunTimers(1) end
local before = fake.Count("SearchForFavorites")
ns.AuctionBuy:SearchItems({ 2840 })
for _ = 1, 5 do env.RunTimers(1) end
suite.check("a list's Search from the last tab: no favorites search first", Window.current == "buy"
    and fake.Count("SearchForFavorites") == before and fake.Count("SearchForItemKeys") == 1,
    fake.Count("SearchForFavorites") - before .. " and " .. fake.Count("SearchForItemKeys"))
fake.Close()
fake.Open()
Window:SelectTab("buy")
for _ = 1, 5 do env.RunTimers(1) end
suite.check("Buy itself still opens with them", fake.Count("SearchForFavorites") == before + 1)
fake.Close()

-- A tab that breaks is not opened on again.
Visit("auctions")
local show = Window.defs.auctions.show
Window.defs.auctions.show = function() error("broken tab") end
_G.geterrorhandler = function() return function() end end
fake.Open()
suite.check("the last tab breaks: the game's window that visit", not Window.frame:IsShown())
fake.Close()
suite.check("and Buy the next time", Visit() == "buy")
Window.defs.auctions.show = show
row.set(false)
Visit("sell")
suite.check("off again: Buy", Visit() == "buy")

suite.done()
