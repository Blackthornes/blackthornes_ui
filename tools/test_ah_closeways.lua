-- The auction house closes with only PLAYER_INTERACTION_MANAGER_FRAME_HIDE
-- (Auctioneer), no AUCTION_HOUSE_CLOSED. Logic/AuctionHouse.lua handles that
-- event as a close (the window hides), and Tradeskills' findings note the
-- retail client can close the auctioneer that way. But AuctionSearch,
-- AuctionBuying, AuctionBuy and the gate reset only on AUCTION_HOUSE_CLOSED,
-- so the next visit opens with the last visit's item in the pane (the
-- 12-12 "kept the old item and a dead Buy Now after close and reopen" bug,
-- by this way of closing).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("close_by_interaction_hide")
local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Buy, Pane, Buying, Window = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying, ns.AuctionWindow
local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

fake.Open()
Buy:Search()
env.RunTimers(2.5)
fake.browse = { { itemKey = Key(2840), totalQuantity = 220, minPrice = 349 } }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
Click(Buy.results.rows[1])
env.RunTimers(2.5)
fake.commodities[2840] = { { unitPrice = 349, quantity = 20, auctionID = 1 } }
env.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2840)
env.RunTimers(0.1)
suite.check("Copper Bar picked", Pane.holder:IsShown() and Buying.item ~= nil)

-- Walk away: the game ends the interaction.
_G.AuctionHouseFrame._shown = false
env.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.Auctioneer)
env.RunTimers(1)
suite.check("our window closed", not Window.frame:IsShown())
-- Next visit, later.
fake.commodities[2840] = {}
env.RunTimers(600)
fake.Open()
env.RunTimers(1)
suite.check("opened again: the right side is empty", not Pane.holder:IsShown() and Buying.item == nil,
    "pane shows " .. tostring(Buying.item and Buying.item.name) .. " with " .. #Buying:Rows()
    .. " old price row(s); results list holds " .. #ns.AuctionSearch:Results() .. " row(s) from the last visit")

-- The guard: a visit's leftovers are cleared through ns.OnAuctionHouseClosed,
-- which runs on either way the game closes. A file that hears only
-- AUCTION_HOUSE_CLOSED would miss the other way, so only the one file that
-- hears both may register it.
local strays = {}
for _, path in ipairs(env.TocFiles()) do
    local handle = io.open(lfs_cwd .. "/" .. path, "r")
    if handle then
        local text = handle:read("*a")
        handle:close()
        if path ~= "Logic/AuctionHouse.lua" and text:find('RegisterEvent%(%s*"AUCTION_HOUSE_CLOSED"') then
            strays[#strays + 1] = path
        end
    end
end
suite.check("only Logic/AuctionHouse.lua hears AUCTION_HOUSE_CLOSED (others use ns.OnAuctionHouseClosed)",
    #strays == 0, table.concat(strays, ", "))

suite.done()
