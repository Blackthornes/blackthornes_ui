-- Search All, or Search on a list's row, asks the game for its items by
-- price, but the gold mark stayed on the heading clicked before: Item was
-- marked over a list sorted by price. The same for a search Tradeskills
-- sent, which Buy takes over.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_search_heading")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window, Buy = ns.AuctionLists, ns.AuctionWindow, ns.AuctionBuy

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Marked()
    local on = {}
    for key, button in pairs(Buy.results.headings) do
        if button.under:IsShown() then on[#on + 1] = key end
    end
    table.sort(on)
    return table.concat(on, ",")
end
local function Prices()
    local out = {}
    for _, row in ipairs(Buy.results.data) do out[#out + 1] = row.price end
    return table.concat(out, ",")
end
local function Answer()
    env.RunTimers(2.5)
    env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    env.RunTimers(0.2)
end

tsfake.lists = { { name = "Bags", id = 1, items = { { id = 2589, want = 3 }, { id = 2592, want = 3 } } } }
fake.Open()
suite.check("Price is marked to start", Marked() == "price")

-- By Item, then Search All.
Click(Buy.results.headings.name)
suite.check("a click on Item marks it", Marked() == "name")
Window:SelectTab("lists")
env.Layout()
Click(Lists.picker.rows[2])
Click(Lists.searchAll)
suite.check("Search All goes to Buy", Window.current == "buy")
suite.check("and Price is marked", Marked() == "price", Marked())
env.RunTimers(2.5)
local call = fake.Called("SearchForItemKeys")
suite.check("as the game was asked", call and call[2] and call[2][1].sortOrder == 0)

-- By Available, highest first, then one row's Search.
Click(Buy.results.headings.count)
suite.check("a click on Available marks it", Marked() == "count")
Window:SelectTab("lists")
Click(Lists.items.rows[1].search)
suite.check("one item's Search: Price again", Marked() == "price", Marked())

-- A search Tradeskills sent. It asks the game for no order at all, so the
-- rows are put by price here, and the mark is true.
Click(Buy.results.headings.name)
fake.browse = {
    { itemKey = C_AuctionHouse.MakeItemKey(2589), totalQuantity = 5, minPrice = 900 },
    { itemKey = C_AuctionHouse.MakeItemKey(2592), totalQuantity = 5, minPrice = 200 },
}
Buy:ShowTaken({ items = { 2589, 2592 } })
suite.check("a search Tradeskills sent: Price", Marked() == "price", Marked())
ns.AuctionSearch.ours = true
Answer()
suite.check("cheapest first", Prices() == "200,900", Prices())

suite.done()
