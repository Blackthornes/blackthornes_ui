-- The Goblin Gold readout shows Tradeskills' gold card, or puts it away.
-- Tradeskills also puts the card away by itself: its gold bar hides the card
-- when the mouse leaves the bar (UI/GoldGoal.lua: OnLeave -> HideCard), and
-- when the bar is redrawn. Our readout keeps its own idea of "card showing".
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("gold_card")

local card = { shown = false }
local ns = env.Load(nil, { before = function()
    local ui = { frame = { IsShown = function() return true end } }
    -- As Tradeskills' own: ShowCard shows it, HideCard hides it.
    ui.card = { IsShown = function() return card.shown end }
    function ui:ShowCard() card.shown = true end
    function ui:HideCard() card.shown = false end
    _G.BlackthornesTS = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        GoldGoal = { Total = function() return 1590000, 3 end, Today = function() return 0 end },
        Queue = { Count = function() return 0 end },
        GoldGoalUI = ui,
        UI = { Show = function() end, SelectTab = function() end },
    }
end })
local gold = ns.Readouts.widgets["tradeskills.gold"]
suite.check("the gold readout shows", gold and gold:IsVisible())
local function Click() gold:GetScript("OnClick")(gold, "LeftButton") end

Click()
suite.check("a click shows the card", card.shown == true)

-- The player moves the mouse over Tradeskills' gold bar and off it again:
-- Tradeskills' own OnLeave puts the card away.
_G.BlackthornesTS.GoldGoalUI:HideCard()
suite.check("Tradeskills put the card away itself", card.shown == false)

Click()
suite.check("the next click on the readout shows the card again", card.shown == true,
    "the card stays hidden: this click only told Tradeskills to hide a card that was already gone")
suite.done()
