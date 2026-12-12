-- Buy: a click on the Item or Price heading after a list's Search or
-- Search All sorts the same items. It never searches the whole auction
-- house with no words.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_listsort")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Buy, Search = ns.AuctionBuy, ns.AuctionSearch

local function Wait() env.RunTimers(2.5) end
local function Ids(keys)
    local out = {}
    for i, key in ipairs(keys) do out[i] = key.itemID end
    return table.concat(out, " ")
end

fake.Open()

-- Search All on a list of three, then a click on Price (highest first).
Buy:SearchItems({ 2840, 2852, 2770 }, true)
Wait()
suite.check("the list's items are searched", fake.Count("SearchForItemKeys") == 1 and fake.Count("SendBrowseQuery") == 0)
Buy.results.OnSort("price", true)
Wait()
suite.check("a click on Price sends no search of the whole house", fake.Count("SendBrowseQuery") == 0,
    fake.Count("SendBrowseQuery"))
suite.check("it searches the same items again", fake.Count("SearchForItemKeys") == 2, fake.Count("SearchForItemKeys"))
local again = fake.Called("SearchForItemKeys")
suite.check("the same three", again and Ids(again[1]) == "2840 2852 2770", again and Ids(again[1]))
suite.check("highest price first", again and again[2][1].reverseSort == true
    and again[2][1].sortOrder == Enum.AuctionHouseSortOrder.Price)
suite.check("still a list's search", Buy.forList == true)

-- A click on Item sorts them by name.
Buy.results.OnSort("name", false)
Wait()
again = fake.Called("SearchForItemKeys")
suite.check("a click on Item sorts the same items by name", fake.Count("SearchForItemKeys") == 3
    and fake.Count("SendBrowseQuery") == 0 and again[2][1].sortOrder == Enum.AuctionHouseSortOrder.Name)

-- One item (a row's Search): the same.
Buy:SearchItems({ 2840 }, true)
Wait()
local before = fake.Count("SearchForItemKeys")
Buy.results.OnSort("price", false)
Wait()
suite.check("one item: sorted, not searched by its name", fake.Count("SearchForItemKeys") == before + 1
    and fake.Count("SendBrowseQuery") == 0)

-- Words typed and searched: a heading click searches those words again.
Buy.box:SetText("copper")
Buy:Search()
Wait()
suite.check("typed words search the house", fake.Count("SendBrowseQuery") == 1)
before = fake.Count("SearchForItemKeys")
Buy.results.OnSort("name", false)
Wait()
suite.check("a heading click after typed words searches those words", fake.Count("SendBrowseQuery") == 2
    and fake.Called("SendBrowseQuery")[1].searchString == "copper" and fake.Count("SearchForItemKeys") == before)

suite.done()
