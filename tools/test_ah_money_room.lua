-- Every gold, silver and copper box in our auction house shows its numbers
-- whole. With Starting Bid on the Sell strip (gear), the silver and copper
-- boxes narrow to make room, and inside their padding there was room for
-- one number, not two: 17 copper read as 7 in game, as a typing box shows
-- only what fits.
--
-- The fake game measures a number at half its font size; the game's font
-- draws numbers wider, so each box must hold its numbers at 1.2 times the
-- fake's width: two for silver and copper, three for gold.

local WIDER = 1.2
local NEEDS = { gold = "000", silver = "00", copper = "00" }

local SCENES = {
    "ah-sell-graph-gear", "ah-sell-look", "ah-sell-look-de", "ah-sell-look-ru",
    "ah-buy-look-gear", "ah-buy-look-gear-ru", "ah-lists", "ah-snipe",
}

local suite
local function Check(env, where)
    local boxes, misses = 0, {}
    for _, o in ipairs(env.objects) do
        if o._kind == "EditBox" and o.part and o:IsVisible() then
            boxes = boxes + 1
            local left, right = o:GetTextInsets()
            local room = (o:GetWidth() or 0) - (left or 0) - (right or 0)
            local need = env.TextWidth(NEEDS[o.part.key] or "00", o._fontSize or 12) * WIDER
            if room + 0.01 < need then
                misses[#misses + 1] = ("%s box has room for %.1f, needs %.1f"):format(o.part.key, room, need)
            end
        end
    end
    suite.check(where .. ": money boxes are shown", boxes > 0, boxes)
    suite.check(where .. ": every money box holds its numbers", #misses == 0, misses[1])
end

for _, scene in ipairs(SCENES) do
    local env = dofile(lfs_cwd .. "/tools/testenv.lua")
    suite = suite or env.NewSuite("ah_money_room")
    local scenes = dofile(lfs_cwd .. "/tools/preview_scenes_ah.lua")
    scenes[scene].build(env)
    env.Layout()
    Check(env, scene)
end

-- Gear on Sell (Starting Bid shown) in every language, whose longer labels
-- take more of the strip.
for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local env = dofile(lfs_cwd .. "/tools/testenv.lua")
    local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
    local ns = env.Load(locale ~= "enUS" and locale or nil, { before = function() fake.Install(env) end })
    fake.Bag(0, 1, 2852, 1)
    fake.Open()
    ns.AuctionWindow:SelectTab("sell")
    ns.AuctionSelling:Pick(ns.SellBags:Read()[1])
    env.RunTimers(1)
    ns.AuctionSelling:SetPrice(31717, true)
    ns.AuctionSelling:SetBid(21717)
    ns.AuctionSell:FillForm()
    env.Layout()
    Check(env, "gear on Sell, " .. locale)
end

suite.done()
