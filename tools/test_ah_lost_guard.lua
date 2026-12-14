-- Guard against a bug that kept coming back: an auction house ask that the
-- game drops, or never answers, left a screen on "Searching" or a dead
-- button for good (Buy searches 12-13; Sell listings, Auctions, Bids, Buy
-- Now's quote and a list's Search All 12-14). Each was fixed in its own
-- file the same way: hear the game's "dropped" event and wait a few seconds
-- for the answer, then ask once more.
--
-- This reads the code. Every file that sends an ask which waits for an
-- answer must do both. An ask this guard does not know yet fails it, so a
-- new one gets the same care (and a line here) before it ships.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("ah_lost_guard")

-- Asks that wait for the game's answer: asked again when lost.
local ASKED_AGAIN = {
    SendSearchQuery = true, SendBrowseQuery = true, SearchForFavorites = true,
    SearchForItemKeys = true, RequestMoreBrowseResults = true,
    QueryOwnedAuctions = true, QueryBids = true, StartCommoditiesPurchase = true,
}
-- Asks the player makes again by hand, so a lost one never sticks: more of
-- one item's listings go out again at the next scroll to the list's end.
local BY_HAND = { RequestMoreCommoditySearchResults = true, RequestMoreItemSearchResults = true }
-- The player's own acts: the game says yes or no to each, and nothing
-- waits on them (a lost one leaves the button ready to press again).
local ACTS = {
    PostCommodity = true, ConfirmPostCommodity = true, PostItem = true, ConfirmPostItem = true,
    PlaceBid = true, CancelAuction = true, ConfirmCommoditiesPurchase = true,
}

local PREFIXES = { "api%.", "Api%(%)%.", "C_AuctionHouse%." }
local NAMES = { "Send%w+", "Search%w+", "RequestMore%w+", "Query%w+", "Refresh%w+", "Start%w+",
    "Confirm%w+", "Post%w+", "PlaceBid", "CancelAuction" }

local unknown, careless = {}, {}
for _, path in ipairs(env.TocFiles()) do
    local handle = io.open(lfs_cwd .. "/" .. path, "r")
    if handle then
        local text = handle:read("*a")
        handle:close()
        local found = {}
        for _, prefix in ipairs(PREFIXES) do
            for _, name in ipairs(NAMES) do
                for call in text:gmatch(prefix .. "(" .. name .. ")%s*%(") do found[call] = true end
            end
        end
        local hears = text:find("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", 1, true) ~= nil
        local waits = text:find("ANSWER_WAIT", 1, true) ~= nil or text:find("BUY_WAIT", 1, true) ~= nil
        for call in pairs(found) do
            if ASKED_AGAIN[call] then
                if not (hears and waits) then careless[#careless + 1] = path .. " " .. call end
            elseif not (BY_HAND[call] or ACTS[call]) then
                unknown[#unknown + 1] = path .. " " .. call
            end
        end
    end
end
table.sort(unknown)
table.sort(careless)
suite.check("every ask is one this guard knows", #unknown == 0, table.concat(unknown, ", "))
suite.check("every file that sends an ask hears the drop and waits for the answer", #careless == 0,
    table.concat(careless, ", "))

-- The guard sees what it should: the files that send the asks today.
local seen = 0
for _, path in ipairs({ "Logic/AuctionSearch.lua", "Logic/AuctionBuying.lua", "Logic/AuctionSelling.lua", "Logic/AuctionOwn.lua" }) do
    local handle = io.open(lfs_cwd .. "/" .. path, "r")
    if handle then
        local text = handle:read("*a")
        handle:close()
        if text:find("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", 1, true) then seen = seen + 1 end
    end
end
suite.check("the four files that ask hear the drop", seen == 4, seen)

suite.done()
