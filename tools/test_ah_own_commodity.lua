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
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Text(fs) return env.Plain(fs._text) end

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

suite.done()
