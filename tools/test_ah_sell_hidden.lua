-- The Sell tab out of sight kept searching. Each auction that went up
-- (AUCTION_HOUSE_AUCTION_CREATED, from anyone) sent a search for the item
-- picked on Sell, even with the game's window in use after "Blizzard AH",
-- through the throttled channel the game's window needs.
--
-- Steps: pick Copper Bar on Sell, click Blizzard AH, list a Bronze Tube in
-- the game's window. Expected: no search of ours. Got: one for Copper Bar.
-- Back on Sell, the listings are asked again, as they were before.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("sell_hidden")

local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait(seconds) for _ = 1, seconds * 2 do env.RunTimers(0.5) end end

-- Each run: with Tradeskills (its Ready to Sell list) or without (our bags).
local function Run(withTS)
    local tag = withTS and "with Tradeskills: " or "without Tradeskills: "
    local ns = env.Load(nil, { before = function()
        fake.Install(env)
        if withTS then
            local ts = tsfake.New()
            ts.L.Format = function(key, ...) return string.format(key, ...) end
            _G.BlackthornesTS = ts
        end
    end })
    local Window, Sell, Ready, Selling, AH = ns.AuctionWindow, ns.AuctionSell, ns.AuctionReady, ns.AuctionSelling, ns.AuctionHouse
    fake.bags[0] = {}
    fake.Bag(0, 1, 2840, 20)
    fake.Bag(0, 2, 2852, 1)
    if withTS then
        tsfake.SetLines({
            { itemID = 2840, label = "Copper Bar", count = 20, postQuantity = 20, unitPrice = 380, postTotal = 7600 },
            { itemID = 2852, label = "Bronze Tube", count = 1, postQuantity = 1, unitPrice = 21000, postTotal = 21000 },
        })
    end
    local function Searches() return fake.Count("SendSearchQuery") end
    local function Created(id)
        env.Fire("AUCTION_HOUSE_AUCTION_CREATED", id)
        Wait(3)
    end

    fake.Open()
    Window:SelectTab("sell")
    Wait(3)
    Click(withTS and Ready.list.rows[1] or Sell.bags.rows[1])
    Wait(3)
    suite.check(tag .. "Copper Bar picked on Sell", Selling.item and Selling.item.itemID == 2840)

    -- 1. The game's window in use.
    Click(Window.frame.gameAH)
    Wait(2)
    suite.check(tag .. "the game's window is in use", not AH:IsOurs() and not Window.frame:IsShown())
    local before = Searches()
    fake.bags[0][2] = nil
    Created(7)
    suite.check(tag .. "nothing of ours searches while the game's window is in use",
        Searches() == before, (Searches() - before) .. " searches")
    suite.check(tag .. "the form keeps its item", Selling.item and Selling.item.itemID == 2840)

    -- Back to ours: it opens on Buy, so Sell still asks nothing.
    AH:UseGame(false)
    Wait(3)
    before = Searches()
    Window:SelectTab("sell")
    Wait(1)
    suite.check(tag .. "back on Sell, its listings are asked again", Searches() == before + 1,
        (Searches() - before) .. " searches")

    -- 2. Another tab of ours in view.
    Window:SelectTab("bids")
    Wait(3)
    before = Searches()
    Created(8)
    suite.check(tag .. "nothing searches for Sell while Bids shows", Searches() == before,
        (Searches() - before) .. " searches")
    Window:SelectTab("sell")
    Wait(1)
    suite.check(tag .. "Sell shows: asked again", Searches() == before + 1, (Searches() - before) .. " searches")
    before = Searches()
    Window:SelectTab("buy")
    Wait(1)
    Window:SelectTab("sell")
    Wait(1)
    suite.check(tag .. "nothing went up meanwhile: not asked again", Searches() == before,
        (Searches() - before) .. " searches")

    -- 3. Folded on Sell.
    Window:SetFolded(true)
    before = Searches()
    Created(9)
    suite.check(tag .. "nothing searches while folded", Searches() == before, (Searches() - before) .. " searches")
    Window:SetFolded(false)
    Wait(1)
    suite.check(tag .. "unfolded: asked again", Searches() == before + 1, (Searches() - before) .. " searches")

    -- 4. Sell in view: a listing that goes up asks at once, as before.
    before = Searches()
    Created(10)
    suite.check(tag .. "Sell in view asks after a listing goes up", Searches() == before + 1,
        (Searches() - before) .. " searches")

    fake.Close()
    Wait(1)
end

Run(true)
Run(false)

suite.done()
