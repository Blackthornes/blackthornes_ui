-- The Auctions tab in the Buy and Sell look: the auction picked among
-- everyone's listings of its item, with how many sell before it, and Cancel
-- on the right; Check Places and Cancel Next at the list's foot.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_auctions_look")

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Text(fs) return env.Plain(fs._text or "") end
local function Steps(n) for _ = 1, n do env.RunTimers(0.5) end end

local OWNED = {
    { auctionID = 21, itemKey = nil, id = 2840, status = 0, quantity = 40, timeLeft = 2, buyoutAmount = 280 },
    { auctionID = 22, id = 2852, status = 1, quantity = 1, timeLeft = 3, buyoutAmount = 21000 },
    { auctionID = 23, id = 2852, status = 0, quantity = 1, timeLeft = 1, buyoutAmount = 9000 },
    { auctionID = 24, id = 2852, status = 0, quantity = 1, timeLeft = 1, bidAmount = 5000 },
}
local function Start(withTS, locale)
    local ns = env.Load(locale, { before = function()
        fake.Install(env)
        _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
        _G.BlackthornesTS = withTS and tsfake.New() or nil
    end })
    fake.owned = {}
    for i, row in ipairs(OWNED) do
        fake.owned[i] = {}
        for k, v in pairs(row) do fake.owned[i][k] = v end
        fake.owned[i].itemKey = Key(row.id)
    end
    if withTS then
        tsfake.auctionRows = {
            { auctionID = 21, mine = true, itemID = 2840, quantity = 40, unit = 280, state = "undercut", rival = 270, gap = 10, left = 25300 },
            { auctionID = 23, mine = true, itemID = 2852, quantity = 1, unit = 9000, state = "cheapest", left = 3700 },
        }
    end
    fake.Open()
    ns.AuctionWindow:SelectTab("auctions")
    Steps(4)
    env.Fire("OWNED_AUCTIONS_UPDATED")
    Steps(4)
    return ns, ns.AuctionOwnTabs.tabs.auctions
end
local function RowOf(list, id)
    for _, row in ipairs(list.rows) do
        if row:IsShown() and row.data and row.data.auctionID == id then return row end
    end
end
-- What everyone's rows say: "price xcount words before".
local function Listed(tab)
    local out = {}
    for _, row in ipairs(tab.listed.rows) do
        if row:IsShown() and row.data then
            local line = env.CoinsText(row) .. " x" .. Text(row.cells.count)
            local words = Text(row.cells.words)
            if words ~= "" then line = line .. " " .. words end
            if row.before:IsShown() and Text(row.before) ~= "" then line = line .. ", " .. Text(row.before) end
            out[#out + 1] = line
        end
    end
    return table.concat(out, " | ")
end

--------------------------------------------------------------------------------
-- 1. Opens on the auction undercut the most
--------------------------------------------------------------------------------

local ns, tab = Start(true)
local Window, OwnUI, Buying = ns.AuctionWindow, ns.AuctionOwnTabs, ns.AuctionBuying
suite.check("it opens on the one undercut the most", tab.picked == 21 and tab.slot:IsVisible())
suite.check("its name is on the right", Text(tab.head.name) == "Copper Bar")
suite.check("one search asks for everyone's", fake.Count("SendSearchQuery") == 1, fake.Count("SendSearchQuery"))
suite.check("Searching until they come", Text(tab.note) == "Searching" and tab.note:IsVisible() and #tab.listed.data == 0)

-- 100 at 2s 80c: 40 of them this auction, 10 another of the player's.
fake.commodities[2840] = {
    { unitPrice = 270, quantity = 60, numOwnerItems = 0 },
    { unitPrice = 280, quantity = 100, numOwnerItems = 50, containsOwnerItem = true },
    { unitPrice = 300, quantity = 112, numOwnerItems = 0 },
}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("your auction is out of its price level, and one row of its own",
    Listed(tab) == "2s 70c x60 | 2s 80c x60 Yours | 2s 80c x40 Your Price, 60 sell before yours | 3s x112", Listed(tab))
suite.check("Searching is gone", not tab.note:IsVisible())
suite.check("the cost is beside Cancel", Text(tab.cost) == "45c" and tab.cancel:IsVisible() and tab.cancel:IsEnabled())

-- Coming back later in the visit does not pick again.
Click(RowOf(tab.list, 23))
suite.check("a click picks another", tab.picked == 23)
Window:SelectTab("sell")
Window:SelectTab("auctions")
suite.check("and it stays picked", tab.picked == 23)

--------------------------------------------------------------------------------
-- 2. Gear: the game's own order
--------------------------------------------------------------------------------

Steps(4)
fake.items[2852] = {
    { auctionID = 90, quantity = 1, buyoutAmount = 8000, timeLeft = 1 },
    { auctionID = 91, quantity = 1, buyoutAmount = 9000, timeLeft = 1 },
    { auctionID = 23, quantity = 1, buyoutAmount = 9000, timeLeft = 1, containsOwnerItem = true },
    { auctionID = 92, quantity = 1, buyoutAmount = 9000, timeLeft = 1 },
    { auctionID = 24, quantity = 1, bidAmount = 5000, timeLeft = 1, containsOwnerItem = true },
    { auctionID = 93, quantity = 1, minBid = 7000, timeLeft = 1 },
}
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
suite.check("two sell before it: the cheaper one and the first at its price",
    Listed(tab) == "80s x1 | 90s x1 | 90s x1 Your Price, 2 sell before yours | 90s x1 | 50s x1 Yours | 70s x1", Listed(tab))
Click(RowOf(tab.list, 24))
Steps(4)
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", Key(2852))
env.RunTimers(0.1)
local lit
for _, row in ipairs(tab.listed.rows) do if row:IsShown() and row.isPicked then lit = Text(row.cells.words) end end
suite.check("bids only: its own row is lit, and nothing says it sells after others",
    lit == "Yours" and Listed(tab):find("before", 1, true) == nil, Listed(tab))

--------------------------------------------------------------------------------
-- 3. Cancelled: the right side empties
--------------------------------------------------------------------------------

Click(tab.cancel)
suite.check("the first click arms Confirm", Text(tab.cancel.label) == "Confirm")
env.RunTimers(0.6)
Click(tab.cancel)
suite.check("the second cancels it", fake.Called("CancelAuction")[1] == 24)
table.remove(fake.owned, 4)
env.Fire("AUCTION_CANCELED", 24)
Steps(8)
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
suite.check("gone: nothing is picked and the right side is blank", tab.picked == nil and not tab.slot:IsVisible()
    and Buying.item == nil)

--------------------------------------------------------------------------------
-- 4. The rows of a long market
--------------------------------------------------------------------------------

local Among = OwnUI.Among
local auction = { auctionID = 23, unit = 9000, count = 1 }
local rows = { { auctionID = 90, buyout = 8000, count = 1 } }
local out = Among(auction, rows, false, true)
suite.check("not among them yet, and the game has more: no count is claimed", out[2].yours and out[2].before == nil)
out = Among(auction, rows, false, false)
suite.check("the game has no more: the count is right", out[2].before == 1)
out = Among({ auctionID = 21, unit = 280, count = 40 }, { { price = 280, count = 40, mineCount = 40, mine = true } }, true, true)
suite.check("yours alone at its price: one row, and it sells first", #out == 1 and out[1].yours and out[1].before == 0)
-- Materials at one price: the game does not say whose sell first.
local function Said(...)
    local listed = Among({ auctionID = 21, unit = 280, count = 40 }, { ... }, true, false)
    for _, row in ipairs(listed) do
        if row.yours then
            local line = tab.listed.rows[1]
            ns.AuctionSell.FillListed(line, row)
            return Text(line.before)
        end
    end
end
suite.check("others at your price are never said to sell first",
    Said({ price = 270, count = 60 }, { price = 280, count = 100, mineCount = 40 }) == "60 sell before yours")
suite.check("with none cheaper, how many share your price is said instead",
    Said({ price = 280, count = 100, mineCount = 40 }) == "60 more at your price", Said({ price = 280, count = 100, mineCount = 40 }))
suite.check("none cheaper and none at your price: yours sells first",
    Said({ price = 280, count = 40, mineCount = 40, mine = true }, { price = 300, count = 5 }) == "Yours sells first")

--------------------------------------------------------------------------------
-- 5. No answer, and nothing up
--------------------------------------------------------------------------------

Click(RowOf(tab.list, 21))
Steps(4)
fake.commodities[2840] = {}
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("no listings came: it says so, and never that yours sells first",
    Text(tab.note) == "Nothing found." and #tab.listed.data == 0)
suite.check("Cancel still works", tab.cancel:IsEnabled())
fake.owned = {}
tsfake.auctionRows = {}
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
suite.check("nothing up: the words are in the middle, the right side is blank",
    Text(tab.list.empty) == "You have nothing up for sale." and tab.list.empty:IsVisible() and not tab.slot:IsVisible())
local gap = tab.list.empty:GetTop() - tab.list:GetTop()
suite.check("well under the headings", gap < -100, gap)

--------------------------------------------------------------------------------
-- 6. The places, in the longest words
--------------------------------------------------------------------------------

for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
    ns, tab = Start(true, locale ~= "enUS" and locale or nil)
    env.money = 99999999
    ns.AuctionWindow:UpdateGold()
    env.Layout()
    local gold = { env.Rect(ns.AuctionWindow.frame.gold) }
    local check, cancelNext = { env.Rect(tab.checkPlaces) }, { env.Rect(tab.cancelNext) }
    local list, slot = { env.Rect(tab.list) }, { env.Rect(tab.slot) }
    suite.check(locale .. ": your gold ends before Check Places", gold[1] + gold[3] < check[1])
    suite.check(locale .. ": Check Places ends before Cancel Next", check[1] + check[3] < cancelNext[1])
    suite.check(locale .. ": the list and its buttons end before the line down",
        list[1] + list[3] < slot[1] and cancelNext[1] + cancelNext[3] <= list[1] + list[3] + 0.5)
    suite.check(locale .. ": the rows end over the buttons", list[2] > cancelNext[2] + cancelNext[4])
    -- Each heading sorted by has room for its word and the arrow.
    for _, col in ipairs(tab.list.columns) do
        if col.sort and not col.hidden then
            local heading = tab.list.headings[col.key]
            Click(heading)
            if not heading.arrow:IsShown() then Click(heading) end
            env.Layout()
            local room = heading:GetWidth() - (heading.arrow:IsShown() and heading.arrow:GetWidth() + 2 or 0)
            suite.check(("%s: %s fits with its arrow"):format(locale, col.label), heading.arrow:IsShown()
                and heading.text:GetStringWidth() <= room, ("%s of %s"):format(heading.text:GetStringWidth(), room))
        end
    end
end

--------------------------------------------------------------------------------
-- 7. Without Tradeskills
--------------------------------------------------------------------------------

ns, tab = Start(false)
suite.check("without Tradeskills nothing is picked, and nothing asked", tab.picked == nil and not tab.slot:IsVisible()
    and fake.Count("SendSearchQuery") == 0)
suite.check("and there are no buttons for it", tab.cancelNext == nil and tab.checkPlaces == nil)
Click(RowOf(tab.list, 21))
suite.check("a pick still shows everyone's", tab.slot:IsVisible() and ns.AuctionBuying.item.itemID == 2840)

suite.done()
