-- A page more of a search comes with its own rows. Every page read all the
-- rows again, so each took longer than the one before (the 20th four times
-- as long as the first). And a search's rows were kept after leaving the
-- auction house, about a megabyte for a big one.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_search_pages")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Buy, Search = ns.AuctionBuy, ns.AuctionSearch
local reads = 0
local fill = Search.FillName
Search.FillName = function(...) reads = reads + 1 return fill(...) end

fake.browse = {}
local function Add(from, to)
    local page = {}
    for i = from, to do
        fake.info[10000 + i] = { name = "Thing " .. i, quality = 1 }
        local row = { itemKey = C_AuctionHouse.MakeItemKey(10000 + i), minPrice = 100 + i, totalQuantity = i }
        fake.browse[i], page[#page + 1] = row, row
    end
    return page
end

fake.Open()
env.RunTimers(1)
Add(1, 50)
Buy.box:SetText("thing")
Buy:Search()
env.RunTimers(1)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.5)
suite.check("the first page shows", #Buy.results.data == 50 and reads == 50, #Buy.results.data .. " " .. reads)

reads = 0
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", Add(51, 100))
env.RunTimers(0.5)
suite.check("the next page is added", #Buy.results.data == 100)
suite.check("only its own rows are read", reads == 50, reads)
local ok = true
for i, row in ipairs(Search:Results()) do ok = ok and row.itemID == 10000 + i and row.price == 100 + i end
suite.check("in the game's order", ok)

-- No rows with it: everything is read, as before.
reads = 0
Add(101, 150)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
env.RunTimers(0.5)
suite.check("a page that names no rows: all are read", #Buy.results.data == 150 and reads == 150, reads)

-- A new search starts over.
fake.browse = {}
Add(1, 10)
Buy:Search()
env.RunTimers(1)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.5)
suite.check("a new search starts over", #Buy.results.data == 10)

fake.Close()
env.RunTimers(1)
local held = #Buy.results.data
for _, row in ipairs(Buy.results.rows) do if row.data then held = held + 1 end end
suite.check("leaving lets the rows go", held == 0, held)

suite.done()
