-- Post on the Sell tab was lit, and a click did nothing and said nothing:
-- when the stack was in use, when the bags had changed, when the game
-- refused the call, and when a listing sent was lost. Also, a full silver
-- or copper box takes no more numbers, so a click into it and a typed
-- number did nothing.
--
-- Steps (German, as reported): 20 of a stackable item at 23g 24s 93c, then
-- each of those. Expected: chat says why, or the form changes.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_sell_post_says")

local ns = env.Load("deDE", { before = function() fake.Install(env) end })
local L = ns.L
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Posts() return fake.Count("PostCommodity") + fake.Count("PostItem") end
local function Wait(seconds) for _ = 1, seconds * 2 do env.RunTimers(0.5) end end

-- How often chat has said `key`'s German words, up to its first value.
local function Said(key)
    local words, n, at = L[key]:match("^%%s(.*)$") or L[key]:match("^[^%%]+"), 0, 1
    assert(L[key] ~= key, "no German line: " .. key)
    local chat = env.ChatText()
    while true do
        local from, to = chat:find(words, at, true)
        if not from then return n end
        n, at = n + 1, to + 1
    end
end
local ONGOING = "Still listing the last one. Try again in a moment."
local IN_USE = "%s is in use right now. Put it back in your bags and try again."
local REFUSED = "the game refused the listing: %s"
local BUSY_AH = "the auction house is busy, try again in a moment"
local LOST = "could not tell whether that listing went up. Check your Auctions tab"

fake.Bag(0, 1, 2840, 20)
fake.Open()
Window:SelectTab("sell")
Selling:Pick(ns.SellBags:Read()[1])
Wait(1)
Selling:SetPrice(232493, true)
Selling:SetQuantity(5)
Sell:FillForm()

-- Typing. A click into a full box, then new numbers.
local price = Sell.price
suite.check("the boxes read 23, 24 and 93", price.gold:GetText() == "23" and price.silver:GetText() == "24"
    and price.copper:GetText() == "93")
env.Keys(price.silver, "50")
suite.check("typed numbers take the place of the old ones", price.silver:GetText() == "50", price.silver:GetText())
suite.check("and the price follows", Selling.price == 235093, Selling.price)
price:ClearFocus()
suite.check("nothing stays picked once the keyboard leaves", not price.silver._picked)
suite.check("Post stands over the pane that takes dropped items",
    (Sell.strip:GetFrameLevel() or 1) > (Sell.pane:GetFrameLevel() or 1))

-- A Post that goes up says what it listed, and nothing of a lost one.
Click(Sell.postButton)
suite.check("Post sends the listing", Posts() == 1)
fake.bags[0][1].count = 15
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
Wait(15)
suite.check("a listing that went up says nothing more", Said(LOST) == 0)

-- One that went up with no word from the game: the bags show it.
Click(Sell.postButton)
fake.bags[0][1].count = 10
Wait(15)
suite.check("nor one the bags show went up", Posts() == 2 and Said(LOST) == 0)

-- Lost: the game says nothing, and the bags stay as they were.
Click(Sell.postButton)
Wait(15)
suite.check("a lost listing is told, once", Posts() == 3 and Said(LOST) == 1, Said(LOST))

-- Refused with the game's own words: it tells the player itself.
Click(Sell.postButton)
env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
Wait(15)
suite.check("one the game refused in its own words is not told again", Posts() == 4 and Said(LOST) == 1)

-- Left before the game answered.
Click(Sell.postButton)
fake.Close()
Wait(15)
suite.check("nor one sent just before leaving", Said(LOST) == 1)
fake.Open()
Window:SelectTab("sell")
local function Again()
    Selling:Pick(ns.SellBags:Read()[1])
    Wait(1)
    Selling:SetPrice(232493, true)
    Selling:SetQuantity(5)
    Sell:FillForm()
end
Again()

-- The call itself raises.
local post = C_AuctionHouse.PostCommodity
C_AuctionHouse.PostCommodity = function() error("no") end
Click(Sell.postButton)
suite.check("a call the game refused is told", Said(REFUSED) == 1, env.ChatText())
C_AuctionHouse.PostCommodity = post

-- On the cursor.
fake.bags[0][1].locked = true
_G.GetCursorInfo = function() return "item", 2840 end
local before = Posts()
Click(Sell.postButton)
suite.check("a stack on the cursor sends nothing, and is told", Posts() == before and Said(IN_USE) == 1, env.ChatText())
_G.GetCursorInfo = nil
fake.bags[0][1].locked = nil

-- Clicked again while the stack goes up.
Click(Sell.postButton)
fake.bags[0][1].locked = true
before = Posts()
Click(Sell.postButton)
suite.check("a click while the last one goes up is told", Posts() == before and Said(ONGOING) == 1, env.ChatText())
fake.bags[0][1].locked = nil
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 2)
Wait(1)

-- While the auction house is busy the game can say a stack it still holds
-- can't be sold, or that there are none. The form keeps its item, price and
-- amount, and chat says why.
Again()
local function FormKept()
    return Selling.item ~= nil and Selling.price == 232493 and Selling.quantity == 5 and Sell.postButton:IsEnabled()
end
local valid, count = C_AuctionHouse.IsSellItemValid, C_AuctionHouse.GetAvailablePostCount
C_AuctionHouse.IsSellItemValid = function() return false end
before = Posts()
Click(Sell.postButton)
suite.check("a stack the game won't sell right now is told, and the form kept",
    Posts() == before and Said(BUSY_AH) == 1 and FormKept(), env.ChatText())
env.Fire("BAG_UPDATE_DELAYED")
Wait(1)
suite.check("a bag change meanwhile keeps the form too", Selling.item ~= nil and Selling.price == 232493
    and Selling.quantity == 5)
C_AuctionHouse.IsSellItemValid = valid
C_AuctionHouse.GetAvailablePostCount = function() return 0 end
Click(Sell.postButton)
C_AuctionHouse.GetAvailablePostCount = count
suite.check("so is a count of none", Posts() == before and Said(BUSY_AH) == 2 and FormKept(), env.ChatText())
Click(Sell.postButton)
C_AuctionHouse.IsSellItemValid = function() return false end
before = Posts()
Click(Sell.postButton)
C_AuctionHouse.IsSellItemValid = valid
suite.check("and while the last one goes up", Posts() == before and Said(ONGOING) == 2 and FormKept(), env.ChatText())
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 3)
Wait(1)

-- Gone from the bags with Post still lit: the form lets go of it.
suite.check("Post is lit", Sell.postButton:IsEnabled())
fake.bags[0][1] = nil
Click(Sell.postButton)
suite.check("an item gone from the bags leaves the form, and Post goes grey",
    Selling.item == nil and not Sell.postButton:IsEnabled())

suite.done()
