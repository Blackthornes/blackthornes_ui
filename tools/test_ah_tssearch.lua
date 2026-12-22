-- Tradeskills' searches in our Buy tab: Alt-click, its tabs and a list's
-- Search send Tradeskills' own search, and while ours covers the game's
-- window, our Buy tab takes the answer (no second search). The quantity box
-- fills with what the list still needs, as Tradeskills fills the game's,
-- never over a number typed; its cost warning shows over Buy Now.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_tssearch")

-- A Tradeskills with the parts these searches use, working as its own does.
local config = {}
local maxPay, stillNeeded, onList = {}, {}, {}
local ts
local function NewTS()
    local t = { L = setmetatable({}, { __index = function(_, key) return key end }) }
    t.Config = { Get = function(_, key) return config[key] end, Set = function(_, key, v) config[key] = v end }
    t.Prices = { WatchScans = function() return true end }
    t.Scanner = { isAuctionHouseOpen = true }
    function t.Scanner:ExpectSearch(itemID, name) self.expected = { itemID = itemID, name = name } end
    local bq = {}
    function bq:Want(itemID, quantity)
        self.wants = nil
        quantity = tonumber(quantity)
        if type(itemID) ~= "number" or not quantity or quantity < 1 then self.want = nil return end
        self.want = { itemID = itemID, quantity = math.floor(quantity) }
    end
    function bq:WantMany(counts)
        self.want, self.wants = nil, nil
        for id, n in pairs(counts or {}) do
            if n >= 1 then self.wants = self.wants or {} self.wants[id] = n end
        end
    end
    function bq:WantFor(itemID)
        if self.want and self.want.itemID == itemID then return self.want end
        if self.wants and self.wants[itemID] then return { itemID = itemID, quantity = self.wants[itemID] } end
    end
    function bq:StillNeeded(itemID, fallback) return stillNeeded[itemID] or fallback end
    function bq:LiveListings(itemID)
        local out = {}
        for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(itemID) do
            local row = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
            out[#out + 1] = { unitPrice = row.unitPrice, quantity = row.quantity, own = row.numOwnerItems or 0 }
        end
        return out
    end
    function bq.UnitsUpTo(listings, most)
        local units = 0
        for _, l in ipairs(listings or {}) do
            if l.unitPrice <= most then units = units + l.quantity - l.own end
        end
        return units
    end
    function bq:OnShoppingList(itemID) return onList[itemID] == true end
    -- The list said 90c each; 25% over warns.
    function bq:Judge(itemID, quantity, live)
        local estimate = quantity * 90
        if live < estimate * 1.25 then return nil end
        return { live = live, estimate = estimate, more = live - estimate,
            percent = math.floor((live - estimate) / estimate * 100 + 0.5) }
    end
    t.BuyQuantity = bq
    t.ShoppingLists = { MaxPayFor = function(_, itemID) return maxPay[itemID] end }
    -- A list's Search for several: remembers the counts, queues, and sends.
    function t.ShoppingLists:SearchMany(itemIDs, counts)
        bq:WantMany(counts)
        self.queued = itemIDs
        return true
    end
    function t.ShoppingLists:SendQueued()
        local keys = {}
        for _, id in ipairs(self.queued) do keys[#keys + 1] = C_AuctionHouse.MakeItemKey(id) end
        C_AuctionHouse.SearchForItemKeys(keys, {})
    end
    -- One item: what UI:SearchAuctionHouse does, its queue sending at once.
    t.UI = {}
    function t.UI:SearchAuctionHouse(itemID, quantity)
        local name = C_Item.GetItemInfo(itemID)
        bq:Want(itemID, quantity)
        t.Scanner:ExpectSearch(itemID, name)
        C_AuctionHouse.SendBrowseQuery({ searchString = name, sorts = {}, filters = {},
            itemClassFilters = {}, minLevel = 0, maxLevel = 0 })
        return true
    end
    return t
end

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    ts = NewTS()
    _G.BlackthornesTS = ts
    _G.BlackthornesTS_API = { version = 1, GetPrice = function(id) return ({ [2770] = 60 })[id] end }
end })
local Search, Buy, Window, Buying, Pane = ns.AuctionSearch, ns.AuctionBuy, ns.AuctionWindow,
    ns.AuctionBuying, ns.AuctionBuyPane

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Row(id, count, price) return { itemKey = Key(id), totalQuantity = count, minPrice = price } end
local function Text(fs) return env.Plain(fs._text or "") end

fake.Open()
Window:SelectTab("sell")
suite.check("on Sell to start", Window.current == "sell")

--------------------------------------------------------------------------------
-- One item (Alt-click, the Queue, Gather, Level Up, Deals and Writs tabs)
--------------------------------------------------------------------------------

stillNeeded[2770] = 12
fake.calls = {}
ts.UI:SearchAuctionHouse(2770, 12)
suite.check("Tradeskills' search is the only one sent", fake.Count("SendBrowseQuery") == 1)
suite.check("our Buy tab comes up", Window.current == "buy")
suite.check("with the item's name in the search box", Buy.box:GetText() == "Copper Ore")
suite.check("waiting for the answer as ours", Search:IsOurs() and Search:State() == "waiting")
suite.check("Searching shows", Buy.results.emptyText == "Searching")
env.RunTimers(0.5)
suite.check("still no second search", fake.Count("SendBrowseQuery") == 1)

fake.browse = { Row(2840, 300, 340), Row(2770, 55, 100) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
suite.check("the answer fills our list", #Search:Results() == 2 and Search:State() == "done")
suite.check("the item searched for opens in the pane", Buy.picked and Buy.picked.itemID == 2770)
suite.check("its prices are asked for", fake.Count("SendSearchQuery") == 1)

-- The quantity box: what the queue still needs.
fake.commodities[2770] = { { unitPrice = 100, quantity = 5 }, { unitPrice = 120, quantity = 50 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("the box fills with what the queue still needs", Buying.quantity == 12
    and Pane.quantityBox:GetText() == "12", Buying.quantity)

-- Most I'll Pay: only as many as are listed at that or less.
maxPay[2770] = 100
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("held to the list's Most I'll Pay", Buying.quantity == 5, Buying.quantity)
maxPay[2770] = 90
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("none that cheap: the number stays", Buying.quantity == 5, Buying.quantity)
maxPay[2770] = nil

-- A number typed is never written over.
env.Type(Pane.quantityBox, "30")
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("a typed number stays", Buying.quantity == 30, Buying.quantity)

-- Tradeskills' cost warning, over Buy Now, only for a shopping list item.
suite.check("no warning off the shopping list", not Pane.warn:IsShown())
onList[2770] = true
env.Type(Pane.quantityBox, "40")
local words = Text(Pane.warn)
suite.check("the warning shows for a costly buy", Pane.warn:IsShown())
suite.check("in Tradeskills' words", words:find("^Buying 40 costs ") and words:find("The shopping list expected ")
    and words:find("more %(31%% over%)%.$"), words)
suite.check("the sums in coins", words:find("costs 47s 0c") and words:find("expected 36s 0c")
    and words:find("that's 11s 0c more"), words)
env.Type(Pane.quantityBox, "5")
suite.check("no warning when it costs about what the list said", not Pane.warn:IsShown())
onList[2770] = nil

-- The switch to fill the box, off.
config.fillBuyQuantity = false
ts.UI:SearchAuctionHouse(2770, 12)
fake.browse = { Row(2770, 55, 100) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("with Tradeskills' fill off, starts at 1", Buying.quantity == 1, Buying.quantity)
config.fillBuyQuantity = nil

-- A new search with none at the list's Most I'll Pay: 1, as the game's box stays.
maxPay[2770] = 90
ts.UI:SearchAuctionHouse(2770, 12)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("none that cheap on a new search: starts at 1", Buying.quantity == 1, Buying.quantity)
maxPay[2770] = nil

-- A search with no count fills nothing.
ts.UI:SearchAuctionHouse(2770)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2770)
suite.check("a plain Alt-click starts at 1", Buying.quantity == 1, Buying.quantity)

--------------------------------------------------------------------------------
-- Someone else's search is not taken
--------------------------------------------------------------------------------

Window:SelectTab("auctions")
C_AuctionHouse.SendBrowseQuery({ searchString = "" })
suite.check("a scan's search is not ours", not Search:IsOurs() and Window.current == "auctions")

-- Tradeskills named one search, another went out first.
ts.Scanner:ExpectSearch(2840, "Copper Bar")
C_AuctionHouse.SendBrowseQuery({ searchString = "copper" })
suite.check("a different search is not taken", not Search:IsOurs() and Window.current == "auctions")
C_AuctionHouse.SendBrowseQuery({ searchString = "Copper Bar" })
suite.check("the named one, sent next, is", Search:IsOurs() and Window.current == "buy")

-- A name kept too long is let go.
Window:SelectTab("auctions")
ts.Scanner:ExpectSearch(2840, "Copper Bar")
env.time = env.time + 11
C_AuctionHouse.SendBrowseQuery({ searchString = "Copper Bar" })
suite.check("after its wait, the same words are not taken", not Search:IsOurs() and Window.current == "auctions")

-- Taken, then lost to another search before its answer: ours asks once more.
ts.UI:SearchAuctionHouse(2840, 4)
C_AuctionHouse.SendBrowseQuery({ searchString = "" })
fake.calls = {}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
-- The gate keeps room for the player: 8 sends in 15 seconds.
env.RunTimers(16)
local again = fake.Called("SendBrowseQuery")
suite.check("lost to another search, ours asks again by name", fake.Count("SendBrowseQuery") == 1
    and again and again[1].searchString == "Copper Bar", fake.Count("SendBrowseQuery"))
fake.browse = { Row(2840, 300, 340) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
suite.check("and its answer fills our list", Search:State() == "done" and Buy.picked and Buy.picked.itemID == 2840)

--------------------------------------------------------------------------------
-- A list's Search for several items
--------------------------------------------------------------------------------

Window:SelectTab("bids")
ts.ShoppingLists:SearchMany({ 2770, 2589 }, { [2770] = 12, [2589] = 3 }, 1)
fake.calls = {}
-- Snipe's search goes out first, then the list's.
C_AuctionHouse.SearchForItemKeys({ Key(2852) }, {})
suite.check("Snipe's search is not taken", not Search:IsOurs())
ts.ShoppingLists:SendQueued()
suite.check("the list's search is taken", Search:IsOurs() and Window.current == "buy")
suite.check("only Tradeskills' searches were sent", fake.Count("SearchForItemKeys") == 2)
suite.check("the box is empty for several items", Buy.box:GetText() == "")
fake.browse = { Row(2770, 55, 100), Row(2589, 80, 20) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
suite.check("both show", #Search:Results() == 2)
Buy:Pick(Search:Results()[2])
env.RunTimers(0.2)
fake.commodities[2589] = { { unitPrice = 20, quantity = 80 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
suite.check("picking one fills its own count", Buying.quantity == 3, Buying.quantity)

-- Bought some for the list: the item stays and the box asks for the rest.
-- Bought all it needs: the item drops off, so no extras are bought.
-- The gate sends our search in its turn: an answer comes only after the send.
local function SendNow()
    for _ = 1, 40 do
        if Search.sentToken == Search.token then return end
        env.RunTimers(0.5)
    end
end

local function Shown()
    local ids = {}
    for i, row in ipairs(Buy.results.data) do ids[i] = row.itemID end
    return table.concat(ids, " ")
end
stillNeeded[2589] = 1
env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
env.RunTimers(0.3)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
suite.check("bought some: still there, by price", Shown() == "2589 2770", Shown())
suite.check("and the box asks for the rest", Buying.quantity == 1, Buying.quantity)
stillNeeded[2589] = 0
env.Fire("COMMODITY_PURCHASE_SUCCEEDED")
env.RunTimers(0.3)
suite.check("bought all it needs: it drops off", Shown() == "2770", Shown())
suite.check("and the pane lets it go", Buy.picked == nil and Buying.item == nil)
stillNeeded[2770] = 0
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(0.3)
suite.check("the bags covering one drops it too", Shown() == "", Shown())
suite.check("with Tradeskills' words for a list all bought",
    Buy.results.emptyText == "That's everything on the list.", tostring(Buy.results.emptyText))
-- A search of the player's own shows the item, whatever the list says.
Buy.box:SetText("Copper Ore")
Buy:Search()
SendNow()
fake.browse = { Row(2770, 55, 100) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.3)
suite.check("a search of your own shows it", Shown() == "2770", Shown())
-- And a search that isn't for a list (Favors) shows it too.
Buy:SearchItems({ 2770 })
SendNow()
fake.browse = { Row(2770, 55, 100) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.3)
suite.check("a search not for a list shows it", Shown() == "2770", Shown())
stillNeeded[2770], stillNeeded[2589] = 12, nil

--------------------------------------------------------------------------------
-- Folded, and the game's auction house
--------------------------------------------------------------------------------

Window:SetFolded(true)
ts.UI:SearchAuctionHouse(2770, 12)
suite.check("folded, ours opens out on Buy", not Window.folded and Window.current == "buy")
fake.Close()

ns.DB().useGameAH = true
fake.Open()
fake.calls = {}
ts.UI:SearchAuctionHouse(2770, 12)
suite.check("with the game's auction house, nothing is taken", not Search:IsOurs() and Search:State() == "idle")
fake.Close()
ns.DB().useGameAH = nil

suite.done()
