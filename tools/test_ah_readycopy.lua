-- Sell with Tradeskills: a click on a Ready to Sell row picks the copy that
-- row is for. With two copies of one item that differ by their random
-- suffix, Tradeskills prices the one it would list (it says where that copy
-- sits); the form takes that copy, not the first by name.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_readycopy")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Selling, Window, Ready = ns.AuctionSelling, ns.AuctionWindow, ns.AuctionReady

local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait() env.RunTimers(2.5) end
local function Link(name) return "|cff1eff00|Hitem:2852|h[" .. name .. "]|h|r" end

local monkey, bear = Link("Bandit Cloak of the Monkey"), Link("Bandit Cloak of the Bear")
fake.Bag(0, 1, 2852, 1, { suffix = 5, link = monkey })
fake.Bag(1, 1, 2852, 1, { suffix = 3, link = bear })
fake.Bag(1, 2, 2840, 20)

-- Tradeskills prices the copy it would list: the first in the bags.
tsfake.SetLines({
    { itemID = 2852, label = monkey, link = monkey, bag = 0, slot = 1, count = 1, postQuantity = 1,
        unitPrice = 21000, postTotal = 21000 },
    { itemID = 2840, label = "Copper Bar", count = 20, postQuantity = 20, unitPrice = 380, postTotal = 7600 },
})

fake.Open()
Window:SelectTab("sell")
Wait()
suite.check("Ready to Sell shows", Ready.shown and #Ready.list.data == 2)
Click(Ready.list.rows[1])
local item = Selling.item
suite.check("an item is picked", item ~= nil and item.itemID == 2852)
suite.check("it is the copy the row is for", item and item.bag == 0 and item.slot == 1 and item.link == monkey,
    item and item.link)
suite.check("at that copy's price", Selling.price == 21000, Selling.price)

-- A row with no place (a stack, or an older Tradeskills): by its item, as before.
Click(Ready.list.rows[2])
suite.check("a row with no place picks by its item", Selling.item and Selling.item.itemID == 2840)

-- The copy moved since the row was worked out: the place holds another
-- item, so the row falls back to its item.
fake.Bag(0, 1, 2840, 5)
fake.Bag(0, 2, 2852, 1, { suffix = 5, link = monkey })
Click(Ready.list.rows[1])
suite.check("the place now holds something else: the same copy, by its link", Selling.item
    and Selling.item.itemID == 2852 and Selling.item.link == monkey, Selling.item and Selling.item.link)

suite.done()
