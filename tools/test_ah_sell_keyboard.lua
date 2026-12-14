-- Finding 1. A box the player typed in keeps the keyboard until Enter, Tab
-- or Escape: a click on a button or a row does not take it (Tradeskills'
-- own UI/PostPanel.lua says so above CommitTyping). The fake game leaves
-- focus alone on a click too; SetFocus here is the click into the box.
-- Sell:FillForm skips a box that has the keyboard, so after the form changes
-- under it the box reads one number and Post sends another.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("box_keeps_keyboard")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function RowOf(id)
    for _, row in ipairs(Sell.bags.rows) do
        if row:IsShown() and row.data and row.data.itemID == id then return row end
    end
end
local function Pick(id)
    Click(RowOf(id))
    env.RunTimers(2.5)
    env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", id)
    env.RunTimers(0.1)
end
local function Posted()
    fake.calls = {}
    Click(Sell.postButton)
    return fake.Called("PostCommodity") or {}
end

fake.Bag(0, 1, 2840, 200)     -- Copper Bar
fake.Bag(0, 2, 2589, 40)      -- Linen Cloth
fake.commodities[2840] = { { unitPrice = 350, quantity = 200, auctionID = 3 } }
fake.commodities[2589] = { { unitPrice = 120, quantity = 10, auctionID = 9 } }
fake.Open()
Window:SelectTab("sell")

-- a. A price typed for one item, then another item picked.
Pick(2840)
Sell.price.boxes[1]:SetFocus()
env.Type(Sell.price.boxes[1], "5")                 -- 5g 3s 50c for Copper Bar
Pick(2589)
suite.check("a. Linen Cloth is picked", Selling.item.itemID == 2589)
suite.check("a. Price Each reads Linen Cloth's price", Sell.price:GetCopper() == Selling.price,
    ("the boxes read %d copper, the form holds %d"):format(Sell.price:GetCopper(), Selling.price or -1))
local post = Posted()
suite.check("a. Post sends the price the boxes read", post[4] == Sell.price:GetCopper(),
    ("boxes %d copper, sent %s"):format(Sell.price:GetCopper(), tostring(post[4])))
Sell.price:ClearFocus()

-- b. An amount typed for one item, then another item picked.
Pick(2840)
Sell.quantityBox:SetFocus()
env.Type(Sell.quantityBox, "5")
Pick(2589)
suite.check("b. Quantity reads what will go up", tonumber(Sell.quantityBox:GetText()) == Selling.quantity,
    ("the box reads %s, the form holds %s"):format(Sell.quantityBox:GetText(), tostring(Selling.quantity)))
post = Posted()
suite.check("b. Post sends the amount the box reads", post[3] == tonumber(Sell.quantityBox:GetText()),
    ("box %s, sent %s"):format(Sell.quantityBox:GetText(), tostring(post[3])))
Sell.quantityBox:ClearFocus()

-- c. An amount typed, then Max.
Pick(2840)
Sell.quantityBox:SetFocus()
env.Type(Sell.quantityBox, "5")
Click(Sell.maxButton)
suite.check("c. after Max the box reads all 200", Sell.quantityBox:GetText() == "200",
    ("the box reads %s, the form holds %s"):format(Sell.quantityBox:GetText(), tostring(Selling.quantity)))
Sell.quantityBox:ClearFocus()

-- d. A price typed, then a click on a listing to take its price.
Pick(2840)
Sell.price.boxes[1]:SetFocus()
env.Type(Sell.price.boxes[1], "9")
Click(Sell.listed.rows[1])                          -- 3s 50c
suite.check("d. a click on a listing shows its price in the boxes", Sell.price:GetCopper() == 350,
    ("the boxes read %d copper, the form holds %s"):format(Sell.price:GetCopper(), tostring(Selling.price)))

suite.done()
