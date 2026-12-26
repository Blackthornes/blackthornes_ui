-- Post on the Sell tab says in chat what went up: the item, how many and
-- the price. One line for each listing of ours, and none for a listing
-- that is not ours (Tradeskills' List says its own, and so does the game's
-- window with Tradeskills), nor for one refused or lost.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_sell_listed_line")

local lang
local function Lines()
    local out = {}
    for _, line in ipairs(env.chat) do
        -- Coins as letters, colors off.
        line = line:gsub("|T[^|]*coin_(%a)%a*[^|]*|t", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if line:find(lang, 1, true) then out[#out + 1] = line end
    end
    return out
end
local function Has(line, words) return type(line) == "string" and line:find(words, 1, true) ~= nil end
local function Up(id) env.Fire("AUCTION_HOUSE_AUCTION_CREATED", id) end
local function Wait(seconds) for _ = 1, seconds * 2 do env.RunTimers(0.5) end end

for _, withTS in ipairs({ true, false }) do
    lang = "Listed "
    local name = withTS and "with Tradeskills: " or "alone: "
    local ns = env.Load(nil, { before = function()
        fake.Install(env)
        _G.BlackthornesTS = withTS and tsfake.New() or nil
    end })
    local Sell, Selling, Window, Ready = ns.AuctionSell, ns.AuctionSelling, ns.AuctionWindow, ns.AuctionReady
    fake.Bag(0, 1, 2840, 25)
    fake.Bag(0, 2, 2589, 10)
    if withTS then
        tsfake.SetLines({
            { itemID = 2589, label = "Linen Cloth", count = 10, postQuantity = 10, unitPrice = 120, postTotal = 1200 },
        })
    end
    fake.Open()
    Window:SelectTab("sell")
    env.RunTimers(2.5)

    local function Pick(itemID, quantity, price)
        for _, row in ipairs(ns.SellBags:Read()) do
            if row.itemID == itemID then Selling:Pick(row) end
        end
        Wait(1)
        Selling:SetPrice(price, true)
        Selling:SetQuantity(quantity)
        Sell:FillForm()
    end

    Pick(2840, 5, 380)
    env.Click(Sell.postButton)
    suite.check(name .. "nothing is said before it goes up", #Lines() == 0, env.ChatText())
    fake.bags[0][1].count = 20
    Up(1)
    Wait(1)
    suite.check(name .. "one line, with the item, amount and price", #Lines() == 1
        and Has(Lines()[1], "Listed 5x ") and Has(Lines()[1], "Copper Bar") and Has(Lines()[1], " at 3s 80c each."),
        table.concat(Lines(), "\n"))

    Up(2)
    Wait(1)
    suite.check(name .. "a listing that is not ours adds none", #Lines() == 1)

    Pick(2840, 1, 20000)
    env.Click(Sell.postButton)
    fake.bags[0][1].count = 19
    Up(3)
    Wait(1)
    suite.check(name .. "one alone reads its price, with no empty coins", #Lines() == 2
        and Has(Lines()[2], "Copper Bar") and Has(Lines()[2], " for 2g.") and not Has(Lines()[2], "1x"), Lines()[2])

    -- Two sent before the first is up.
    Pick(2840, 5, 380)
    env.Click(Sell.postButton)
    Selling:SetQuantity(3)
    Selling:SetPrice(400, true)
    env.Click(Sell.postButton)
    fake.bags[0][1].count = 14
    Up(4)
    fake.bags[0][1].count = 11
    Up(5)
    Wait(1)
    suite.check(name .. "two in a row each say their own", #Lines() == 4 and Has(Lines()[3], "5x")
        and Has(Lines()[3], "3s 80c") and Has(Lines()[4], "3x") and Has(Lines()[4], " at 4s each."),
        table.concat(Lines(), "\n"))

    -- A slow auction house: the first goes up after the second was sent.
    Pick(2840, 5, 380)
    env.Click(Sell.postButton)
    Wait(4)
    Selling:SetQuantity(2)
    Selling:SetPrice(500, true)
    env.Click(Sell.postButton)
    fake.bags[0][1].count = 6
    Up(51)
    fake.bags[0][1].count = 4
    Up(52)
    Wait(1)
    suite.check(name .. "slow ones each say their own", #Lines() == 6 and Has(Lines()[5], "5x")
        and Has(Lines()[5], "3s 80c") and Has(Lines()[6], "2x") and Has(Lines()[6], " at 5s each."),
        table.concat(Lines(), "\n"))

    -- The first is lost without a word, the second goes up.
    Pick(2840, 3, 380)
    env.Click(Sell.postButton)
    Pick(2589, 4, 120)
    env.Click(Sell.postButton)
    fake.bags[0][2].count = 6
    Up(53)
    Wait(1)
    suite.check(name .. "a lost one is not said to be up", #Lines() == 7 and Has(Lines()[7], "4x")
        and Has(Lines()[7], "Linen Cloth"), table.concat(Lines(), "\n"))
    Wait(12)
    suite.check(name .. "and the lost one is told", Has(env.ChatText(), "could not tell whether that listing went up"))

    -- Refused, then lost, each followed by a listing that is not ours.
    env.Click(Sell.postButton)
    env.Fire("AUCTION_HOUSE_SHOW_ERROR", 1)
    Up(6)
    env.Click(Sell.postButton)
    Wait(12)
    Up(7)
    Wait(1)
    suite.check(name .. "a refused one and a lost one say nothing was listed", #Lines() == 7, table.concat(Lines(), "\n"))

    if withTS then
        env.Click(Ready.list.rows[1].list)
        suite.check(name .. "Tradeskills' List was asked", tsfake.Count("ListRow") == 1)
        Up(8)
        Wait(1)
        suite.check(name .. "its listing gets no second line from us", #Lines() == 7)
    end

    -- The game's own window in use: its listings are not ours.
    ns.AuctionHouse:UseGame(true)
    Wait(1)
    Up(9)
    Wait(1)
    suite.check(name .. "nor does one from the game's window", #Lines() == 7)
end

-- German.
lang = "eingestellt."
local ns = env.Load("deDE", { before = function()
    fake.Install(env)
    _G.BlackthornesTS = nil
end })
fake.Bag(0, 1, 2840, 25)
fake.Open()
ns.AuctionWindow:SelectTab("sell")
ns.AuctionSelling:Pick(ns.SellBags:Read()[1])
Wait(1)
ns.AuctionSelling:SetPrice(380, true)
ns.AuctionSelling:SetQuantity(5)
ns.AuctionSell:FillForm()
env.Click(ns.AuctionSell.postButton)
Up(1)
suite.check("German", #Lines() == 1 and Has(Lines()[1], "5x ") and Has(Lines()[1], "für je 3s 80c eingestellt."), env.ChatText())

suite.done()
