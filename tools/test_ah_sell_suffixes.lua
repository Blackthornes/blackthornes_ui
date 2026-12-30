-- Two copies of one sword with different random suffixes in the bags, one of
-- Strength and one of the Monkey (a player's report on Tradeskills' Sell
-- list, 2026-12-30: one row for both). In Your Bags shows both, Post lists
-- the one picked, and what is told to Tradeskills names that copy.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_sell_suffixes")

local noted
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.SaleTotal = { NoteListed = function(_, id, _, _, link) noted = { id, link } end }
    _G.BlackthornesTS = ts
end })
local Selling, Window, Ready, TS = ns.AuctionSelling, ns.AuctionWindow, ns.AuctionReady, ns.Read.Tradeskills
local Click, Wait = env.Click, env.Wait

local function Link(suffix, name)
    return ("|cff1eff00|Hitem:2852::::::%d:|h[Raider Shortsword of %s]|h|r"):format(suffix, name)
end
local A, B = Link(17, "Strength"), Link(589, "the Monkey")
fake.Bag(0, 1, 2852, 1, { suffix = 17, link = A })
fake.Bag(0, 2, 2852, 1, { suffix = 589, link = B })

local rows = ns.SellBags:Read()
suite.check("In Your Bags has a row for each", #rows == 2 and rows[1].link ~= rows[2].link, #rows)
suite.check("one of each", rows[1].count == 1 and rows[2].count == 1)

local function Line(link, slot, price)
    return { itemID = 2852, label = link, link = link, bag = 0, slot = slot, count = 1, postQuantity = 1,
        unitPrice = price, postTotal = price }
end
local first, second = Line(A, 1, 4000), Line(B, 2, 9000)
tsfake.SetLines({ first, second })
fake.Open()
Window:SelectTab("sell")
Wait()
suite.check("Ready to Sell shows both", #Ready.list.data == 2)
Click(Ready.list.rows[2])
suite.check("the second row picks the Monkey", Selling.item and Selling.item.link == B)
suite.check("only its row is picked", TS:IsForItem(second, Selling.item) and not TS:IsForItem(first, Selling.item))

tsfake.states[B] = "listed"
suite.check("the state is that row's own", TS:LineState(second) == "listed" and TS:LineState(first) == nil)

Selling:SetPrice(8000, true)
ns.AuctionSell:KeepSoon("price")
env.RunTimers(1)
local kept = tsfake.Called("SetChosenPrice")
suite.check("a typed price is kept for the Monkey", kept and kept[3] == 8000 and kept[4] == B, kept and kept[4])

Selling:SetPrice(9000, true)
if not Selling:Post() then Selling:Post() end
local sent = fake.Called("PostItem")
suite.check("Post lists the Monkey", sent and sent[1].slotIndex == 2, sent and sent[1].slotIndex)
fake.bags[0][2] = nil
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 5)
suite.check("Tradeskills hears which copy went up", noted and noted[2] == B)
rows = ns.SellBags:Read()
suite.check("Strength is still there to sell", #rows == 1 and rows[1].link == A)

suite.done()
