-- Random suffixes ("of the Monkey") in our auction house. A hover shows one
-- auction's own card, stats and all, on the results and on the listings (the
-- group's card says only "may vary in stats"), and Value reads the suffix's
-- own price: every suffix of one item showed the same mixed price, so a fair
-- Monkey read 288% (the owner's screenshot, 2026-12-28).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_suffix_copy")

local ITEM, MONKEY, WOLF, OWL = 2852, 14455, 14306, 14312
local MIXED = 3390
local own = { [MONKEY] = 14201, [WOLF] = 3504 }
local MONKEY_LINK = "|cff1eff00|Hitem:2852::::::::18:1485:::1:12721|h[Copper Chain Pants of the Monkey]|h|r"
local learned = {}

-- As Tradeskills answers a link: its suffix's own price, else the item's.
local function ValueOf(link)
    local suffix = type(link) == "string" and tonumber(link:match("^item:%d+:0:0:0:0:0:(%d+)$"))
    return own[suffix] or MIXED
end

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.Prices = ts.Prices or {}
    ts.Prices.GetLinkValue = function(_, link) return ValueOf(link) end
    ts.Prices.LearnSuffix = function(_, link, suffix) learned[#learned + 1] = { link, suffix } end
    ts.ItemTooltip = { AuctionValue = function(_, _, link) return ValueOf(link) end }
    _G.BlackthornesTS = ts
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return MIXED end }
end })
local Buy, Pane = ns.AuctionBuy, ns.AuctionBuyPane
local Click, Text, Wait = env.Click, env.Text, env.Wait

-- What each hover was drawn from.
local tip, drawn = _G.GameTooltip, nil
function tip:SetItemKey(id, _, suffix) drawn = { "key", id, suffix } end
function tip:SetHyperlink(link, _, _, hideVendor) drawn = { "link", link, hideVendor } end

local function Key(suffix)
    local key = env.Key(ITEM)
    key.itemSuffix = suffix
    return key
end

tsfake.config.percentOfValue = false
fake.samples[ITEM .. ":" .. MONKEY] = MONKEY_LINK
fake.Open()
Buy:Search()
Wait()
fake.browse = {
    { itemKey = Key(MONKEY), totalQuantity = 3, minPrice = 9758 },
    { itemKey = Key(WOLF), totalQuantity = 1, minPrice = 2070 },
    { itemKey = Key(OWL), totalQuantity = 1, minPrice = 5000 },
    { itemKey = Key(0), totalQuantity = 1, minPrice = 3390 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)

local function ResultRow(suffix)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.itemKey.itemSuffix == suffix then return row end
    end
end
local function Hover(row)
    drawn = nil
    row:GetScript("OnEnter")(row)
    return drawn or {}
end

-- Value.
local function Percent(suffix) return Text(ResultRow(suffix).cells.value) end
suite.check("the Monkey by its own price", Percent(MONKEY) == "69%", Percent(MONKEY))
suite.check("the Wolf by its own", Percent(WOLF) == "59%", Percent(WOLF))
suite.check("a suffix with no price of its own by the item's", Percent(OWL) == "147%", Percent(OWL))
suite.check("a plain copy by the item's", Percent(0) == "100%", Percent(0))

-- The results' hover.
local got = Hover(ResultRow(MONKEY))
suite.check("the hover shows one auction's own card", got[1] == "link" and got[2] == MONKEY_LINK, tostring(got[2]))
suite.check("with no vendor price, as the game's window", got[3] == true)
suite.check("Tradeskills learns which suffix the link is", learned[1] and learned[1][1] == MONKEY_LINK
    and learned[1][2] == MONKEY)
got = Hover(ResultRow(WOLF))
suite.check("no auction to show: the group's card", got[1] == "key" and got[3] == WOLF, tostring(got[1]))
local sample = _G.C_AuctionHouse.GetItemKeySampleLink
_G.C_AuctionHouse.GetItemKeySampleLink = nil
suite.check("a client without the call: the group's card", Hover(ResultRow(MONKEY))[1] == "key")
_G.C_AuctionHouse.GetItemKeySampleLink = sample

-- The listings: the pane's Value, and each listing's hover.
fake.items[ITEM] = {
    { auctionID = 21, quantity = 1, minBid = 9000, buyoutAmount = 9758, timeLeft = 3, itemLink = MONKEY_LINK },
    { auctionID = 22, quantity = 1, minBid = 9000, buyoutAmount = 30000, timeLeft = 1 },
}
Click(ResultRow(MONKEY))
Wait()
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(MONKEY))
env.RunTimers(0.1)
local value = env.Plain(Text(Pane.value))
suite.check("the pane's Value is the Monkey's own", value:find("1g 42s 1c", 1, true) ~= nil, value)
local function Listing(id)
    for _, row in ipairs(Pane.auctions.rows) do
        if row:IsShown() and row.data and row.data.auctionID == id then return row end
    end
end
local row = Listing(21)
got = Hover(row)
suite.check("a listing's hover shows its own card", got[1] == "link" and got[2] == MONKEY_LINK, tostring(got[1]))
suite.check("it is up", tip:IsOwned(row) and tip:IsShown())
row:GetScript("OnLeave")(row)
suite.check("and goes when the mouse leaves", not tip:IsShown())
suite.check("a listing with no link has no card", Hover(Listing(22))[1] == nil)

local ts = _G.BlackthornesTS
ts.Config:Set("percentOfValue", true)
Pane:Draw()
suite.check("a listing with no link is judged by the suffix's price", Text(Listing(22).cells.pct) == "211%",
    Text(Listing(22).cells.pct))
ts.Config:Set("percentOfValue", false)

-- The Sell tab starts from the suffix's own price too.
local TS = ns.Read.Tradeskills
suite.check("a key's own price", TS:Price(ITEM, Key(MONKEY)) == 14201)
suite.check("no key, the item's", TS:Price(ITEM) == MIXED)
ts.Prices.GetLinkValue = nil
suite.check("an older Tradeskills: the item's", TS:Price(ITEM, Key(MONKEY)) == MIXED)

suite.done()
