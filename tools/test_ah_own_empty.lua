-- Auctions and Bids with nothing in them say so, once the game has
-- answered; never while it is still asked, or when no answer came.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_own_empty")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local OwnUI, Window = ns.AuctionOwnTabs, ns.AuctionWindow
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Says(kind)
    local empty = OwnUI.tabs[kind].list.empty
    return empty:IsVisible() and env.Plain(empty._text) or nil
end

-- Second by second, as each wait here starts the next.
local function Wait(seconds) for _ = 1, seconds do env.RunTimers(1) end end

fake.owned, fake.bids = {}, {}
fake.Open()
for _, case in ipairs({
    { "auctions", "OWNED_AUCTIONS_UPDATED", "You have nothing up for sale." },
    { "bids", "BIDS_UPDATED", "You have no bids." },
}) do
    local kind, event, words = case[1], case[2], case[3]
    Window:SelectTab(kind)
    suite.check(kind .. ": asking first", Says(kind) == "Searching", Says(kind))
    env.RunTimers(2.5)
    env.Fire(event)
    env.RunTimers(0.2)
    suite.check(kind .. ": then it says there is nothing", Says(kind) == words, Says(kind))
end

fake.owned = { { auctionID = 21, itemKey = Key(2852), status = 0, quantity = 1, timeLeft = 2, buyoutAmount = 7000 } }
Window:SelectTab("auctions")
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
suite.check("one auction up: no words", Says("auctions") == nil, Says("auctions"))
fake.owned = {}
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
suite.check("the last one gone: the words again", Says("auctions") == "You have nothing up for sale.", Says("auctions"))

-- No answer at all: the tab can't know, so it says nothing.
for _, case in ipairs({ { "auctions", "OWNED_AUCTIONS_UPDATED" }, { "bids", "BIDS_UPDATED" } }) do
    local kind, event = case[1], case[2]
    fake.Close()
    fake.Open()
    Window:SelectTab(kind)
    Wait(40)
    suite.check(kind .. ": asked twice, no answer: no words", ns.AuctionOwn:State(kind) == "done" and Says(kind) == nil, Says(kind))
    env.Fire(event)
    env.RunTimers(0.2)
    suite.check(kind .. ": a late answer brings them", Says(kind) ~= nil and Says(kind) ~= "Searching", Says(kind))
    fake.Close()
    fake.Open()
    fake.ready = false
    Window:SelectTab(kind)
    Wait(40)
    suite.check(kind .. ": never sent: no words", ns.AuctionOwn:State(kind) == "done" and Says(kind) == nil, Says(kind))
    fake.ready = true
end

suite.done()
