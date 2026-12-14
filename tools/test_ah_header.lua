-- The top of our auction house with Tradeskills loaded, as its own drawer's
-- top had it: the Potential Sale Total (with its card), Tradeskills, and
-- Post Crafted while Tradeskills has it on. Blizzard AH (the game's window
-- in place of ours) sits left of them all. Without them, as before.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_header")

local saleOn, confirming = true, false
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.L.Format = function(key, ...) return string.format(key, ...) end
    -- Tradeskills' Sale Total, as UI/SaleTotal.lua works it out.
    ts.SaleTotal = {
        listed = 0, listings = 0,
        IsOn = function() return saleOn end,
        Left = function(lines)
            local total, count = 0, 0
            for _, line in ipairs(lines) do
                if not line.held and not line.noted then
                    count = count + 1
                    total = total + (line.postTotal or 0)
                end
            end
            return total, count
        end,
        Confirming = function() return confirming end,
    }
    ts.UI = {
        TriggerScan = function() end,
        OpenFullHere = function() tsfake.calls[#tsfake.calls + 1] = { "OpenFullHere" } end,
        Show = function() tsfake.calls[#tsfake.calls + 1] = { "UIShow" } end,
        POST_CRAFTED_BUTTON = false,
    }
    ts.Scanner = { GetScanStatus = function() return nil end }
    _G.BlackthornesTS = ts
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return nil end }
end })
local Window = ns.AuctionWindow
local ts = _G.BlackthornesTS

local function Text(fs) return env.Plain(fs._text) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Wait() env.RunTimers(2.5) end

local lines = {
    { itemID = 2840, label = "Copper Bar", count = 25, postQuantity = 20, unitPrice = 380, postTotal = 7600 },
    { itemID = 2852, label = "Bronze Tube", count = 1, postQuantity = 1, unitPrice = 21000, postTotal = 21000 },
    { itemID = 2770, label = "Copper Ore", count = 37, postQuantity = 37, unitPrice = 45, postTotal = 1665,
        held = "Keep on Hand: 20" },
}
tsfake.SetLines(lines)
fake.Open()
Window:SelectTab("sell")
Wait()
Window:UpdateScan()
local frame = Window.frame
local worth = frame.worth

-- Potential Sale Total: Tradeskills' words and its number.
suite.check("the worth reads Potential Sale Total", worth:IsShown()
    and Text(worth.label) == "Potential Sale Total:" and Text(worth.coins) == "2g 86s",
    Text(worth.label) .. " " .. Text(worth.coins))

-- Listing one: its worth moves from the list into what went up, so the
-- number holds still.
ts.SaleTotal.listed, ts.SaleTotal.listings = 7600, 1
tsfake.SetLines({ lines[2], lines[3] })
Window:UpdateWorth()
suite.check("it holds still as one is listed", Text(worth.coins) == "2g 86s", Text(worth.coins))

-- While a listing is still being confirmed, the bags may not show it gone:
-- the number waits.
confirming = true
ts.SaleTotal.listed, ts.SaleTotal.listings = 28600, 2
Window:UpdateWorth()
suite.check("it waits while a listing is confirmed", Text(worth.coins) == "2g 86s", Text(worth.coins))
confirming = false
tsfake.SetLines({ lines[3] })
Window:UpdateWorth()
suite.check("and holds still once it went up", Text(worth.coins) == "2g 86s", Text(worth.coins))

-- Its card, in Tradeskills' words.
worth:GetScript("OnEnter")(worth)
local tipText = table.concat((function()
    local out = {}
    for _, line in ipairs(GameTooltip._lines) do out[#out + 1] = tostring(line) end
    return out
end)(), "\n")
suite.check("the card names it", tipText:find("Potential Sale Total", 1, true) ~= nil, tipText)
suite.check("says what it is", tipText:find("It stays the same as you list things", 1, true) ~= nil)
suite.check("how many went up", tipText:find("Listed: 2 of 2", 1, true) ~= nil, tipText)
suite.check("what is still to list", tipText:find("Still to List:", 1, true) ~= nil)
suite.check("and how many were held back", tipText:find("Held Back: 1 (not counted)", 1, true) ~= nil, tipText)
worth:GetScript("OnLeave")(worth)

-- A new visit starts again from the list.
ts.SaleTotal.listed, ts.SaleTotal.listings = 0, 0
tsfake.SetLines(lines)
fake.Close()
fake.Open()
Window:SelectTab("sell")
Wait()
suite.check("a new visit starts from the list", Text(worth.coins) == "2g 86s", Text(worth.coins))

-- Its switch off: Ready to Sell's worth, as before.
saleOn = false
Window:UpdateWorth()
suite.check("with Tradeskills' switch off, Ready to Sell as before", Text(worth.label) == "Ready to Sell"
    and Text(worth.coins) == "2g 86s", Text(worth.label))
saleOn = true
Window:UpdateWorth()

-- The Tradeskills button (once called Full Window, the owner renamed it
-- 2026-12-10): Tradeskills' window, here.
local full = frame.fullWindow
suite.check("the Tradeskills button shows", full:IsShown() and Text(full.label) == "Tradeskills", Text(full.label))
tsfake.Clear()
Click(full)
suite.check("it opens Tradeskills' full window", tsfake.Called("OpenFullHere") ~= nil)

-- From the right: Scan, Tradeskills, then the worth.
env.Layout()
local scanLeft = frame.scan:GetLeft()
local fullLeft, fullRight = full:GetLeft(), full:GetRight()
local worthRight = worth:GetRight()
suite.check("Tradeskills sits left of Scan", fullRight and scanLeft and fullRight < scanLeft,
    tostring(fullRight) .. " " .. tostring(scanLeft))
suite.check("the worth sits left of Tradeskills", worthRight and fullLeft and worthRight < fullLeft,
    tostring(worthRight) .. " " .. tostring(fullLeft))
local gameAH = frame.gameAH
suite.check("Blizzard AH shows", gameAH:IsShown() and Text(gameAH.label) == "Blizzard AH", Text(gameAH.label))
suite.check("Blizzard AH sits left of Tradeskills", gameAH:GetRight() < fullLeft
    and fullLeft - gameAH:GetRight() < 20, tostring(gameAH:GetRight()) .. " " .. tostring(fullLeft))
suite.check("the worth sits left of Blizzard AH", worthRight < gameAH:GetLeft(),
    tostring(worthRight) .. " " .. tostring(gameAH:GetLeft()))
suite.check("on one line with Scan", math.abs(gameAH:GetTop() - frame.scan:GetTop()) < 0.01)

-- Folded, the buttons go away with the rest.
Window:SetFolded(true)
suite.check("folded, Tradeskills goes", not full:IsShown())
suite.check("and Blizzard AH", not gameAH:IsShown())
Window:SetFolded(false)
suite.check("and comes back", full:IsShown() and gameAH:IsShown())

-- Post Crafted: off in Tradeskills, so not here either.
local post = frame.postCrafted
suite.check("Post Crafted stays hidden while Tradeskills has it off", not post:IsShown())

-- Tradeskills turns it on: its click lists the best stack, as its own does.
local nextLine = { itemID = 2840, label = "Copper Bar", postQuantity = 20, unitPrice = 380 }
local canPost, waitFor = true, nil
ts.UI.POST_CRAFTED_BUTTON = true
ts.Posting.GetPostable = function() return { nextLine } end
ts.Posting.GetNextPostable = function() return nextLine end
ts.Posting.GetSummary = function() return 1, 7600 end
ts.Posting.CanPost = function() if canPost then return true end return false, "The auction house is busy." end
ts.Posting.IsBlocked = function() return false end
ts.Posting.SecondsUntilPostable = function() return waitFor end
Window:UpdateScan()
suite.check("Post Crafted shows once Tradeskills has it on", post:IsShown() and Text(post.label) == "Post Crafted")
env.Layout()
suite.check("left of Tradeskills", post:GetRight() < full:GetLeft())
suite.check("Blizzard AH moves left of it", gameAH:GetRight() < post:GetLeft())
suite.check("the worth moves left of that", worth:GetRight() < gameAH:GetLeft())
tsfake.Clear()
Click(post)
local request = tsfake.Called("Request")
suite.check("a click lists the best stack", request and request[2] == 2840 and request[3] == 20 and request[4] == 380)
tsfake.Clear()
Click(post, "RightButton")
suite.check("a right-click opens Tradeskills", tsfake.Called("UIShow") ~= nil and not tsfake.Called("Request"))
canPost = false
tsfake.Clear()
Click(post)
suite.check("when it can't list, it says why", not tsfake.Called("Request")
    and tsfake.printed == "The auction house is busy.", tostring(tsfake.printed))
canPost = true
nextLine = nil
Click(post)
suite.check("with nothing to list, it says so", tsfake.printed == "nothing in your bags worth listing right now")
nextLine = { itemID = 2840, label = "Copper Bar", postQuantity = 20, unitPrice = 380 }
post:GetScript("OnEnter")(post)
local hover = tostring(GameTooltip._lines[1])
suite.check("its hover says what a click lists", hover:find("Lists 20 x Copper Bar at", 1, true) ~= nil, hover)
waitFor = 3.2
Window:UpdatePostCrafted()
suite.check("it counts down a wait", Text(post.label) == "4s", Text(post.label))
waitFor = nil
Window:UpdatePostCrafted()
suite.check("and reads its name again", Text(post.label) == "Post Crafted")
ts.UI.POST_CRAFTED_BUTTON = false
Window:UpdateScan()

-- Without Tradeskills' Sale Total or its window call: as before.
ts.SaleTotal = nil
ts.UI.OpenFullHere = nil
Window:UpdateScan()
suite.check("without its Sale Total, Ready to Sell", Text(worth.label) == "Ready to Sell")
suite.check("without its window call, no Tradeskills button", not full:IsShown())
env.Layout()
suite.check("Blizzard AH goes back beside Scan", gameAH:GetRight() < frame.scan:GetLeft()
    and frame.scan:GetLeft() - gameAH:GetRight() < 20)
suite.check("and the worth beside it", worth:GetRight() < gameAH:GetLeft()
    and gameAH:GetLeft() - worth:GetRight() < 40)

suite.done()
