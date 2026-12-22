-- Smaller things on the Auctions and Bids tabs.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("own_small")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
end })
local Own, OwnUI, Window = ns.AuctionOwn, ns.AuctionOwnTabs, ns.AuctionWindow
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
-- A click on Confirm, once its half second is over.
local function Confirm(button)
    env.RunTimers(0.6)
    Click(button)
end
local function Text(fs) return env.Plain(fs._text) end

--------------------------------------------------------------------------------
-- 1. An auction whose item the game has not loaded yet (first look after
--    logging in). The auction carries its link, so the name is there, but
--    the icon and color are not. Then the game loads the item and says so.
--------------------------------------------------------------------------------
fake.unknownNames[2852] = true
fake.unloaded[2852] = true
fake.owned = {
    { auctionID = 21, itemKey = Key(2852), itemLink = "|cff1eff00|Hitem:2852::::::::|h[Copper Chain Pants]|h|r",
        status = 0, quantity = 1, timeLeft = 2, buyoutAmount = 7000 },
}
fake.Open()
Window:SelectTab("auctions")
env.RunTimers(2.5)
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
local list = OwnUI.tabs.auctions.list
local row = list.rows[1]
suite.check("the name shows from the link", Text(row.cells.name) == "Copper Chain Pants")
fake.unknownNames[2852] = nil
fake.unloaded[2852] = nil
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 2852)
fake.LoadItem(2852)
env.RunTimers(2)
suite.check("once the game has loaded the item, its icon fills in", row.icon._texture ~= nil,
    ("icon %s, quality %s"):format(tostring(row.icon._texture), tostring(row.data and row.data.quality)))

--------------------------------------------------------------------------------
-- 2. NEEDS THE GAME: retail gives your own auctions' time as seconds
--    (timeLeftSeconds) with no band. If Forever does too, Time Left is empty.
--------------------------------------------------------------------------------
fake.owned = {
    { auctionID = 22, itemKey = Key(2840), status = 0, quantity = 20, timeLeftSeconds = 7200, buyoutAmount = 7000 },
}
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
suite.check("an auction with only seconds left still says how long", Text(list.rows[1].cells.time) ~= "",
    ("Time Left reads %q"):format(Text(list.rows[1].cells.time)))

--------------------------------------------------------------------------------
-- 3. NEEDS THE GAME: a bid with no buyout, if Forever says 0 for "none"
--    (AuctionSelling's reader already takes 0 as none; this one does not).
--------------------------------------------------------------------------------
fake.bids = {
    { auctionID = 31, itemKey = Key(2852), minBid = 16000, bidAmount = 15500, buyoutAmount = 0, timeLeft = 1, bidder = "Player-1-0002" },
}
Window:SelectTab("bids")
env.RunTimers(2.5)
env.Fire("BIDS_UPDATED")
env.RunTimers(0.2)
local btab = OwnUI.tabs.bids
Click(btab.list.rows[1])
suite.check("the bid starts at the lowest the game takes", ns.AuctionBuyPane.bidMoney:GetCopper() == 16000)
Click(ns.AuctionBuyPane.bidButton)
suite.check("Bid arms Confirm on Bid", Text(ns.AuctionBuyPane.bidButton.label) == "Confirm",
    ("Bid reads %q, Buy Now reads %q"):format(Text(ns.AuctionBuyPane.bidButton.label), Text(ns.AuctionBuyPane.buyoutButton.label)))
Confirm(ns.AuctionBuyPane.bidButton)
local placed = fake.Called("PlaceBid")
suite.check("the second click bids 1g 60s", placed and placed[2] == 16000,
    placed and ("PlaceBid sent " .. tostring(placed[2]) .. " copper") or "nothing sent")

suite.done()
