-- Auctions with Tradeskills: your other characters' auctions come last,
-- under your own, however many there are. Yours keep Tradeskills' order.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_altsort")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
    _G.BlackthornesTS = tsfake.New()
end })
local OwnUI, Window = ns.AuctionOwnTabs, ns.AuctionWindow
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end

-- Eight of yours and four on another character, mixed in Tradeskills' list.
local ids = { 2840, 2852, 2770, 2589, 2592, 4306, 4338, 2318, 2319, 4234, 2835, 2836 }
fake.owned, tsfake.auctionRows = {}, {}
for i = 1, 12 do
    if i % 3 == 0 then
        tsfake.auctionRows[#tsfake.auctionRows + 1] = { alt = true, who = "Alt-1", itemID = ids[i],
            quantity = 1, unit = 100 * i, state = "unknown" }
    else
        fake.owned[#fake.owned + 1] = { auctionID = 100 + i, itemKey = Key(ids[i]), status = 0,
            quantity = 1, timeLeft = 2, buyoutAmount = 100 * i }
    end
end
for i = #fake.owned, 1, -1 do
    local own = fake.owned[i]
    tsfake.auctionRows[#tsfake.auctionRows + 1] = { auctionID = own.auctionID, mine = true,
        itemID = own.itemKey.itemID, quantity = 1, unit = own.buyoutAmount, state = "cheapest" }
end

local function Order(list)
    local out = {}
    for i, row in ipairs(list.data) do out[i] = row.alt and "alt" or tostring(row.tsOrder) end
    return table.concat(out, " ")
end

fake.Open()
Window:SelectTab("auctions")
env.RunTimers(2.5)
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
local tab = OwnUI.tabs.auctions
local list = tab.list
suite.check("twelve rows", #list.data == 12, #list.data)
suite.check("yours first in Tradeskills' order, the other character's last",
    Order(list) == "5 6 7 8 9 10 11 12 alt alt alt alt", Order(list))

-- One of yours sold: it leads, and the other character's still come last.
fake.owned[3].status = 1
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
suite.check("a sold one leads", list.data[1].sold == true)
local last = true
for i = 9, 12 do last = last and list.data[i].alt == true end
suite.check("the other character's are still last", last, Order(list))

-- A click on a heading keeps them last too.
list.OnSort("buyout", true)
last = true
for i = 9, 12 do last = last and list.data[i].alt == true end
suite.check("sorted by Buyout: still last", last, Order(list))

suite.done()
