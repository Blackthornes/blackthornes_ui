-- Auctions tab: an owned commodity auction's buyoutAmount is the price of
-- ONE on this client (Tradeskills' Data/Auctions.lua, measured: "A
-- commodity's buyout is already the price of one ... dividing it by the
-- quantity read 20 Linen at 30c as 1c each"). Our row shows it as the
-- Buyout of the whole stack, while the same listing on another character
-- (Tradeskills' row) is drawn as unit x count. The fake game gives owned
-- buyouts as stack totals, which hides this.
--
-- Steps (Tradeskills loaded): 20 Linen Cloth up at 30c each on this
-- character, and the same on an alt. Open Auctions.
-- Expected: both rows' Buyout agree (6s for 20, or 30c each on both).
-- Got: yours 30c, the alt's 6s; Buyout sort puts them far apart.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("own_commodity_buyout")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Window = ns.AuctionWindow
local Key, Text = env.Key, env.Text

-- As Forever answers for a commodity: buyoutAmount is the unit price.
fake.owned = {
    { auctionID = 41, itemKey = Key(2589), status = 0, quantity = 20, timeLeft = 2, buyoutAmount = 30 },
}
tsfake.auctionRows = {
    { auctionID = 41, mine = true, itemID = 2589, quantity = 20, unit = 30, state = "cheapest" },
    { alt = true, who = "Alt-1", itemID = 2589, quantity = 20, unit = 30, state = "unknown" },
}

fake.Open()
Window:SelectTab("auctions")
env.RunTimers(2)
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.5)
local tab = ns.AuctionOwnTabs.tabs.auctions
local list = tab.list
suite.check("two rows: yours and the alt's", #list.data == 2, #list.data)
local mine, alt
for i, data in ipairs(list.data) do
    if data.alt then alt = list.rows[i] else mine = list.rows[i] end
end
local a, b = Text(mine.cells.buyout), Text(alt.cells.buyout)
suite.check("the same 20 Linen at 30c shows the same Buyout on both rows", a == b,
    "yours: " .. tostring(a) .. ", alt's: " .. tostring(b))

-- A sold commodity comes with the price of the whole stack instead: 24 sold
-- at 26s 69c each read 153g 73s 44c, 24 times too much.
fake.owned = {
    { auctionID = 51, itemKey = Key(2589), status = 1, quantity = 24, buyoutAmount = 64056 },
    { auctionID = 52, itemKey = Key(2589), status = 0, quantity = 24, timeLeft = 2, buyoutAmount = 2669 },
    { auctionID = 53, itemKey = Key(2589), status = 1, quantity = 1, buyoutAmount = 2669 },
    { auctionID = 54, itemKey = Key(2589), status = 1, quantity = 24, buyoutAmount = 0 },
}
tsfake.auctionRows = {}
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.5)
local byID, shown = {}, {}
for _, row in ipairs(ns.AuctionOwn:Rows("auctions")) do byID[row.auctionID] = row end
for i, data in ipairs(list.data) do shown[data.auctionID] = Text(list.rows[i].cells.buyout) end
suite.check("a sold stack's buyout is what the stack sold for", byID[51].buyout == 64056, byID[51].buyout)
suite.check("a sold stack's unit is the price of one", byID[51].unit == 2669, byID[51].unit)
suite.check("the same stack still up: buyout of the stack, unit of one",
    byID[52].buyout == 64056 and byID[52].unit == 2669, byID[52].buyout)
suite.check("both show the same Buyout on screen", shown[51] ~= nil and shown[51] == shown[52],
    "sold: " .. tostring(shown[51]) .. ", up: " .. tostring(shown[52]))
suite.check("one sold: 26s 69c", byID[53].buyout == 2669 and byID[53].unit == 2669, byID[53].buyout)
suite.check("sold with no buyout: none shown", byID[54].buyout == nil and byID[54].unit == nil, byID[54].buyout)

suite.done()
