-- A bait listing: one listing far under the rest, put up so the next seller
-- undercuts it and lists far under value. Tradeskills' Ready to Sell leaves
-- a lone low listing out of the price to beat (its Prices:Summarise), asks
-- before a price far under the usual one goes up (Posting:FarUnderUsual),
-- and never lists under what a vendor pays. Our own Sell form started
-- Price Each at the cheapest listing anyone had, and Post listed it at once.
--
-- Steps (Tradeskills loaded): 20 Copper Bar in the bags. Listed: one at 1c,
-- then 1g each and up. Pick it. Expected: Price Each 1g, the 1c left out.
-- Got: 1c.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_sell_bait")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.L.Format = function(key, ...) return string.format(ts.L[key], ...) end
    _G.BlackthornesTS = ts
end })
local Sell, Selling, Window, Wheel = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow, ns.AuctionWheel
local L = _G.BlackthornesTS.L
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end
local function Warning() return Sell.warning:IsShown() and Text(Sell.warning) or nil end
local function PostWords() return Text(Sell.postButton.label) end

local ID = 2840
fake.Bag(0, 1, ID, 20)
fake.Open()
Window:SelectTab("sell")
env.RunTimers(1)

local function Level(price, quantity, own)
    return { unitPrice = price, quantity = quantity, numOwnerItems = own or 0, containsOwnerItem = (own or 0) > 0,
        auctionID = price, totalNumberOfOwners = 1 }
end

local function Listed(levels)
    Selling:Pick(nil)
    ns.SellBags:Read()
    Selling:Pick(ns.SellBags:ByItem(ID))
    env.RunTimers(1)
    fake.commodities[ID] = levels
    env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", ID)
    env.RunTimers(0.1)
end

-- The bait: one listing at 1c, the rest at 1g and up.
Listed({ Level(1, 1), Level(10000, 200), Level(10500, 400) })
suite.check("Price Each starts past a lone low listing", Selling.price == 10000, "Price Each " .. tostring(Selling.price))
suite.check("it still shows in Listed Now", Sell.listed.rows[1].data and Sell.listed.rows[1].data.price == 1)
suite.check("Tradeskills was asked with the book as it reads one",
    tsfake.summarised and #tsfake.summarised == 3 and tsfake.summarised[1].quantity == 1)
suite.check("no warning at the usual price", Warning() == nil, Warning())

-- Two down there are a real drop, as Tradeskills has it.
Listed({ Level(1, 1), Level(1, 3), Level(10000, 200) })
suite.check("two low listings are the price", Selling.price == 1, "Price Each " .. tostring(Selling.price))

-- A big stack down there is where it sells now.
Listed({ Level(1, 500), Level(10000, 200) })
suite.check("half of all listed is the price", Selling.price == 1, "Price Each " .. tostring(Selling.price))

-- Your own low listing is never left out.
Listed({ Level(1, 1, 1), Level(10000, 200) })
suite.check("a level all yours is skipped as before", Selling.price == 10000, "Price Each " .. tostring(Selling.price))

-- Far under its usual price: Tradeskills' words over Post, and Post asks.
tsfake.farBelow[ID], tsfake.market[ID] = 2000, 10000
Listed({ Level(1, 1), Level(1, 3), Level(10000, 200) })
suite.check("far under shows Tradeskills' words", Warning() == "Far under its usual price", Warning())
suite.check("Post reads Post until clicked", PostWords() == "Post", PostWords())
fake.calls = {}
Click(Sell.postButton)
suite.check("the first click lists nothing", fake.Count("PostCommodity") == 0)
suite.check("it asks: Post reads Confirm", PostWords() == "Confirm", PostWords())

-- The wheel never confirms it.
tsfake.config.mouseWheelListing = true
env.time = env.time + 1
suite.check("a turn of the wheel is ours", Wheel:PostTurn() == true)
suite.check("and lists nothing", fake.Count("PostCommodity") == 0)
suite.check("Confirm still up after the turn", PostWords() == "Confirm", PostWords())
tsfake.config.mouseWheelListing = nil

-- Changing the amount takes the Confirm away.
env.Type(Sell.quantityBox, "5")
suite.check("a new amount puts Post back", PostWords() == "Post", PostWords())
Click(Sell.postButton)
suite.check("so the next click asks again", fake.Count("PostCommodity") == 0 and PostWords() == "Confirm")
-- A double-click on Post is not a yes: its second click lists nothing.
Click(Sell.postButton)
suite.check("a double-click lists nothing", fake.Count("PostCommodity") == 0 and PostWords() == "Confirm",
    fake.Count("PostCommodity"))
-- Nor is a quick run of clicks: each one starts the wait again.
env.time = env.time + 0.3
Click(Sell.postButton)
env.time = env.time + 0.3
Click(Sell.postButton)
suite.check("a quick run of clicks lists nothing", fake.Count("PostCommodity") == 0 and PostWords() == "Confirm",
    fake.Count("PostCommodity"))
-- A Confirm the game refuses stays up, for the same price.
local postCommodity = C_AuctionHouse.PostCommodity
C_AuctionHouse.PostCommodity = function() error("refused") end
env.time = env.time + 1
Click(Sell.postButton)
C_AuctionHouse.PostCommodity = postCommodity
suite.check("a refused Confirm stays up", Selling:Armed() and PostWords() == "Confirm", PostWords())
env.time = env.time + 1
Click(Sell.postButton)
local post = fake.Called("PostCommodity")
suite.check("Confirm lists it, in the same click", post and post[3] == 5 and post[4] == 1,
    post and (post[3] .. " at " .. post[4]))
suite.check("Post reads Post again", PostWords() == "Post", PostWords())
fake.bags[0][1].count = 15
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
env.RunTimers(1)

-- A price the player types: the far-under guard stands aside, and says how
-- far under market it is.
fake.calls = {}
env.Type(Sell.price.boxes[2], "5")
env.Type(Sell.price.boxes[3], "0")
suite.check("typed 5s", Selling.price == 500, Selling.price)
suite.check("your own price says how far under", Warning() == "Your own price, 95% under market value.", Warning())
Click(Sell.postButton)
post = fake.Called("PostCommodity")
suite.check("your own price lists on the first click", post and post[4] == 500, post and post[4])
fake.bags[0][1].count = 10
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
env.RunTimers(1)

-- A vendor pays more: asked even for a price typed in.
tsfake.vendor[ID] = 800
Sell:FillForm()
suite.check("a vendor paying more shows its words", Warning() == "A vendor pays more: 8s each.", Warning())
fake.calls = {}
Click(Sell.postButton)
suite.check("and asks first", fake.Count("PostCommodity") == 0 and PostWords() == "Confirm", PostWords())
tsfake.vendor[ID] = nil
Sell:FillForm()

-- Bypass Disallowed Postings on: nothing asks, as in Tradeskills.
tsfake.config.postAnyway = true
Listed({ Level(1, 1), Level(1, 3), Level(10000, 200) })
suite.check("with Bypass on, no words", Warning() == nil, Warning())
fake.calls = {}
Click(Sell.postButton)
suite.check("with Bypass on, Post lists at once", fake.Count("PostCommodity") == 1)
tsfake.config.postAnyway = nil
fake.bags[0][1].count = 10
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
env.RunTimers(1)

-- A listing clicked in Listed Now is not a price typed in: taking the
-- cheapest listing is how a bait catches the next seller.
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", ID)
env.RunTimers(0.1)
env.Type(Sell.price.boxes[2], "5")
suite.check("typed again: your own price", Warning() == "Your own price, 95% under market value.", Warning())
local top = Sell.listed.rows[1]
suite.check("the top listing is the 1c one", top.data and top.data.price == 1 and not top.data.yours)
Click(top)
suite.check("a listing clicked takes its price", Selling.price == 1, Selling.price)
suite.check("a listing clicked far under still asks", Warning() == "Far under its usual price", Warning())
fake.calls = {}
Click(Sell.postButton)
suite.check("and Post asks first", fake.Count("PostCommodity") == 0 and PostWords() == "Confirm", PostWords())

-- A Ready to Sell row at Tradeskills' own price is not a price typed in.
local Ready = ns.AuctionReady
local line = { itemID = ID, label = "Copper Bar", count = 10, maxQuantity = 10, postQuantity = 10, unitPrice = 1,
    postTotal = 10 }
tsfake.SetLines({ line })
Window:SelectTab("sell")
env.RunTimers(1)
Ready:Pick(line)
env.RunTimers(1)
suite.check("a Ready to Sell price far under still asks", Warning() == "Far under its usual price", Warning())
line.priceBasis = "chosen"
Ready:Pick(line)
env.RunTimers(1)
suite.check("a price set in Tradeskills is your own", Warning() == "Your own price, 100% under market value.",
    Warning())

-- The longest words stay clear of Total's label (Spanish), and end at Post's edge.
L["Your own price, %d%% under market value."] = "Tu propio precio, %d%% por debajo del valor de mercado."
Sell:FillForm()
env.Layout()
local wl, _, ww = env.Rect(Sell.warning)
local tl, _, tw = env.Rect(Sell.totalRow.label)
local pl, _, pw = env.Rect(Sell.postButton)
suite.check("the words end at Post's right edge", wl and math.abs((wl + ww) - (pl + pw)) < 1,
    wl and ((wl + ww) .. " vs " .. (pl + pw)))
suite.check("the words keep clear of Total's label", wl and tl and wl >= tl + env.TextWidth(Text(Sell.totalRow.label),
    Sell.totalRow.label._fontSize or 12), wl and tl and (wl .. " vs " .. tl))

-- A line long enough to move Total left gives the room back when the next
-- item has no words over Post.
Selling:Pick(nil)
env.RunTimers(1)
local plain = Sell.totalLeft
L["Your own price, %d%% under market value."] = string.rep("Many long words ", 6) .. "%d%%."
Ready:Pick(line)
env.RunTimers(1)
env.Layout()
local pushed = Sell.totalLeft
suite.check("a long line moves Total left", pushed and plain and pushed > plain, tostring(pushed) .. " vs " .. tostring(plain))
tsfake.farBelow[ID] = nil
Selling:Pick(nil)
Selling:Pick(ns.SellBags:ByItem(ID))
env.RunTimers(1)
suite.check("the next item without words gets the room back", Sell.totalLeft == plain,
    tostring(Sell.totalLeft) .. " vs " .. tostring(plain))
tsfake.farBelow[ID] = 2000

-- Without the guard's calls (an older Tradeskills), the form is as before.
local posting = _G.BlackthornesTS.Posting
local saved = { posting.FarUnderUsual, posting.GetPriceFloor, _G.BlackthornesTS.Prices.Summarise }
posting.FarUnderUsual, posting.GetPriceFloor, _G.BlackthornesTS.Prices.Summarise = nil, nil, nil
Listed({ Level(1, 1), Level(10000, 200) })
suite.check("an older Tradeskills: the cheapest, as before", Selling.price == 1, Selling.price)
suite.check("an older Tradeskills: no words", Warning() == nil, Warning())
fake.calls = {}
Click(Sell.postButton)
suite.check("an older Tradeskills: Post lists at once", fake.Count("PostCommodity") == 1)
posting.FarUnderUsual, posting.GetPriceFloor, _G.BlackthornesTS.Prices.Summarise = saved[1], saved[2], saved[3]

suite.done()
