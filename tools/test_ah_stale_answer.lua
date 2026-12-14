-- As test_stale_answer_autopick: the old answer marks the waiting search
-- "done", so when the game then drops the new one, AskAgain refuses
-- (state ~= "waiting") and the list keeps showing the OLD words' rows.
-- Player: "cop", Enter, then "copper", Enter a moment later.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("stale_answer_lost")
local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Buy, Search = ns.AuctionBuy, ns.AuctionSearch
local function Row(id, n, p) return { itemKey = C_AuctionHouse.MakeItemKey(id), totalQuantity = n, minPrice = p } end

fake.Open()
env.RunTimers(16)
env.Type(Buy.box, "linen")
Buy.box:GetScript("OnEnterPressed")(Buy.box)
env.RunTimers(0.5)
env.Type(Buy.box, "copper")
Buy.box:GetScript("OnEnterPressed")(Buy.box)
suite.check("copper waits its turn", fake.Count("SendBrowseQuery") == 1)
fake.browse = { Row(2589, 400, 118) }          -- linen's answer, late
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(1)
suite.check("copper went out", fake.Count("SendBrowseQuery") == 2
    and fake.Called("SendBrowseQuery")[1].searchString == "copper")
env.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")   -- the game drops copper
env.RunTimers(15)
env.RunTimers(15)
suite.check("a dropped copper search is asked again", fake.Count("SendBrowseQuery") == 3,
    "sent " .. fake.Count("SendBrowseQuery") .. "; Buy shows state '" .. Search:State() .. "' with "
    .. #Search:Results() .. " row(s), item " .. tostring(Search:Results()[1] and Search:Results()[1].name)
    .. " under the words '" .. Buy.box:GetText() .. "'")
