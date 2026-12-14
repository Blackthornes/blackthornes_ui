-- The Sell tab's listings search, lost: the game drops it (or never
-- answers). Listed Now says "Searching" for good, and with no Tradeskills
-- price Price Each stays blank and Post stays dark until the player picks
-- the item again. The same kind as the 12-13 fix for our Buy searches
-- (AuctionSearch:AskAgain), in the Sell tab.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("sell_search_lost")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Sell, Selling, Window = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end

fake.Bag(0, 1, 2840, 20)
fake.Open()
env.RunTimers(16)
Window:SelectTab("sell")
fake.calls = {}
Click(Sell.bags.rows[1])
env.RunTimers(1)
suite.check("picking sends the listings search", fake.Count("SendSearchQuery") == 1)

-- 1. The game drops it.
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
for _ = 1, 120 do env.RunTimers(0.5) end
fake.commodities[2840] = { { unitPrice = 360, quantity = 40, auctionID = 1 } }
suite.check("a dropped listings search is asked again", fake.Count("SendSearchQuery") >= 2,
    "searches sent: " .. fake.Count("SendSearchQuery") .. ", Listed Now: " .. tostring(Text(Sell.listed.empty))
    .. ", Post " .. (Sell.postButton:IsEnabled() and "lit" or "dark"))

suite.done()
