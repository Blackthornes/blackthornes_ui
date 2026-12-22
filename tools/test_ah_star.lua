-- The star beside the item's name on Buy: an outline until the item is one
-- of the player's favorites, then gold. A click adds it or takes it out, and
-- the star on its result keeps in step, whichever way it was changed.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_star")

local ns = env.Load("deDE", { before = function()
    fake.Install(env)
    _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    _G.BlackthornesTS_API = { version = 1, GetPrice = function() return 1234567 end }
end })
local Buy, Pane, Buying, Theme = ns.AuctionBuy, ns.AuctionBuyPane, ns.AuctionBuying, ns.Theme
local S = Theme.S

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function ResultRow(id)
    for _, row in ipairs(Buy.results.rows) do
        if row:IsShown() and row.data and row.data.itemID == id then return row end
    end
end
local function Filled() return (Pane.star.mark._texture or ""):find("star_fill", 1, true) ~= nil end

fake.Open()
Buy:Search()
env.RunTimers(2.5)
fake.browse = {
    { itemKey = Key(2840), totalQuantity = 3425, minPrice = 349 },
    { itemKey = Key(2852), totalQuantity = 2, minPrice = 19000 },
}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
suite.check("nothing picked: no star", not Pane.star:IsVisible())

Click(ResultRow(2840))
env.RunTimers(2.5)
suite.check("an item picked: a star by its name", Pane.star:IsVisible())
suite.check("an outline while it isn't a favorite", not Filled(), Pane.star.mark._texture)
env.Layout()
local nameLeft, nameBottom, _, nameHeight = env.Rect(Pane.name)
local left, bottom, width, height = env.Rect(Pane.star.mark)
local words = env.TextWidth(Pane.name._text, Pane.name._fontSize)
suite.near("a little right of the last letter", left, nameLeft + words + S(20), 1)
suite.near("level with the name", bottom + height / 2, nameBottom + nameHeight / 2, 1)

Click(Pane.star)
suite.check("a click adds it", fake.favorites[2840] == true)
suite.check("the star fills in", Filled())
suite.check("and so does the star on its result", ResultRow(2840).star:IsShown())
suite.check("the item stays picked", Buying.item and Buying.item.itemID == 2840)
Click(Pane.star)
suite.check("a second click takes it out", fake.favorites[2840] == nil and not Filled() and not ResultRow(2840).star:IsShown())

-- A right-click on the result does the same, and the pane's star follows.
Click(ResultRow(2840), "RightButton")
suite.check("a right-click on the result fills the star by the name", fake.favorites[2840] == true and Filled())
-- The game may say so by itself, late.
fake.favorites[2840] = nil
env.Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
suite.check("taken out elsewhere: an outline again", not Filled())

Click(ResultRow(2852))
fake.favorites[2852] = true
env.Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
suite.check("gear has it too", Pane.star:IsVisible() and Filled())
Click(ResultRow(2840))
suite.check("each item shows its own", not Filled())

-- A long name wraps short of the star, and the star short of Value.
env.RunTimers(2.5)
Buying.item.name = "Beschwörerstiefel des Kanalisierers der uralten Gezeitenhöhlen von Nazjatar"
Pane:Draw()
env.Layout()
nameLeft, nameBottom, width, nameHeight = env.Rect(Pane.name)
left, bottom, _, height = env.Rect(Pane.star.mark)
local _, _, starWidth = env.Rect(Pane.star.mark)
suite.check("Value shows", Pane.valueRow:IsShown())
suite.check("a long name stops before the star", nameLeft + width <= left, (nameLeft + width) .. " > " .. left)
suite.check("and the star before Value", left + starWidth <= env.Rect(Pane.valueLabel) - S(20),
    (left + starWidth) .. " > " .. env.Rect(Pane.valueLabel))

suite.done()
