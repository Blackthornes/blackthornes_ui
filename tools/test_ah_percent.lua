-- Tradeskills' "Show Percent of Value:" on our Buy pane: each price level
-- and listing shows its price as a percent of the item's Auction Value
-- (green under 90%, white to 110%, red over), with "Auction Value:" on the
-- row's hover. Off with the switch, and without Tradeskills.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_percent")

local auctionValue = { [2840] = 400, [2852] = 20000 }
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.ItemTooltip = {
        AuctionValue = function(_, id, link)
            if link and link:find("of the Monkey", 1, true) then return 10000 end
            return auctionValue[id]
        end,
    }
    _G.BlackthornesTS = ts
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return nil end }
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
end })
local Buy, Pane, Buying = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying
local ts = _G.BlackthornesTS

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait() env.RunTimers(2.5) end
local function Text(fs) return env.Plain(fs._text) end
local function Shown(list)
    for _, col in ipairs(list.columns) do
        if col.key == "pct" then return not col.hidden end
    end
end
local function Color(fs) return fs._textColor end
local function Is(fs, key)
    local c, want = Color(fs), { ns.Theme.Unpack(key) }
    return c and math.abs(c[1] - want[1]) < 0.01 and math.abs(c[2] - want[2]) < 0.01
end

tsfake.config.percentOfValue = false
fake.Open()
Buy:Search()
Wait()
fake.browse = {
    { itemKey = Key(2840), totalQuantity = 3425, minPrice = 349 },
    { itemKey = Key(2852), totalQuantity = 3, minPrice = 19000 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local function ResultRow(name)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.name == name then return row end
    end
end

fake.commodities[2840] = {
    { unitPrice = 349, quantity = 20, auctionID = 1 },
    { unitPrice = 360, quantity = 200, auctionID = 2 },
    { unitPrice = 450, quantity = 40, auctionID = 3 },
}
Click(ResultRow("Copper Bar"))
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
local prices = Pane.prices
suite.check("with Tradeskills' switch off, no percent", not Shown(prices)
    and Text(prices.rows[1].cells.pct) == "")

-- Turned on in Tradeskills: the pane redraws with it.
ts.Config:Set("percentOfValue", true)
local rows = prices.rows
suite.check("turned on, each price level shows its percent", Shown(prices)
    and Text(rows[1].cells.pct) == "87%" and Text(rows[2].cells.pct) == "90%" and Text(rows[3].cells.pct) == "113%",
    Text(rows[1].cells.pct) .. " " .. Text(rows[2].cells.pct) .. " " .. Text(rows[3].cells.pct))
suite.check("green under 90%", Is(rows[1].cells.pct, "good"))
suite.check("white from 90% to 110%", Is(rows[2].cells.pct, "text"))
suite.check("red over 110%", Is(rows[3].cells.pct, "bad"))
suite.check("the price stays as it was", env.CoinsText(rows[1]) == "3s 49c", env.CoinsText(rows[1]))

-- The hover: Auction Value: and its coins.
rows[1]:GetScript("OnEnter")(rows[1])
local tip = env.Plain(tostring(GameTooltip._lines[1]))
suite.check("the hover shows the Auction Value", tip == "Auction Value: 4s 0c", tip)
rows[1]:GetScript("OnLeave")(rows[1])

-- An item with no value gets no number.
auctionValue[2840] = nil
Buying:Reload()
Wait()
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("no Auction Value, no number", Text(prices.rows[1].cells.pct) == "")
rows[1]:GetScript("OnEnter")(rows[1])
suite.check("and no hover", not GameTooltip:IsShown())
auctionValue[2840] = 400

-- Listings: each buyout, per item when it holds a stack; a random suffix
-- has its own value.
fake.items[2852] = {
    { auctionID = 11, quantity = 1, minBid = 15000, buyoutAmount = 19000, timeLeft = 3 },
    { auctionID = 12, quantity = 2, minBid = 30000, buyoutAmount = 46000, timeLeft = 2 },
    { auctionID = 13, quantity = 1, minBid = 9000, buyoutAmount = 9000, timeLeft = 1,
        itemLink = "|cff1eff00|Hitem:2852::::::1|h[Copper Chain Pants of the Monkey]|h|r" },
    { auctionID = 14, quantity = 1, minBid = 15000, bidAmount = 15500, timeLeft = 0 },
}
Click(ResultRow("Copper Chain Pants"))
Wait()
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
local auctions = Pane.auctions
local function RowFor(id)
    for _, row in ipairs(auctions.rows) do
        if row:IsShown() and row.data and row.data.auctionID == id then return row end
    end
end
suite.check("each listing shows its percent", Shown(auctions) and Text(RowFor(11).cells.pct) == "95%",
    Text(RowFor(11).cells.pct))
suite.check("a stack is judged per item", Text(RowFor(12).cells.pct) == "115%", Text(RowFor(12).cells.pct))
suite.check("a random suffix by its own value", Text(RowFor(13).cells.pct) == "90%", Text(RowFor(13).cells.pct))
suite.check("a listing with no buyout has none", Text(RowFor(14).cells.pct) == "")

-- Gear never stacks: a count beside it says nothing about the price (an
-- 84s belt was read as 1s, a player's report, 2026-12-22).
ts.oneEach[2852] = true
Pane:Draw()
suite.check("gear is judged by its whole buyout", Text(RowFor(12).cells.pct) == "230%", Text(RowFor(12).cells.pct))
ts.oneEach[2852] = nil

-- Off again: gone.
ts.Config:Set("percentOfValue", false)
suite.check("turned off, the percent goes", not Shown(auctions))

-- Without Tradeskills' tooltip value, nothing.
ts.Config:Set("percentOfValue", true)
ts.ItemTooltip = nil
Pane:Draw()
suite.check("without its Auction Value, no number", Text(RowFor(11).cells.pct) == "")

suite.done()
