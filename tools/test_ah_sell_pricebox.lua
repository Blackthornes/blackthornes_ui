-- After a post, the Price Each boxes show something other than the price
-- Post will use, until the new listings search answers (forever if it is
-- lost). OnCreated re-picks the item (FillForm puts Tradeskills' value or
-- blank in the boxes), then puts the player's price back with only
-- Tell("form"), which draws Total and Post but not the boxes.
--
-- Steps (no Tradeskills): 20 Copper Bar, type 3s 50c, Quantity 5, Post. It
-- goes up. Expected: the boxes still say 3s 50c. Got: blank boxes, while
-- Total says 52s 50c and Post is lit at 3s 50c.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("sell_pricebox_after_post")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end

fake.Bag(0, 1, 2840, 20)
fake.Open()
Window:SelectTab("sell")
Click(Sell.bags.rows[1])
env.RunTimers(1)
env.Type(Sell.price.boxes[2], "3")
env.Type(Sell.price.boxes[3], "50")
env.Type(Sell.quantityBox, "5")
Click(Sell.postButton)
fake.bags[0][1].count = 15
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 101)
env.RunTimers(0.5)
suite.check("the boxes show the price Post will use",
    Sell.price:GetCopper() == Selling.price,
    "boxes " .. Sell.price:GetCopper() .. " (" .. Sell.price.silver:GetText() .. "s " .. Sell.price.copper:GetText()
    .. "c), Post uses " .. tostring(Selling.price) .. ", Total " .. Text(Sell.total)
    .. ", Post " .. (Sell.postButton:IsEnabled() and "lit" or "dark"))

suite.done()
