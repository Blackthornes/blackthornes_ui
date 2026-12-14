-- Finding 6. The bags change while an item is in the form.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("bags_change")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end
local function RowOf(id)
    for _, row in ipairs(Sell.bags.rows) do
        if row:IsShown() and row.data and row.data.itemID == id then return row end
    end
end

fake.Bag(0, 1, 2840, 25)
fake.Bag(1, 1, 2852, 1)
fake.Open()
Window:SelectTab("sell")

--------------------------------------------------------------------------------
-- 3. The bags change under the form
--------------------------------------------------------------------------------
Click(RowOf(2840))
env.RunTimers(2.5)
fake.commodities[2840] = { { unitPrice = 350, quantity = 200, auctionID = 3 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.2)
suite.check("25 bars, Post lit", Selling.quantity == 25 and Sell.postButton:IsEnabled())
fake.bags[0][1].count = 10            -- fifteen are used for a craft
env.Fire("BAG_UPDATE", 0)
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(1)
fake.calls = {}
local lit = Sell.postButton:IsEnabled()
if lit then Click(Sell.postButton) end
suite.check("with 10 left, Post is not lit over an amount of 25 that can't go up",
    not (lit and fake.Count("PostCommodity") == 0),
    ("Quantity reads %s, Post lit: %s, a click sent %d listing(s)"):format(Sell.quantityBox:GetText(), tostring(lit), fake.Count("PostCommodity")))
fake.bags[0][1] = nil                 -- the rest leave the bags
env.Fire("BAG_UPDATE", 0)
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(1)
suite.check("gone from the bags: the form lets the item go", Selling.item == nil,
    ("the form still shows %s, Post lit: %s"):format(tostring(Selling.item and Selling.item.name), tostring(Sell.postButton:IsEnabled())))

suite.done()
