-- The same steps as test_stale_list_sort.lua, to the click: what goes out
-- when the Price heading is clicked on the new visit.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("p1_stale_list_sort2")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window, Search, Buy = ns.AuctionLists, ns.AuctionWindow, ns.AuctionSearch, ns.AuctionBuy

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Row(id) return { itemKey = C_AuctionHouse.MakeItemKey(id), totalQuantity = 30, minPrice = 340 } end

tsfake.unit = { [2840] = 350, [2589] = 120 }
tsfake.queueLines = {
    { itemID = 2840, want = 10, have = 0, need = 10, unit = 350, cost = 3500 },
    { itemID = 2589, want = 5, have = 0, need = 5, unit = 120, cost = 600 },
}

fake.Open()
env.RunTimers(16)
Window:SelectTab("lists")
Click(Lists.searchAll)
env.RunTimers(1)
fake.browse = { Row(2840), Row(2589) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)

fake.Close()
env.RunTimers(120)
fake.browse = {}
fake.Open()
env.RunTimers(16)
suite.check("a new visit opens on an empty Buy tab", Window.current == "buy" and Buy.box:GetText() == ""
    and Search:State() == "idle")

-- The player clicks the Price heading to see the cheapest of everything.
fake.calls = {}
Click(Buy.results.headings.price)
env.RunTimers(3)
print("   SendBrowseQuery " .. fake.Count("SendBrowseQuery") .. ", SearchForItemKeys " .. fake.Count("SearchForItemKeys"))
suite.check("the heading searches what Buy shows, not last visit's list",
    fake.Count("SendBrowseQuery") == 1 and fake.Count("SearchForItemKeys") == 0,
    "SearchForItemKeys sent " .. fake.Count("SearchForItemKeys") .. " time(s) for the old list")

suite.done()
