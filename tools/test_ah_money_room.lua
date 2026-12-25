-- Every gold, silver and copper box in our auction house shows its numbers
-- whole. With Starting Bid on the Sell strip (gear), the silver and copper
-- boxes narrow to make room, and inside their padding there was room for
-- one number, not two: 17 copper read as 7 in game, as a typing box shows
-- only what fits.
--
-- Again 2026-12-25: a stackable item in German, at 23g 24s 93c, read 23, 4
-- and 3. The game's font draws a number at 0.65 of its size, and the game
-- also keeps room in a box for the typing cursor: 20 units of room did not
-- show two numbers 18 wide. So each box must hold its numbers at the game's
-- width and CURSOR more: two for silver and copper, three for gold.

local NUMBER, LETTER, CURSOR = 0.65, 0.58, 5
local NEEDS = { gold = 3, silver = 2, copper = 2 }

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
            local need = NEEDS[o.part.key] * NUMBER * (o._fontSize or 12) + CURSOR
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
    env.numberWidth = NUMBER
    suite = suite or env.NewSuite("ah_money_room")
    local scenes = dofile(lfs_cwd .. "/tools/preview_scenes_ah.lua")
    scenes[scene].build(env)
    env.Layout()
    Check(env, scene)
end

-- Sell in every language, whose longer labels take more of the strip: gear
-- (with Starting Bid) and a stackable item (without). Words are as wide as in
-- game, and the German Duration buttons read the game's own words, which is
-- what narrowed the boxes in German.
local GERMAN = { "2 Stunden", "8 Stunden", "24 Stunden" }
local function Blocks(Sell)
    local out = {}
    for _, key in ipairs({ "quantityRow", "priceRow", "bidRow", "durationRow", "depositRow", "totalRow" }) do
        if Sell[key]:IsShown() then out[#out + 1] = Sell[key] end
    end
    return out
end

for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    for _, kind in ipairs({ { "gear", 2852, 1 }, { "a stackable item", 2840, 1 } }) do
        local env = dofile(lfs_cwd .. "/tools/testenv.lua")
        env.numberWidth, env.letterWidth = NUMBER, LETTER
        local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
        local ns = env.Load(locale ~= "enUS" and locale or nil, { before = function()
            fake.Install(env)
            if locale == "deDE" then
                AUCTION_DURATION_ONE, AUCTION_DURATION_TWO, AUCTION_DURATION_THREE = unpack(GERMAN)
            end
            C_AuctionHouse.CalculateCommodityDeposit = function() return 3000 end
            C_AuctionHouse.CalculateItemDeposit = C_AuctionHouse.CalculateCommodityDeposit
        end })
        fake.Bag(0, 1, kind[2], kind[3])
        fake.Open()
        ns.AuctionWindow:SelectTab("sell")
        ns.AuctionSelling:Pick(ns.SellBags:Read()[1])
        env.RunTimers(1)
        ns.AuctionSelling:SetPrice(232493, true)
        if kind[1] == "gear" then ns.AuctionSelling:SetBid(217177) end
        ns.AuctionSell:FillForm()
        env.Layout()
        if locale == "deDE" then
            suite.check("German " .. kind[1] .. " narrows silver and copper",
                ns.AuctionSell.price.silver:GetWidth() < ns.AuctionSell.STRIP.MONEY.box)
        end
        local where = kind[1] .. " on Sell, " .. locale
        Check(env, where)
        -- The room comes from the gaps: no block runs into the next.
        local blocks, least = Blocks(ns.AuctionSell), nil
        for i = 1, #blocks - 1 do
            local left, _, width = env.Rect(blocks[i])
            local gap = env.Rect(blocks[i + 1]) - (left + width)
            least = math.min(least or gap, gap)
        end
        suite.check(where .. ": the strip's blocks stay apart", least and least >= 4, least)
    end
end

-- The narrowed boxes, as in the German screenshot: silver and copper come
-- down to two numbers and the cursor, and grow with a wider font.
do
    local env = dofile(lfs_cwd .. "/tools/testenv.lua")
    local ns = env.Load()
    local money = ns.Glass.MoneyInput(UIParent, ns.AuctionSell.STRIP.MONEY)
    for _, number in ipairs({ NUMBER, 0.75 }) do
        env.numberWidth = number
        money:Lay(true)
        local left, right = money.silver:GetTextInsets()
        local room, need = money.silver:GetWidth() - left - right, 2 * number * money.silver._fontSize + CURSOR
        suite.check(("a narrowed box, numbers %.2f wide"):format(number), room + 0.01 >= need,
            ("room for %.1f, needs %.1f"):format(room, need))
    end
end

suite.done()
