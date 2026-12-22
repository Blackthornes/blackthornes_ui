-- A Confirm armed on the Bids or Auctions tab was lost when the other list
-- came in. AuctionOwn kept one armed Confirm and, on every list answer,
-- dropped it unless that list held its auction. OWNED_AUCTIONS_UPDATED
-- (Tradeskills reading the player's auctions, or our own Auctions answer
-- coming late) dropped a bid armed on the Bids tab, without a redraw: the
-- button still read Confirm, and its click armed again instead of bidding.
--
-- Steps: Bids tab, pick a bid, click Buy Now (Confirm). The game sends
-- the player's auctions. Click Confirm. Expected: the buyout is placed.
-- Got: nothing; a second click placed it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("own_armed")

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end
local function Label(button) return env.Plain(button.label._text) end

local function Run(withTS)
    local tag = withTS and "with Tradeskills: " or "without Tradeskills: "
    local ns = env.Load(nil, { before = function()
        fake.Install(env)
        _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
        if withTS then
            local ts = tsfake.New()
            ts.L.Format = function(key, ...) return string.format(key, ...) end
            _G.BlackthornesTS = ts
        end
    end })
    local Own, OwnUI, Window = ns.AuctionOwn, ns.AuctionOwnTabs, ns.AuctionWindow
    local Buying, Pane = ns.AuctionBuying, ns.AuctionBuyPane
    fake.Open()
    fake.owned = { { auctionID = 21, itemKey = Key(2840), status = 0, quantity = 20, timeLeft = 2, buyoutAmount = 350 } }
    fake.bids = { { auctionID = 31, itemKey = Key(2852), minBid = 16000, bidAmount = 15500, buyoutAmount = 20000,
        timeLeft = 1, bidder = "Player-1-0002" } }

    -- 1. Bids: Buy Now armed, then the player's auctions come in.
    Window:SelectTab("bids")
    env.RunTimers(2.5)
    env.Fire("BIDS_UPDATED")
    local bids = OwnUI.tabs.bids
    Click(bids.list.rows[1])
    Click(Pane.buyoutButton)
    suite.check(tag .. "Buy Now reads Confirm", Label(Pane.buyoutButton) == "Confirm" and Buying.armed ~= nil)
    env.Fire("OWNED_AUCTIONS_UPDATED")
    env.RunTimers(0.2)
    suite.check(tag .. "the player's auctions coming in keep the Confirm", Buying.armed ~= nil
        and Label(Pane.buyoutButton) == "Confirm")
    Confirm(Pane.buyoutButton)
    suite.check(tag .. "one click on Confirm buys it out", fake.Count("PlaceBid") == 1)
    env.RunTimers(1)

    -- 2. Auctions: Cancel armed, then the player's bids come in.
    Window:SelectTab("auctions")
    env.RunTimers(2.5)
    env.Fire("OWNED_AUCTIONS_UPDATED")
    local auctions = OwnUI.tabs.auctions
    local row
    for _, r in ipairs(auctions.list.rows) do
        if r:IsShown() and r.data and r.data.auctionID == 21 then row = r end
    end
    Click(row)
    Click(auctions.cancel)
    suite.check(tag .. "Cancel reads Confirm", Label(auctions.cancel) == "Confirm")
    env.Fire("BIDS_UPDATED")
    env.RunTimers(0.2)
    suite.check(tag .. "the player's bids coming in keep the Confirm", Own.armed ~= nil
        and Label(auctions.cancel) == "Confirm")
    Confirm(auctions.cancel)
    suite.check(tag .. "one click on Confirm cancels it", fake.Count("CancelAuction") == 1)

    -- 3. Its own list without the auction: the Confirm goes, and says so.
    Click(row)
    Click(auctions.cancel)
    suite.check(tag .. "Cancel reads Confirm again", Label(auctions.cancel) == "Confirm")
    fake.owned = {}
    env.Fire("OWNED_AUCTIONS_UPDATED")
    env.RunTimers(0.2)
    suite.check(tag .. "its auction gone: the Confirm goes", Own.armed == nil)
    fake.owned = { { auctionID = 22, itemKey = Key(2840), status = 0, quantity = 5, timeLeft = 2, buyoutAmount = 350 } }

    Window:SelectTab("bids")
    env.RunTimers(2.5)
    env.Fire("BIDS_UPDATED")
    Click(bids.list.rows[1])
    Click(Pane.buyoutButton)
    fake.bids = {}
    env.Fire("BIDS_UPDATED")
    env.RunTimers(0.2)
    suite.check(tag .. "its bid gone: the Confirm goes", Buying.armed == nil)
    suite.check(tag .. "and the button says so", Label(Pane.buyoutButton) == "Buy Now", Label(Pane.buyoutButton))

    -- 4. The game's window: a Confirm armed in ours does not carry over,
    -- and the lists the game's window asks for arm nothing.
    fake.bids = { { auctionID = 32, itemKey = Key(2852), minBid = 16000, bidAmount = 15500, buyoutAmount = 20000,
        timeLeft = 1, bidder = "Player-1-0002" } }
    env.Fire("BIDS_UPDATED")
    Click(bids.list.rows[1])
    Click(Pane.buyoutButton)
    local placed = fake.Count("PlaceBid")
    Click(Window.frame.gameAH)
    env.RunTimers(1)
    suite.check(tag .. "the game's window in use: our Confirm is dropped", not ns.AuctionHouse:IsOurs() and Buying.armed == nil)
    env.Fire("OWNED_AUCTIONS_UPDATED")
    env.Fire("BIDS_UPDATED")
    env.RunTimers(1)
    suite.check(tag .. "and nothing is bid", fake.Count("PlaceBid") == placed and Buying.armed == nil)
    ns.AuctionHouse:UseGame(false)
    env.RunTimers(1)

    fake.Close()
    env.RunTimers(1)
end

Run(false)
Run(true)

suite.done()
