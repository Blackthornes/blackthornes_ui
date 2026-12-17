-- An item right-clicked in the bags at the auction house: the game puts it
-- in its own Sell slot (faded under ours) and that slot locks the stack in
-- the bags, as retail's item display does (C_Item.LockItem). Our Sell tab
-- picks it. Post was lit but sent nothing: it looked only for an unlocked
-- stack. The game's own Sell tab lists from that very locked stack, so ours
-- may too. A stack that is truly in use is still left alone: one on the
-- cursor, one the game's Sell tab is listing several of, and one a listing
-- of ours is going up from.
--
-- Steps: 20 Copper Bar, right-click it (the game's SetPostItem), type a
-- price, Post. Expected: it is listed. Got: nothing sent.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_sell_locked")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Posts() return fake.Count("PostCommodity") + fake.Count("PostItem") end
local function RightClick(bag, slot)
    _G.AuctionHouseFrame:SetPostItem(ItemLocation:CreateFromBagAndSlot(bag, slot))
    env.RunTimers(1)
end
local function Price(silver, copper)
    env.Type(Sell.price.boxes[2], silver)
    env.Type(Sell.price.boxes[3], copper)
end

fake.Bag(0, 1, 2840, 20)
fake.Bag(1, 1, 2852, 1)
fake.Open()
env.RunTimers(1)

-- A commodity, held by the game's Sell slot.
RightClick(0, 1)
suite.check("the game's Sell slot locks the stack, as in game", fake.bags[0][1].locked == true)
suite.check("our Sell tab picks it", Window.current == "sell" and Selling.item and Selling.item.itemID == 2840)
Price("3", "50")
Sell.quantityBox:SetText("5")
env.Type(Sell.quantityBox, "5")
suite.check("Post is lit", Sell.postButton:IsEnabled())
local before = Posts()
Click(Sell.postButton)
local post = fake.Called("PostCommodity")
suite.check("Post lists the stack the game's Sell slot holds", Posts() == before + 1 and post
    and post[1].bagID == 0 and post[1].slotIndex == 1 and post[3] == 5 and post[4] == 350,
    "post calls sent: " .. (Posts() - before))

-- While that listing goes up, the locked stack is ours in flight: a second
-- click sends nothing more.
before = Posts()
Click(Sell.postButton)
suite.check("not again while our listing of it goes up", Posts() == before)
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 101)
env.RunTimers(0.5)
before = Posts()
Click(Sell.postButton)
suite.check("once it went up, the rest lists from the same stack", Posts() == before + 1)
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 102)
env.RunTimers(0.5)

-- An item (gear) the same way.
RightClick(1, 1)
suite.check("gear is picked too", Selling.item and Selling.item.itemID == 2852)
Price("3", "50")
before = Posts()
Click(Sell.postButton)
suite.check("Post lists the gear the game's Sell slot holds", Posts() == before + 1)
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 103)
env.RunTimers(0.5)

-- On the cursor: the stack is in use, nothing is sent.
fake.Bag(2, 1, 2770, 37)
RightClick(2, 1)
Price("1", "0")
_G.GetCursorInfo = function() return "item", 2770 end
before = Posts()
Click(Sell.postButton)
suite.check("not from a stack on the cursor", Posts() == before)
_G.GetCursorInfo = nil

-- The game's Sell tab listing several at once: nothing is sent.
_G.AuctionHouseMultisellProgressFrame = env.New("Frame", _G.UIParent)
_G.AuctionHouseMultisellProgressFrame:Show()
before = Posts()
Click(Sell.postButton)
suite.check("not while the game lists several at once", Posts() == before)
_G.AuctionHouseMultisellProgressFrame:Hide()

-- An unlocked stack of the same item goes first.
fake.Bag(2, 2, 2770, 3)
before = Posts()
Click(Sell.postButton)
post = fake.Called("PostCommodity")
suite.check("a free stack of it goes first", Posts() == before + 1 and post
    and post[1].bagID == 2 and post[1].slotIndex == 2)

suite.done()
