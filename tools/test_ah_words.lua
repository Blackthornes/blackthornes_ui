-- The auction house in the long languages: German and Russian words in
-- the form labels wrap inside their column, and buttons grow to fit.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_words")

local function Words(text) return env.Plain(text or "") end

for _, locale in ipairs({ "deDE", "ruRU", "frFR", "esES", "zhCN" }) do
    local ns = env.Load(locale, { before = function()
        fake.Install(env)
        _G.BlackthornesTS = { Prices = { WatchScans = function() return true end }, UI = { TriggerScan = function() end }, Scanner = {} }
        _G.BlackthornesTS_API = { version = 1, GetPrice = function() return 500 end }
    end })
    local L = ns.L
    suite.check(locale .. ": translated", L["Auction House"] ~= "Auction House", L["Auction House"])
    fake.Bag(0, 1, 2852, 1)
    fake.Bag(0, 2, 2840, 20)
    fake.Open()
    local Window = ns.AuctionWindow
    for _, key in ipairs({ "sell", "auctions", "bids", "buy" }) do Window:SelectTab(key) end

    -- Every button fits its words.
    local function Fits(button, name)
        local label = button.label
        local need = env.TextWidth(label._text, label._fontSize) + 2 * ns.Theme.S(10)
        suite.check(locale .. ": " .. name .. " fits its words (" .. Words(label._text) .. ")",
            (button:GetWidth() or 0) >= need, tostring(button:GetWidth()) .. " < " .. need)
    end
    local Buy, Sell, Own, Pane = ns.AuctionBuy, ns.AuctionSell, ns.AuctionOwnTabs, ns.AuctionBuyPane
    Fits(Buy.filterButton, "Filter")
    Fits(Buy.searchButton, "Search")
    Fits(Buy.resetButton, "Reset")
    Fits(Sell.maxButton, "Max")
    Fits(Sell.postButton, "Post")
    for i, b in ipairs(Sell.durationButtons) do Fits(b, "duration " .. i) end
    Fits(Own.tabs.auctions.cancel, "Cancel")
    Fits(Own.tabs.bids.bid, "Bid")
    Fits(Own.tabs.bids.buyout, "Buy Now")
    Fits(Pane.buyButton, "Buy Now")
    Fits(Pane.bidButton, "the pane's Bid")
    Fits(Pane.buyoutButton, "the pane's Buy Now")
    Fits(Pane.maxButton, "the pane's Max")
    Pane.buyButton:SetLabel(L["Confirm"])
    Fits(Pane.buyButton, "Confirm")
    Pane.bidButton:SetLabel(L["Confirm"])
    Fits(Pane.bidButton, "the pane's Bid as Confirm")
    Pane.bidButton:SetLabel(L["Bid"])

    -- Tabs fit their words.
    for key, tab in pairs(Window.tabButtons) do
        local need = env.TextWidth(tab.text._text, tab.text._fontSize)
        suite.check(locale .. ": tab " .. key .. " fits", tab:GetWidth() >= need)
    end

    -- The Buy strip: Quantity ends before Total, Total before Buy Now, and
    -- Bid's label over its boxes.
    local function Before(label, nextFrame, name)
        local words = env.TextWidth(label._text, label._fontSize)
        local left = env.Rect(label)
        suite.check(locale .. ": Buy " .. name .. " (" .. Words(label._text) .. ") ends before the next",
            left + words <= env.Rect(nextFrame), (left + words) .. " > " .. env.Rect(nextFrame))
    end
    Before(Pane.quantityRow.label, Pane.totalRow, "Quantity")
    Before(Pane.totalRow.label, Pane.buyButton, "Total")
    Before(Pane.bidRow.label, Pane.buyoutButton, "Bid")

    -- The Sell strip: each label sits over its own block and ends before
    -- the next block starts, with an item picked so Starting Bid shows too.
    Window:SelectTab("sell")
    ns.AuctionSelling:Pick(ns.SellBags:ByItem(2852))
    env.RunTimers(2.5)
    local blocks = { Sell.quantityRow, Sell.priceRow, Sell.bidRow, Sell.durationRow, Sell.depositRow }
    suite.check(locale .. ": Starting Bid shows for an item", Sell.bidRow:IsShown())
    for i, block in ipairs(blocks) do
        local label = block.label
        local words = env.TextWidth(label._text, label._fontSize)
        local left = env.Rect(block)
        local nextLeft = blocks[i + 1] and env.Rect(blocks[i + 1]) or env.Rect(Sell.totalRow)
        suite.check(locale .. ": Sell " .. Words(label._text) .. " ends before the next block",
            left + words <= nextLeft, (left + words) .. " > " .. nextLeft)
    end
    local totalWords = env.TextWidth(Sell.totalRow.label._text, Sell.totalRow.label._fontSize)
    suite.check(locale .. ": Total ends before Post", env.Rect(Sell.totalRow) + totalWords <= env.Rect(Sell.postButton))

    -- A deposit in gold, silver and copper (a 24 hour post of good gear)
    -- still ends before Total, with Starting Bid in the strip too.
    local Selling = ns.AuctionSelling
    local deposit = Selling.Deposit
    Selling.Deposit = function() return 123456 end
    Sell:DrawForm()
    env.Layout()
    local money = env.TextWidth(Sell.deposit._text, Sell.deposit._fontSize)
    suite.check(locale .. ": a gold deposit ends before Total",
        env.Rect(Sell.deposit) + money + ns.Theme.S(8) <= env.Rect(Sell.totalRow),
        (env.Rect(Sell.deposit) + money) .. " > " .. env.Rect(Sell.totalRow))
    -- A Total laid out at 1g 25s that grows a digit while a price is typed
    -- leaves the boxes where they are.
    local total0 = Selling.Total
    Selling.Total = function() return 12500 end
    Sell:DrawForm()
    env.Layout()
    Sell:LayoutForm()
    env.Layout()
    local boxAt = env.Rect(Sell.price.boxes[1])
    Selling.Total = function() return 125000 end
    Sell:DrawForm()
    env.Layout()
    suite.check(locale .. ": a Total a digit longer leaves the price boxes be",
        math.abs(env.Rect(Sell.price.boxes[1]) - boxAt) < 0.01, env.Rect(Sell.price.boxes[1]) .. " vs " .. boxAt)
    Selling.Total = total0
    Selling.Deposit = deposit
    -- A big Total (a stack of costly goods) ends before Post.
    local total = Selling.Total
    Selling.Total = function() return 123456789 end
    Sell:DrawForm()
    env.Layout()
    local wide = env.TextWidth(Sell.total._text, Sell.total._fontSize)
    suite.check(locale .. ": a big Total ends before Post",
        env.Rect(Sell.total) + wide + ns.Theme.S(8) <= env.Rect(Sell.postButton),
        (env.Rect(Sell.total) + wide) .. " > " .. env.Rect(Sell.postButton))
    Selling.Total = total
    Sell:DrawForm()

    -- Never "..." in place of words.
    for _, text in ipairs(env.Texts(Window.frame)) do
        suite.check(locale .. ": no cut words", not text:find("%.%.%.$"), text)
    end
    fake.Close()
end

suite.done()
