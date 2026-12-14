-- Tradeskills' Alt-click search (UI:SearchAuctionHouse) taken as ours
-- (AuctionSearch:Adopt). Nothing answers it. A search we send ourselves is
-- asked once more after ANSWER_WAIT (12-13); an adopted one sets no timer,
-- and Tradeskills' one-item name search has no retry of its own, so Buy
-- shows "Searching" for good.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("adopted_noanswer")

local ts
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    ts = { L = setmetatable({}, { __index = function(_, k) return k end }) }
    ts.Config = { Get = function() return nil end, Set = function() end }
    ts.Prices = { WatchScans = function() return true end }
    ts.Scanner = { isAuctionHouseOpen = true }
    function ts.Scanner:ExpectSearch(itemID, name) self.expected = { itemID = itemID, name = name } end
    ts.UI = {}
    function ts.UI:SearchAuctionHouse(itemID)
        local name = C_Item.GetItemInfo(itemID)
        ts.Scanner:ExpectSearch(itemID, name)
        C_AuctionHouse.SendBrowseQuery({ searchString = name, sorts = {}, filters = {},
            itemClassFilters = {}, minLevel = 0, maxLevel = 0 })
    end
    _G.BlackthornesTS = ts
end })
local Search, Buy, Window = ns.AuctionSearch, ns.AuctionBuy, ns.AuctionWindow

fake.Open()
env.RunTimers(16)
Window:SelectTab("sell")
fake.calls = {}
ts.UI:SearchAuctionHouse(2770)        -- Alt-click on Copper Ore in Tradeskills
suite.check("taken as ours, Buy shows Searching", Window.current == "buy" and Search:State() == "waiting"
    and Buy.results.emptyText == "Searching")
env.RunTimers((Search.ANSWER_WAIT or 6) + 2)
env.RunTimers(30)
suite.check("no answer: asked once more, as our own searches are", fake.Count("SendBrowseQuery") == 2,
    "SendBrowseQuery sent " .. fake.Count("SendBrowseQuery") .. "; Buy still reads '"
    .. tostring(Buy.results.emptyText) .. "' (state " .. Search:State() .. ")")
