-- A Search from one of your own lists. After a list's search, Buy drops an
-- item "the list has all it needs of" (Buy:Redraw, Covered). It asks
-- Tradeskills' BuyQuantity:StillNeeded, and that speaks for the craft
-- queue's shopping list: when the queue has a line for the item, the
-- queue's shortfall is the answer, whatever list was searched.
--
-- So: the queue needs 5 Linen Cloth and you hold 8 (nothing short). Your
-- own list wants 20 (12 short). Search on that row: the item is found on
-- the auction house, and Buy drops it and says "That's everything on the
-- list."
--
-- Tradeskills' real UI/BuyQuantity.lua is loaded here, read only, so its
-- own StillNeeded answers.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("p1_ownlist_hidden")

local ts
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    ts = tsfake.New()
    -- Tradeskills' buy box counts, as its UI/BuyQuantity.lua works them
    -- out: what the craft queue is short of, else what the search said.
    local bq = {}
    function bq:Want(id, n) self.wants = nil; self.want = { itemID = id, quantity = n } end
    function bq:WantMany(counts) self.want = nil; self.wants = counts end
    function bq:WantFor(id)
        if self.want and self.want.itemID == id then return self.want end
        if self.wants and self.wants[id] then return { itemID = id, quantity = self.wants[id] } end
    end
    function bq:StillNeeded(id, fallback)
        for _, line in ipairs(ts.Queue:GetShoppingList()) do
            if line.itemID == id then return math.max(0, line.shortfall or 0) end
        end
        return fallback
    end
    ts.BuyQuantity = bq
    -- The craft queue's shopping list, as Queue:BuildShoppingList gives it:
    -- a line for every material, those with nothing short too.
    ts.Queue = { GetShoppingList = function()
        return { { itemID = 2589, needed = 5, have = 8, shortfall = 0 } }
    end }
    _G.BlackthornesTS = ts
end })
local Lists, Window, Search, Buy = ns.AuctionLists, ns.AuctionWindow, ns.AuctionSearch, ns.AuctionBuy

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

-- Your own list wants 20 Linen Cloth; 8 are in the bags.
tsfake.lists = { { name = "Tailoring", id = 1, items = { { id = 2589, want = 20 } } } }
tsfake.have = { [2589] = 8 }
tsfake.unit = { [2589] = 120 }

fake.Open()
env.RunTimers(16)
Window:SelectTab("lists")
env.Layout()
Click(Lists.picker.rows[2])
local row = Lists.items.rows[1]
suite.check("the list is 12 short of Linen Cloth and offers Search", row.data.itemID == 2589 and row.data.need == 12
    and row.search:IsShown())
Click(row.search)
env.RunTimers(2.5)
suite.check("Search goes to Buy for that item", Window.current == "buy" and fake.Called("SearchForItemKeys") ~= nil)
fake.browse = { { itemKey = C_AuctionHouse.MakeItemKey(2589), totalQuantity = 300, minPrice = 110 } }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.5)
print("   found on the auction house: " .. #Search:Results() .. " item; rows shown on Buy: " .. #Buy.results.data
    .. "; Buy says: " .. tostring(Buy.results.emptyText))
suite.check("the item the list is 12 short of shows on Buy", #Buy.results.data == 1,
    "rows " .. #Buy.results.data .. ", words: " .. tostring(Buy.results.emptyText))

suite.done()
