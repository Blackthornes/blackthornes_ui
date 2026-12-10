-- Our auction house window opens in place of the game's: the game's window
-- and the Tradeskills drawer fade, and come back on close, on the switch
-- and on any error.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_open")

local scans = 0
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = {
        AHQueue = nil,
        UI = { TriggerScan = function() scans = scans + 1 end },
        Scanner = { isScanning = false },
        Prices = { WatchScans = function() return true end },
    }
end })
local AH, Window = ns.AuctionHouse, ns.AuctionWindow
local game = _G.AuctionHouseFrame

-- A tab of our own to see pages built and shown.
local shown, hidden, built = 0, 0, 0
local fail = false
Window:RegisterTab("test", {
    order = 0, label = "Test",
    build = function(page) built = built + 1; page.marker = true end,
    show = function() shown = shown + 1; if fail then error("boom") end end,
    hide = function() hidden = hidden + 1 end,
})

suite.check("a fresh save uses ours", AH:IsOurs())
suite.check("nothing shows before the auction house opens", not (Window.frame and Window.frame:IsShown()))

-- The Tradeskills drawer shows when the auction house opens.
local drawer = env.New("Frame", UIParent, "BlackthornesTSPostPanel")
drawer:EnableMouse(true)
drawer:SetAlpha(1)
_G.BlackthornesTSPostPanel = drawer

fake.Open()
local frame = Window.frame
suite.check("ours opens with the auction house", frame and frame:IsShown())
suite.check("it names itself top left", env.HasText(frame, "Auction House"))
suite.check("the game's window is faded", game:GetAlpha() == 0 and not game:IsMouseClickEnabled())
suite.check("the game's window stays open", game:IsShown())
suite.check("the drawer is faded", drawer:GetAlpha() == 0 and not drawer:IsMouseClickEnabled())
for _, method in ipairs({ "Hide", "Show", "SetPoint" }) do
    suite.check("no " .. method .. " on the game's window", #env.Calls(game, method) == 0)
end
suite.check("the first tab is built and shown", built == 1 and shown == 1)
suite.check("tabs are plain words", env.HasText(frame, "Test"))
suite.check("gold shows bottom left", env.Plain(frame.gold._text) == "124g 60s 18c", env.Plain(frame.gold._text))
suite.check("Scan shows when Tradeskills can scan", frame.scan:IsShown())
frame.scan:GetScript("OnClick")(frame.scan)
suite.check("Scan starts Tradeskills' scan", scans == 1)

-- The drawer shown again by Tradeskills is faded again.
drawer:SetAlpha(1)
drawer:Hide()
drawer:Show()
local onShow = drawer:GetScript("OnShow")
if onShow then onShow(drawer) end
suite.check("the drawer shown again is faded again", drawer:GetAlpha() == 0)

-- Tradeskills fades its drawer in after it shows it: its Motion:Open steps
-- the drawer's alpha from 0 up to 1 after OnShow has run (at once to 1 with
-- window effects off). That left the drawer showing behind ours.
drawer:Hide()
drawer:Show()
for _, step in ipairs({ 0, 0.25, 0.6, 1 }) do drawer:SetAlpha(step) end
suite.check("the drawer stays faded through Tradeskills' fade-in", drawer:GetAlpha() == 0, drawer:GetAlpha())
drawer:SetAlpha(1)
suite.check("and with window effects off", drawer:GetAlpha() == 0, drawer:GetAlpha())
suite.check("its mouse stays off", not drawer:IsMouseClickEnabled())

-- Money changes.
env.money = 2000000
env.Fire("PLAYER_MONEY")
suite.check("gold follows the purse", env.Plain(frame.gold._text) == "200g 0s", env.Plain(frame.gold._text))

-- No See-Through gem: it is for the windows used out in the world (the
-- owner, 2026-12-10).
suite.check("no See-Through gem", frame.seeGem == nil and Window.see == nil)

-- Folding.
frame.fold:GetScript("OnClick")(frame.fold)
suite.check("the fold gem folds to the top strip", Window.folded and frame:GetHeight() < Window.HEIGHT / 4)
suite.check("folded, the page hides", not Window.pages.test:IsShown() and hidden == 1)
frame.fold:GetScript("OnClick")(frame.fold)
suite.check("again opens it out", not Window.folded and frame:GetHeight() == Window.HEIGHT and Window.pages.test:IsShown())

-- The close gem closes the auction house.
frame.close:GetScript("OnClick")(frame.close)
suite.check("closing ours asks the game to close the auction house", fake.Count("CloseAuctionHouse") == 1)
fake.Close()
suite.check("ours is hidden", not frame:IsShown())
suite.check("the game's window is back", game:GetAlpha() == 1 and game:IsMouseClickEnabled())
suite.check("the drawer is back", drawer:GetAlpha() == 1 and drawer:IsMouseClickEnabled())

-- The game closing first (walking away) hides ours without asking again.
fake.Open()
fake.Close()
suite.check("walking away hides ours", not frame:IsShown())
suite.check("without a second close call", fake.Count("CloseAuctionHouse") == 1)

-- Escape: the window is a special frame.
local special = false
for _, name in ipairs(UISpecialFrames) do if name == "BlackthornesUIAuctionHouse" then special = true end end
suite.check("Escape closes ours", special)

-- The switch while open.
fake.Open()
ns.DB().useGameAH = true
AH:Apply()
suite.check("the switch hides ours", not frame:IsShown())
suite.check("without closing the auction house", fake.Count("CloseAuctionHouse") == 1)
suite.check("the game's window is back", game:GetAlpha() == 1)
ns.DB().useGameAH = false
AH:Apply()
suite.check("the switch back opens ours again", frame:IsShown() and game:GetAlpha() == 0)
fake.Close()

-- Tradeskills starts its drawer's fade-in before ours opens (its alpha at 0
-- when we first fade it). Once ours steps aside, the drawer shows in full.
fake.Close()
drawer:Hide()
drawer:Show()
drawer:SetAlpha(0)
fake.Open()
drawer:SetAlpha(1)
suite.check("faded while ours is open", drawer:GetAlpha() == 0, drawer:GetAlpha())
ns.DB().useGameAH = true
AH:Apply()
suite.check("the switch brings the drawer back in full", drawer:GetAlpha() == 1, drawer:GetAlpha())
suite.check("with its mouse", drawer:IsMouseClickEnabled())
drawer:SetAlpha(0.5)
suite.check("Tradeskills sets its alpha freely then", drawer:GetAlpha() == 0.5, drawer:GetAlpha())
drawer:SetAlpha(1)
ns.DB().useGameAH = false
AH:Apply()
fake.Close()

-- With the switch on, ours never opens.
ns.DB().useGameAH = true
fake.Open()
suite.check("with the game's chosen, ours stays shut", not frame:IsShown() and game:GetAlpha() == 1)
fake.Close()
ns.DB().useGameAH = false

-- An error inside ours brings the game's window back for that visit.
local errors = {}
_G.geterrorhandler = function() return function(err) errors[#errors + 1] = err end end
fail = true
fake.Open()
suite.check("an error hides ours", not frame:IsShown())
suite.check("the game's window is back at once", game:GetAlpha() == 1 and game:IsMouseClickEnabled())
suite.check("the drawer is back", drawer:GetAlpha() == 1)
suite.check("the error still reaches the error handler", #errors == 1)
suite.check("the auction house stays open", fake.Count("CloseAuctionHouse") == 1)
fail = false
AH:Apply()
suite.check("ours stays off for that visit", not frame:IsShown())
fake.Close()
fake.Open()
suite.check("the next visit tries ours again", frame:IsShown())
fake.Close()

-- The game's SetPostItem comes to our Sell tab when there is one.
local picked
ns.AuctionSell = ns.AuctionSell or {}
local oldPick = ns.AuctionSell.PickFromGame
ns.AuctionSell.PickFromGame = function(_, location) picked = location end
fake.Open()
game:SetPostItem({ bagID = 0, slotIndex = 1 })
suite.check("a bag item sent to the game's Sell tab comes to ours", picked and picked.slotIndex == 1)
ns.AuctionSell.PickFromGame = oldPick
fake.Close()

-- The window's spot is kept.
fake.Open()
frame:GetScript("OnDragStart")(frame)
frame:GetScript("OnDragStop")(frame)
suite.check("its spot is kept", type(ns.DB().windowSpots.auctionHouse) == "table")
fake.Close()

-- Another interaction closing the auction house.
fake.Open()
_G.AuctionHouseFrame._shown = false
env.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 21)
suite.check("the interaction closing hides ours", not frame:IsShown() and game:GetAlpha() == 1)

suite.done()
