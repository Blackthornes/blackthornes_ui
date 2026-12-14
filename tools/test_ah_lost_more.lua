-- A broad search: the game says there are more rows (HasFullBrowseResults
-- false). Reaching the end of the list asks for more once
-- (AuctionSearch:More). If that request is lost (the game drops it), the
-- flag askingMore stays set and the rest of the rows are never asked for
-- again for this search: the list stops at the first page.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("more_lost")
local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Buy, Search = ns.AuctionBuy, ns.AuctionSearch

fake.Open()
env.RunTimers(16)
env.Type(Buy.box, "cloth")
Buy.box:GetScript("OnEnterPressed")(Buy.box)
env.RunTimers(0.1)
fake.browseFull = false
local rows = {}
for i = 1, 60 do rows[i] = { itemKey = C_AuctionHouse.MakeItemKey(i == 1 and 2589 or 2840), totalQuantity = i, minPrice = 100 + i } end
fake.browse = rows
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(2)
local list = Buy.results
list:ScrollTo(60)                       -- the player scrolls to the end
env.RunTimers(2)
suite.check("the end asks for more", fake.Count("RequestMoreBrowseResults") == 1)
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")   -- lost
env.RunTimers(15)
list:ScrollTo(0) list:ScrollTo(60)      -- the player scrolls up and down again
env.RunTimers(15)
Search:More()                           -- and once more, as the list's end would ask
env.RunTimers(15)
suite.check("a lost More is asked again", fake.Count("RequestMoreBrowseResults") >= 2,
    "RequestMoreBrowseResults sent " .. fake.Count("RequestMoreBrowseResults") .. "; askingMore " .. tostring(Search.askingMore))
