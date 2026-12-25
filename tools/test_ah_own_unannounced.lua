-- The Auctions tab waits for OWNED_AUCTIONS_UPDATED and reads nothing until
-- it comes. Tradeskills measured on Forever that the game does not always
-- announce its answer (its docs/FOREVER_API_FINDINGS.md, "Owned auctions are
-- readable; the announcement is not dependable"; its Data/Auctions.lua reads
-- back 0.6 to 4.8 seconds after each query for that reason). Here the game
-- answers (the reads work) but never fires the event, as on Forever, or
-- drops the request.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("lists_wait_for_announcement")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
end })
local OwnUI, Own, Window = ns.AuctionOwnTabs, ns.AuctionOwn, ns.AuctionWindow
local Key, Click, Text = env.Key, env.Click, env.Text
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end

-- Two auctions are up. The game holds them (GetNumOwnedAuctions reads 2).
fake.owned = {
    { auctionID = 21, itemKey = Key(2840), status = 0, quantity = 20, timeLeft = 2, buyoutAmount = 7000 },
    { auctionID = 23, itemKey = Key(2770), status = 0, quantity = 5, timeLeft = 1, buyoutAmount = 1500 },
}

fake.Open()
Window:SelectTab("auctions")
env.RunTimers(3)
suite.check("the tab asks for the auctions", fake.Count("QueryOwnedAuctions") == 1, fake.Count("QueryOwnedAuctions"))

-- No OWNED_AUCTIONS_UPDATED comes. A minute passes.
for _ = 1, 120 do env.RunTimers(0.5) end
local list = OwnUI.tabs.auctions.list
suite.check("after a minute the two auctions show", #list.data == 2,
    ("%d rows, the list reads %q, state %s"):format(#list.data, tostring(list.empty and Text(list.empty)), tostring(Own:State("auctions"))))

-- The same when the game says it dropped the request.
fake.Close()
fake.Open()
fake.calls = {}
Window:SelectTab("auctions")
env.RunTimers(3)
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
for _ = 1, 120 do env.RunTimers(0.5) end
suite.check("a dropped request is asked again", fake.Count("QueryOwnedAuctions") >= 2,
    ("asked %d time(s), state %s"):format(fake.Count("QueryOwnedAuctions"), tostring(Own:State("auctions"))))

-- After a cancel the list is asked for again, but again only the event fills it.
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
suite.check("the event fills the list", #list.data == 2, #list.data)
Click(list.rows[1])
local tab = OwnUI.tabs.auctions
Click(tab.cancel)
Confirm(tab.cancel)
suite.check("the cancel goes out", fake.Count("CancelAuction") == 1)
local gone = fake.Called("CancelAuction")[1]
for i = #fake.owned, 1, -1 do if fake.owned[i].auctionID == gone then table.remove(fake.owned, i) end end
env.Fire("AUCTION_CANCELED", gone)
for _ = 1, 60 do env.RunTimers(0.5) end
suite.check("the cancelled auction leaves the list without the event", #list.data == 1,
    ("%d rows still listed, the game has %d"):format(#list.data, C_AuctionHouse.GetNumOwnedAuctions()))

suite.done()
