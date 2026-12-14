-- The Auctions tab's own query, lost (the game drops it, or no
-- OWNED_AUCTIONS_UPDATED comes): the tab says "Searching" for good. Leaving
-- the tab and coming back does not ask again either, since OwnUI:Show asks
-- only when the list is stale or never asked (state "waiting" is neither).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("own_query_lost")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Window = ns.AuctionWindow
local function Text(fs) return env.Plain(fs._text) end

fake.Open()
env.RunTimers(16)
fake.calls = {}
Window:SelectTab("auctions")
env.RunTimers(1)
suite.check("Auctions asks for your auctions", fake.Count("QueryOwnedAuctions") == 1)
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
for _ = 1, 120 do env.RunTimers(0.5) end
Window:SelectTab("buy")
env.RunTimers(1)
Window:SelectTab("auctions")
for _ = 1, 60 do env.RunTimers(0.5) end
local list = ns.AuctionOwnTabs.tabs.auctions.list
suite.check("a lost query is asked again (or at least on coming back to the tab)",
    fake.Count("QueryOwnedAuctions") >= 2,
    "queries " .. fake.Count("QueryOwnedAuctions") .. ", state " .. tostring(ns.AuctionOwn:State("auctions"))
    .. ", list says " .. tostring(list.empty and list.empty:IsShown() and Text(list.empty)))

suite.done()
