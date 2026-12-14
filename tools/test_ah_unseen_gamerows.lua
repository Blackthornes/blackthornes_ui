-- The game's auction house window stays open under ours, faded with its
-- mouse off (Veil). It is covered on open and once more a moment later,
-- and never again that visit. The game's own browse list keeps listening
-- to AUCTION_HOUSE_BROWSE_RESULTS_UPDATED while it is shown (faded is still
-- shown), and its scroll box makes a row button for each result it can
-- show, the first time it has that many. So our first search makes new rows
-- in the game's faded window, and they take clicks, mouse-over and the
-- wheel: unseen buttons over the screen wherever ours does not cover the
-- game's window (ours folded or dragged away).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_gamerows")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Window, Buy = ns.AuctionWindow, ns.AuctionBuy
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

-- The game's browse list, as Blizzard_AuctionHouseBrowseResultsFrame has
-- it: a scroll box that makes its row buttons as results come in.
local game = _G.AuctionHouseFrame
local list = env.New("Frame", game)
list:EnableMouseWheel(true)
local rows = {}
local listener = env.New("Frame", nil)
listener:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
listener:SetScript("OnEvent", function()
    if not list:IsVisible() then return end
    for i = #rows + 1, #fake.browse do
        local row = env.New("Button", list)   -- a button takes the mouse from the start
        rows[i] = row
    end
end)

fake.Open()
env.RunTimers(1)
suite.check("our window is up and the game's is faded", Window.frame:IsShown() and game:GetAlpha() == 0)
suite.check("the game's list takes no wheel", not list:IsMouseWheelEnabled())

env.Type(Buy.box, "copper")
Click(Buy.searchButton)
env.RunTimers(0.5)
fake.browse = {
    { itemKey = C_AuctionHouse.MakeItemKey(2840), totalQuantity = 30, minPrice = 340 },
    { itemKey = C_AuctionHouse.MakeItemKey(2770), totalQuantity = 12, minPrice = 90 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(1)
suite.check("the game's list made its rows", #rows == 2, #rows)

-- The player folds ours to its top strip: the game's window is uncovered.
Window:SetFolded(true)
env.RunTimers(1)
local live = 0
for _, row in ipairs(rows) do
    if row:IsMouseClickEnabled() or row:IsMouseMotionEnabled() then live = live + 1 end
end
suite.check("no unseen row of the game's takes the mouse", live == 0, live .. " of " .. #rows)

suite.done()
