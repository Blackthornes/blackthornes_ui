-- A Post the game refused was counted as posted later. Selling.posted was
-- set by the Post click and cleared only by AUCTION_HOUSE_AUCTION_CREATED,
-- which never comes for a refused listing: not by the game's error, not by
-- the wait running out, not by closing the auction house. The next auction
-- that went up from anywhere (Tradeskills' List, the game's own window) was
-- then counted as ours: SaleTotal:NoteListed got the refused stack.
--
-- Steps (with Tradeskills): pick Copper Bar on Ready to Sell, click Post.
-- The game refuses it (no gold for the deposit). Click List on the Linen
-- Cloth row; Linen goes up. Expected: Tradeskills counts nothing from our
-- form. Got: 25 Copper Bar at 3s 80c.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("sell_refused")

local noted = {}
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.L.Format = function(key, ...) return string.format(key, ...) end
    ts.SaleTotal = { listed = 0, listings = 0, IsOn = function() return true end,
        Left = function() return 0, 0 end, Confirming = function() return false end }
    function ts.SaleTotal:NoteListed(itemID, quantity, unitPrice)
        noted[#noted + 1] = itemID .. " x" .. quantity .. " @" .. unitPrice
    end
    _G.BlackthornesTS = ts
end })
local Window, Sell, Ready, Selling = ns.AuctionWindow, ns.AuctionSell, ns.AuctionReady, ns.AuctionSelling
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Noted() return table.concat(noted, "; ") end
local function Wait(seconds) for _ = 1, seconds * 2 do env.RunTimers(0.5) end end

local function Stock()
    fake.bags[0] = {}
    fake.Bag(0, 1, 2840, 25)
    fake.Bag(0, 2, 2589, 10)
    tsfake.SetLines({
        { itemID = 2840, label = "Copper Bar", count = 25, postQuantity = 25, unitPrice = 380, postTotal = 9500 },
        { itemID = 2589, label = "Linen Cloth", count = 10, postQuantity = 10, unitPrice = 120, postTotal = 1200 },
    })
end

-- Opens our auction house on Sell and posts the Copper Bar from the form.
local function PostCopper()
    Stock()
    fake.Open()
    Window:SelectTab("sell")
    Wait(3)
    Click(Ready.list.rows[1])
    Wait(3)
    Click(Sell.postButton)
end

-- Linen goes up from Tradeskills' List on its row.
local function LinenGoesUp()
    fake.bags[0][2] = nil
    env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 77)
    Wait(3)
end

-- 1. The game says no.
PostCopper()
suite.check("our Post sent the Copper Bar", fake.Count("PostCommodity") == 1 and Selling.posted ~= nil)
env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
Wait(1)
LinenGoesUp()
suite.check("a Post the game refused is not counted when Linen goes up", #noted == 0, Noted())
fake.Close()
Wait(1)

-- 2. The game says nothing; the player waits a while.
noted = {}
fake.calls = {}
PostCopper()
suite.check("our Post sent the Copper Bar again", fake.Count("PostCommodity") == 1)
Wait(60)
LinenGoesUp()
suite.check("a Post that never went up is not counted a minute later", #noted == 0, Noted())
fake.Close()
Wait(1)

-- 3. The game says nothing; the player leaves and comes back.
noted = {}
PostCopper()
Wait(1)
fake.Close()
Wait(1)
fake.Open()
Wait(1)
LinenGoesUp()
suite.check("a Post that never went up is not counted after closing and coming back", #noted == 0, Noted())

-- 4. The game's own window: the player swaps after a refused Post and
-- lists Linen there.
noted = {}
fake.Close()
Wait(1)
PostCopper()
env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
Click(Window.frame.gameAH)
Wait(1)
suite.check("the game's window is in use", not ns.AuctionHouse:IsOurs())
LinenGoesUp()
suite.check("a refused Post is not counted for a listing in the game's window", #noted == 0, Noted())
ns.AuctionHouse:UseGame(false)
fake.Close()
Wait(1)

-- 5. A Post that goes up is still counted, once.
noted = {}
PostCopper()
fake.bags[0][1] = nil
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 78)
Wait(1)
suite.check("a Post that went up is counted", Noted() == "2840 x25 @380", Noted())
LinenGoesUp()
suite.check("and only once", #noted == 1, Noted())

-- 6. Without Tradeskills nothing is counted, and a refused Post does no harm.
local ns2 = env.Load(nil, { before = function() fake.Install(env) end })
fake.bags[0] = {}
fake.Bag(0, 1, 2840, 25)
fake.Open()
ns2.AuctionWindow:SelectTab("sell")
Wait(3)
ns2.AuctionSelling:Pick(ns2.SellBags:Read()[1])
ns2.AuctionSelling:SetPrice(380, true)
suite.check("without Tradeskills: our Post sends", ns2.AuctionSelling:Post() == true)
env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
Wait(1)
suite.check("without Tradeskills: the refused Post is forgotten", ns2.AuctionSelling.posted == nil)

suite.done()
