-- A bag item put up the game's way (right-click at the auction house) is
-- picked on our Sell tab, and the game's own window, faded under ours, goes
-- to its Sell view (its SetPostItem shows CommoditiesSellFrame or
-- ItemSellFrame) for the rest of the visit. Tradeskills' gate holds every
-- request that isn't urgent while that view shows (its
-- AHQueue:PlayerIsSelling reads the game's Sell frames), so a Scan, Snipe
-- or our Buy tab's "more results" never went out. Under ours that view is
-- unseen: the gate must not hold for it. With ours put away, the game's
-- Sell view counts again.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_sell_gamesell")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
    -- The game's window and its two Sell views, as retail builds them.
    local game = _G.AuctionHouseFrame
    game.CommoditiesSellFrame = env.New("Frame", game)
    game.ItemSellFrame = env.New("Frame", game)
    game.CommoditiesSellFrame:Hide()
    game.ItemSellFrame:Hide()
    function game:SetPostItem(location)
        local commodity = C_AuctionHouse.GetItemCommodityStatus(location) == Enum.ItemCommodityStatus.Commodity
        self.CommoditiesSellFrame:SetShown(commodity)
        self.ItemSellFrame:SetShown(not commodity)
    end
end })

-- Tradeskills' gate: ours does the queueing; its "is the player selling"
-- check reads the game's Sell frames, as its Core/AHQueue.lua does.
local gate = { PRIORITY = { urgent = 10, normal = 50, scan = 90 } }
function gate:Request(opts) return ns.AHQueue:Request(opts) end
function gate:Cancel(...) return ns.AHQueue:Cancel(...) end
function gate:PlayerIsSelling()
    local frame = _G.AuctionHouseFrame
    for _, name in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
        local sub = frame[name]
        if sub and sub:IsShown() then return true end
    end
    return false
end
_G.BlackthornesTS.AHQueue = gate

local Window, Selling = ns.AuctionWindow, ns.AuctionSelling
suite.check("our auction house uses Tradeskills' gate", ns.Gate() == gate)

fake.Bag(0, 1, 2840, 20)
fake.Open()
env.RunTimers(1)
suite.check("nothing held before", gate:PlayerIsSelling() == false)

-- The player right-clicks Copper Bar in the bags: the game hands it over.
_G.AuctionHouseFrame:SetPostItem(ItemLocation:CreateFromBagAndSlot(0, 1))
env.RunTimers(1)
suite.check("our Sell tab took it", Window.current == "sell" and Selling.item and Selling.item.itemID == 2840)
suite.check("the game's Sell view is up under ours, unseen",
    _G.AuctionHouseFrame.CommoditiesSellFrame:IsShown() and _G.AuctionHouseFrame:GetAlpha() < 0.05)
suite.check("under ours, the unseen Sell view holds nothing", gate:PlayerIsSelling() == false)

-- Ours put away: the game's window is the player's again.
fake.Close()
env.RunTimers(0.5)
suite.check("ours put away: the game's Sell view counts again", gate:PlayerIsSelling() == true)

suite.done()
