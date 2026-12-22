-- More than the player's gold: the price turns red and the button that
-- would spend it goes grey, for goods sold by the piece, for gear and on
-- Bids. Both come back as soon as there is gold enough.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_cant_pay")

local ME = "Player-1-0001"
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and ME or nil end
end })
local Buy, Pane, Buying, Window = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying, ns.AuctionWindow
local OwnUI, Theme, Glass = ns.AuctionOwnTabs, ns.Theme, ns.Glass

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Money(copper)
    env.money = copper
    env.Fire("PLAYER_MONEY")
    env.RunTimers(0.2)
end
local BAD = Theme.Paint("bad", "\1"):match("^(.-)\1")
local function Red(text) return text ~= nil and text:find(BAD, 1, true) ~= nil end
-- Every number of it red: none left in a coin's own color.
local function AllRed(text)
    if not Red(text) then return false end
    for _, key in ipairs({ "gold", "silver", "copper" }) do
        if text:find(Theme.Paint(key, "\1"):match("^(.-)\1"), 1, true) then return false end
    end
    return true
end
-- The words and coins, whatever their color.
local function Bare(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function RowCoins(row)
    return (row.coins[1]._text or "") .. (row.coins[2]._text or "") .. (row.coins[3]._text or "")
end
local function BoxRed(money)
    local r, g, b = money.gold:GetTextColor()
    local br, bg, bb = Theme.Unpack("bad")
    return math.abs(r - br) + math.abs(g - bg) + math.abs(b - bb) < 0.01
end
local function ResultRow(name)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.name == name then return row end
    end
end

fake.Open()
Buy:Search()
env.RunTimers(2.5)
fake.browse = {
    { itemKey = Key(2840), totalQuantity = 3425, minPrice = 349 },
    { itemKey = Key(2852), totalQuantity = 4, minPrice = 19000 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)

--------------------------------------------------------------------------------
-- 1. Goods sold by the piece
--------------------------------------------------------------------------------

env.money = 20 * 349
fake.commodities[2840] = { { quantity = 200, unitPrice = 349 }, { quantity = 500, unitPrice = 360 } }
Click(ResultRow("Copper Bar"))
env.RunTimers(2.5)
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.2)
env.Type(Pane.quantityBox, "20")
suite.check("just enough gold: Buy Now is lit", Pane.buyButton:IsEnabled())
suite.check("and Total is in coin colors", not Red(Pane.total._text) and Bare(Pane.total._text):find("69", 1, true) ~= nil,
    Pane.total._text)
env.Type(Pane.quantityBox, "21")
suite.check("one more than you can pay for: Buy Now is grey", not Pane.buyButton:IsEnabled())
suite.check("and every number of Total is red", AllRed(Pane.total._text), Pane.total._text)
suite.check("beside the same coins", Bare(Pane.total._text) == Bare(Glass.Coins(21 * 349, ns.AuctionSell.TOTAL_COIN)), Pane.total._text)
Click(Pane.maxButton)
suite.check("Max is what you can pay for, so it is lit", Buying.quantity == 20 and Pane.buyButton:IsEnabled())
env.Type(Pane.quantityBox, "21")
Money(21 * 349)
suite.check("gold comes in: lit again without a click", Pane.buyButton:IsEnabled() and not Red(Pane.total._text))
Money(100)
suite.check("gold goes: grey again", not Pane.buyButton:IsEnabled() and AllRed(Pane.total._text))

-- The game's price may be more than the listings showed.
Money(21 * 349)
Click(Pane.buyButton)
env.Fire("COMMODITY_PRICE_UPDATED", 400, 21 * 400)
env.RunTimers(0.6)
suite.check("the game asks more than you have: Confirm is grey", env.Plain(Pane.buyButton.label._text) == "Confirm"
    and not Pane.buyButton:IsEnabled() and AllRed(Pane.total._text))
Money(21 * 400)
suite.check("enough for it: Confirm is lit", Pane.buyButton:IsEnabled() and not Red(Pane.total._text))
Buying:Cancel()

-- Gold the game won't tell never blocks a buy.
local real = _G.GetMoney
_G.GetMoney = function() return nil end
Pane:Draw()
suite.check("gold not known: nothing is blocked", Pane.buyButton:IsEnabled() and not Red(Pane.total._text))
_G.GetMoney = real

--------------------------------------------------------------------------------
-- 2. Gear
--------------------------------------------------------------------------------

env.money = 18000
fake.items[2852] = {
    { auctionID = 11, quantity = 1, minBid = 15000, buyoutAmount = 19000, timeLeft = 2 },
    { auctionID = 12, quantity = 1, minBid = 21000, bidAmount = 20000, buyoutAmount = 30000, timeLeft = 2, bidder = ME },
    { auctionID = 13, quantity = 1, minBid = 17000, timeLeft = 2 },
}
Click(ResultRow("Copper Chain Pants"))
env.RunTimers(2.5)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.2)
local function Listing(id)
    for _, row in ipairs(Pane.auctions.rows) do
        if row:IsShown() and row.data and row.data.auctionID == id then return row end
    end
end
Click(Listing(11))
suite.check("a buyout over your gold: Buy Now is grey", not Pane.buyoutButton:IsEnabled())
suite.check("and the price picked is red", AllRed(RowCoins(Listing(11))), RowCoins(Listing(11)))
suite.check("a price you did not pick keeps its colors", not Red(RowCoins(Listing(12))))
suite.check("a bid you can pay is lit", Pane.bidButton:IsEnabled() and not BoxRed(Pane.bidMoney))
env.Type(Pane.bidMoney.gold, "1")
env.Type(Pane.bidMoney.silver, "81")
suite.check("a bid over your gold: Bid is grey", not Pane.bidButton:IsEnabled())
suite.check("and the bid is red", BoxRed(Pane.bidMoney))
env.Type(Pane.bidMoney.silver, "80")
suite.check("a bid of all your gold is lit", Pane.bidButton:IsEnabled() and not BoxRed(Pane.bidMoney))
-- A bid over the buyout pays the buyout, no more.
Money(19000)
env.Type(Pane.bidMoney.gold, "5")
suite.check("a bid over the buyout costs the buyout", Pane.bidButton:IsEnabled() and not BoxRed(Pane.bidMoney))
Money(18000)
suite.check("a buyout over your gold: that bid is grey too", not Pane.bidButton:IsEnabled() and BoxRed(Pane.bidMoney))
-- The highest bid is yours: only the rest is paid.
Click(Listing(12))
suite.check("raising your own bid costs the difference", Pane.bidButton:IsEnabled())
suite.check("and so does its buyout", Pane.buyoutButton:IsEnabled() and not Red(RowCoins(Listing(12))))
Money(9999)
suite.check("a copper short of it: grey and red", not Pane.buyoutButton:IsEnabled() and AllRed(RowCoins(Listing(12))))
Money(10 ^ 7)
suite.check("plenty of gold: both lit", Pane.buyoutButton:IsEnabled() and Pane.bidButton:IsEnabled()
    and not Red(RowCoins(Listing(12))))
Money(10)
Click(Listing(13))
suite.check("bids only, over your gold: both grey", not Pane.bidButton:IsEnabled() and not Pane.buyoutButton:IsEnabled())

--------------------------------------------------------------------------------
-- 3. Bids
--------------------------------------------------------------------------------

fake.bids = {
    { auctionID = 31, itemKey = Key(2852), quantity = 1, timeLeft = 2, bidAmount = 9000, minBid = 9500, buyoutAmount = 19000, bidder = "Player-1-0002" },
    { auctionID = 32, itemKey = Key(2840), quantity = 1, timeLeft = 2, bidAmount = 8000, minBid = 8500, buyoutAmount = 12000, bidder = ME },
}
env.money = 9499
Window:SelectTab("bids")
env.RunTimers(2.5)
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
local tab = OwnUI.tabs.bids
local function BidRow(id)
    for _, row in ipairs(tab.list.rows) do
        if row:IsShown() and row.data and row.data.auctionID == id then return row end
    end
end
local function BuyoutText(id) return RowCoins({ coins = BidRow(id).buyoutCoins }) end
Click(BidRow(31))
suite.check("Bids: outbid and short of the next bid: both grey", not Pane.bidButton:IsEnabled() and not Pane.buyoutButton:IsEnabled())
suite.check("the bid and the buyout are red", BoxRed(Pane.bidMoney) and AllRed(BuyoutText(31)))
suite.check("the one not picked is not", not Red(BuyoutText(32)))
Money(9500)
suite.check("gold for the bid comes in: Bid is lit, Buy Now is not", Pane.bidButton:IsEnabled() and not Pane.buyoutButton:IsEnabled()
    and not BoxRed(Pane.bidMoney))
Money(19000)
suite.check("gold for the buyout too: both lit", Pane.bidButton:IsEnabled() and Pane.buyoutButton:IsEnabled()
    and not Red(BuyoutText(31)))
env.Type(Pane.bidMoney.gold, "5")
suite.check("Bids: a bid over the buyout costs the buyout", Pane.bidButton:IsEnabled() and not BoxRed(Pane.bidMoney))
Money(4000)
Click(BidRow(32))
suite.check("Bids: the high bid is yours, so only the rest is paid", Pane.bidButton:IsEnabled() and Pane.buyoutButton:IsEnabled())
Money(3999)
suite.check("a copper short of the rest: Buy Now is grey", Pane.bidButton:IsEnabled() and not Pane.buyoutButton:IsEnabled())

suite.done()
