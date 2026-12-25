-- A search that never answers. The game keeps one channel for every
-- request and says nothing when one is lost, so a Search All that went
-- missing left our Buy tab on "Searching" until the player searched again
-- (the same report as Tradeskills' own list search, 2026-12-13).
--
-- Now a search of ours that the game drops, or that nothing answers for
-- AuctionSearch.ANSWER_WAIT, is asked once more. A list search Tradeskills
-- sends for the player is taken as ours for as long as Tradeskills lets it
-- wait its turn (AuctionSearch.LIST_CLAIM_WAIT, Tradeskills' SEARCH_WAIT).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_searchlost")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window, Search = ns.AuctionLists, ns.AuctionWindow, ns.AuctionSearch

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Row(id) return { itemKey = C_AuctionHouse.MakeItemKey(id), totalQuantity = 30, minPrice = 340 } end

tsfake.unit = { [2840] = 350, [2589] = 120 }
tsfake.queueLines = {
    { itemID = 2840, want = 10, have = 0, need = 10, unit = 350, cost = 3500 },
    { itemID = 2589, want = 5, have = 0, need = 5, unit = 120, cost = 600 },
}

--------------------------------------------------------------------------------
-- 1. Nothing answers
--------------------------------------------------------------------------------

fake.Open()
env.RunTimers(16)
Window:SelectTab("lists")
fake.calls = {}
Click(Lists.searchAll)
env.RunTimers(1)
suite.check("Search All goes out", fake.Count("SearchForItemKeys") == 1 and Search:State() == "waiting",
    fake.Count("SearchForItemKeys"))
env.RunTimers((Search.ANSWER_WAIT or 6) + 2)
suite.check("no answer: it is asked once more", fake.Count("SearchForItemKeys") == 2, fake.Count("SearchForItemKeys"))
env.RunTimers(60)
suite.check("and only once more", fake.Count("SearchForItemKeys") == 2, fake.Count("SearchForItemKeys"))
fake.browse = { Row(2840), Row(2589) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
suite.check("a late answer still fills the list", Search:State() == "done" and #Search:Results() == 2)

--------------------------------------------------------------------------------
-- 2. The game says it dropped a request
--------------------------------------------------------------------------------

fake.Close()
fake.Open()
env.RunTimers(16)
Window:SelectTab("lists")
fake.calls = {}
Click(Lists.searchAll)
env.RunTimers(1)
suite.check("Search All goes out again on a new visit", fake.Count("SearchForItemKeys") == 1)
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
env.RunTimers(3)
suite.check("nothing goes out during the pause after a drop", fake.Count("SearchForItemKeys") == 1,
    fake.Count("SearchForItemKeys"))
env.RunTimers(10)
suite.check("then it is asked once more", fake.Count("SearchForItemKeys") == 2, fake.Count("SearchForItemKeys"))
fake.browse = { Row(2840), Row(2589) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(30)
suite.check("an answered search is left alone", fake.Count("SearchForItemKeys") == 2 and Search:State() == "done",
    fake.Count("SearchForItemKeys"))

--------------------------------------------------------------------------------
-- 3. A drop with no search of ours out
--------------------------------------------------------------------------------

fake.calls = {}
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
env.RunTimers(30)
suite.check("nothing is sent for a drop that was not ours", fake.Count("SearchForItemKeys") == 0
    and fake.Count("SendBrowseQuery") == 0)

--------------------------------------------------------------------------------
-- 4. A list search Tradeskills kept waiting for its turn
--------------------------------------------------------------------------------

local function ListSearch()
    C_AuctionHouse.SearchForItemKeys({ C_AuctionHouse.MakeItemKey(2840), C_AuctionHouse.MakeItemKey(2589) }, {})
end
Search.TakeClaim({ items = { 2840, 2589 } })
env.RunTimers(25)
ListSearch()
suite.check("sent 25 seconds after the click, it is still ours", Search.ours and Search:State() == "waiting")
fake.browse = { Row(2840), Row(2589) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.2)
suite.check("its answer fills our list, and so does a second one", Search:State() == "done" and #Search:Results() == 2)

Search.TakeClaim({ items = { 2840, 2589 } })
env.RunTimers(40)
ListSearch()
suite.check("kept too long, the same search is not taken", not Search.ours)

--------------------------------------------------------------------------------
-- 5. Lost twice: Buy must not stay on "Searching" for good. It goes back to
--    the rows it had, or to none.
--------------------------------------------------------------------------------

local Buy = ns.AuctionBuy
local function Steps(seconds) for _ = 1, seconds * 2 do env.RunTimers(0.5) end end
local function Settled(rows)
    return Search:State() ~= "waiting" and #Buy.results.data == rows and Buy.results.emptyText ~= "Searching"
end
local function Seen()
    return Search:State() .. ", " .. #Buy.results.data .. " rows, '" .. tostring(Buy.results.emptyText) .. "'"
end

fake.Close()
fake.Open()
Steps(16)
Window:SelectTab("buy")
fake.calls = {}
Search:Browse({ text = "copper" })
Steps(1)
fake.browse = { Row(2840), Row(2589) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
Steps(1)
suite.check("a search with two rows", #Buy.results.data == 2 and Search:State() == "done", Seen())

Search:Browse({ text = "linen" })
Steps(1)
suite.check("the next search waits", Buy.results.emptyText == "Searching" and Search:State() == "waiting", Seen())
Steps(40)
suite.check("no answer: asked once more", fake.Count("SendBrowseQuery") == 3, fake.Count("SendBrowseQuery"))
suite.check("no answer twice: the rows it had come back", Settled(2), Seen())
fake.browseFull = false
suite.check("and no more rows of the lost search are asked for", Search:More() == false)
fake.browse = { Row(2589) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
suite.check("a late answer still fills the list", Search:State() == "done" and #Buy.results.data == 1, Seen())
Search:More()
Steps(1)
suite.check("and the rest of it is asked for", fake.Count("RequestMoreBrowseResults") == 1,
    fake.Count("RequestMoreBrowseResults"))
fake.browseFull = true
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", {})
Steps(1)

-- Someone else's search takes the answer, twice.
Search:Browse({ text = "wool" })
Steps(1)
C_AuctionHouse.SendBrowseQuery({ searchString = "theirs" })
fake.browse = { Row(2840), Row(2589), Row(2592) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
suite.check("taken once: ours still waits, for its second try", Search:State() == "waiting", Seen())
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
suite.check("their second page while ours waits its turn ends nothing", Search:State() == "waiting", Seen())
Steps(2)
suite.check("ours went out again", Search.ours == true)
C_AuctionHouse.SendBrowseQuery({ searchString = "theirs too" })
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
Steps(1)
suite.check("taken twice: the rows it had come back", Settled(1), Seen())

-- With no rows from before, the list is empty.
fake.Close()
fake.Open()
Steps(16)
Window:SelectTab("buy")
Search:Browse({ text = "silk" })
Steps(40)
suite.check("no answer twice, no rows before: an empty list", Settled(0) and Search:State() == "idle", Seen())

-- A list's search Tradeskills sends again itself, until it stops.
Search.TakeClaim({ items = { 2840, 2589 } })
ListSearch()
Steps(20)
suite.check("a list's search waits while Tradeskills may send it again", Search:State() == "waiting", Seen())
Steps(40)
suite.check("then it stops waiting too", Settled(0), Seen())

suite.done()
