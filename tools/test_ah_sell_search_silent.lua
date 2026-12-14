-- The Sell tab's listings search that nothing answers (the game keeps one
-- slot for search results and says nothing when a request is lost):
-- Listed Now stays on "Searching" for the rest of the visit.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("sell_search_silent")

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
for _ = 1, 240 do env.RunTimers(0.5) end
suite.check("two minutes on, nothing answered: not still Searching",
    not (Selling.state == "waiting" and Text(Sell.listed.empty) == "Searching" and Sell.listed.empty:IsShown()),
    "state " .. tostring(Selling.state) .. ", Listed Now: " .. tostring(Text(Sell.listed.empty))
    .. ", searches " .. fake.Count("SendSearchQuery") .. ", Price Each " .. tostring(Selling.price))

suite.done()
