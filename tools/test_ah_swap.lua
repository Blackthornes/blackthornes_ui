-- Swapping between our auction house and the game's from inside the windows
-- (the owner, 2026-12-14). Ours has a Blizzard AH button; the game's window,
-- while in use, has our Blackthornes UI button in its title bar, left of its
-- close button. Both set the same key as "Use the Game's Auction House:", so
-- the auction house opens the way it was left and the switch follows. After
-- an error in ours, the game's window shows no button until the next visit.
-- The game's window is never touched: only our button is shown, hidden or
-- placed.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_swap")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = {
        UI = { TriggerScan = function() end },
        Scanner = { isScanning = false },
        Prices = { WatchScans = function() return true end },
    }
end })
local AH, Window, Settings = ns.AuctionHouse, ns.AuctionWindow, ns.Settings
local game = _G.AuctionHouseFrame
local close = game.CloseButton
local db = ns.DB()

local fail = false
Window:RegisterTab("test", {
    order = 0, label = "Test",
    show = function() if fail then error("boom") end end,
})
local errors = {}
_G.geterrorhandler = function() return function(err) errors[#errors + 1] = err end end

-- Tradeskills' drawer beside the game's window.
local drawer = env.New("Frame", UIParent, "BlackthornesTSPostPanel")
drawer:EnableMouse(true)
drawer:SetAlpha(1)
_G.BlackthornesTSPostPanel = drawer

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Back() return Window.gameButton end
local function BackShown() return Back() ~= nil and Back():IsShown() end
local function Untouched(what, frame)
    for _, method in ipairs({ "Hide", "Show", "SetPoint", "ClearAllPoints", "SetParent", "SetFrameLevel" }) do
        suite.check("no " .. method .. " on " .. what, #env.Calls(frame, method) == 0, #env.Calls(frame, method))
    end
end

-- The Settings switch, in Blackthornes UI's own window.
Settings:Show()
local switch
for _, s in ipairs(Settings.switches) do
    if env.Plain(s.label._text) == "Use the Game's Auction House:" then switch = s end
end
suite.check("the switch starts off", switch and not switch:IsOn())

-- Ours opens; the game's window has no button of ours.
fake.Open()
local frame = Window.frame
local blizzard = frame.gameAH
suite.check("ours opens", frame:IsShown() and game:GetAlpha() == 0)
suite.check("Blizzard AH shows in ours", blizzard:IsShown() and env.Plain(blizzard.label._text) == "Blizzard AH",
    env.Plain(blizzard.label._text))
suite.check("no button on the game's window while ours is in use", not BackShown())

-- Blizzard AH: ours goes, the auction house stays open, the game's window
-- and the drawer come back.
local closes = fake.Count("CloseAuctionHouse")
Click(blizzard)
suite.check("ours goes", not frame:IsShown())
suite.check("the auction house stays open", fake.Count("CloseAuctionHouse") == closes and AH.open)
suite.check("the game's window comes back", game:GetAlpha() == 1 and game:IsMouseClickEnabled())
suite.check("its close button takes clicks again", close:IsMouseClickEnabled())
suite.check("the drawer comes back", drawer:GetAlpha() == 1 and drawer:IsMouseClickEnabled())
suite.check("the pick is kept", db.useGameAH == true)
suite.check("the switch follows", switch:IsOn())

-- Our button in the game's title bar, left of its close button.
local back = Back()
suite.check("the game's window has our button", BackShown())
suite.check("it reads Blackthornes UI", env.Plain(back.label._text) == "Blackthornes UI", env.Plain(back.label._text))
suite.check("it goes where the game's window goes", back:GetParent() == game)
suite.check("it draws over the title bar and the close button",
    back:GetFrameLevel() > close:GetFrameLevel() and back:GetFrameLevel() > game.TitleContainer:GetFrameLevel(),
    back:GetFrameLevel())
env.Layout()
local closeLeft = close:GetLeft()
suite.check("it sits left of the close button", back:GetRight() < closeLeft and closeLeft - back:GetRight() < 12,
    tostring(back:GetRight()) .. " " .. tostring(closeLeft))
local function Middle(f) return (f:GetTop() + f:GetBottom()) / 2 end
suite.check("level with it", math.abs(Middle(back) - Middle(close)) < 0.01)
suite.check("its height as drawn", math.abs(back:GetHeight() - ns.Theme.S(36)) < 0.01, back:GetHeight())
suite.check("it fits its words", back:GetWidth() > back.label:GetStringWidth(), back:GetWidth())
GameTooltip._owner = nil
back:GetScript("OnEnter")(back)
suite.check("under the mouse it lights, with no hover", back.lit and not GameTooltip:IsOwned(back))
back:GetScript("OnLeave")(back)

-- The pick is kept: the next visit opens the game's window, with our button.
fake.Close()
suite.check("walking away puts our button away", not BackShown())
fake.Open()
suite.check("the next visit opens the game's window", not frame:IsShown() and game:GetAlpha() == 1)
suite.check("with our button", BackShown())
suite.check("one button, made once", Back() == back)

-- Blackthornes UI: ours opens again, the game's window and the drawer fade.
Click(back)
suite.check("ours opens again", frame:IsShown())
suite.check("the game's window fades", game:GetAlpha() == 0 and not game:IsMouseClickEnabled())
suite.check("the drawer fades", drawer:GetAlpha() == 0)
suite.check("our button goes", not BackShown())
suite.check("the pick is kept", db.useGameAH == false)
suite.check("the switch follows", not switch:IsOn())
suite.check("the auction house stayed open", fake.Count("CloseAuctionHouse") == closes)

-- The switch still swaps them too, and our button follows it.
switch:GetScript("OnClick")(switch)
suite.check("the switch on brings our button", db.useGameAH == true and BackShown() and not frame:IsShown())
suite.check("faded with the game's window and back, it takes clicks", Back():IsMouseClickEnabled())
switch:GetScript("OnClick")(switch)
suite.check("the switch off puts it away", db.useGameAH == false and not BackShown() and frame:IsShown())

-- An error in ours opened from the game's window: the game's window comes
-- back, with no button, so nothing loops.
Click(blizzard)
fail = true
Click(Back())
suite.check("an error brings the game's window back", not frame:IsShown() and game:GetAlpha() == 1
    and game:IsMouseClickEnabled())
suite.check("and the drawer", drawer:GetAlpha() == 1)
suite.check("no button after an error", not BackShown())
suite.check("the error reaches the error handler", #errors == 1, #errors)
suite.check("the auction house stays open", AH.open and fake.Count("CloseAuctionHouse") == closes)
AH:Apply()
suite.check("still no button for the rest of the visit", not BackShown())
fake.Close()
fail = false
fake.Open()
suite.check("the next visit opens ours, as last picked", frame:IsShown() and db.useGameAH == false)
fake.Close()

-- An error in ours as the auction house opens: no button either, and the
-- window Tradeskills opened for the auction house stays (ours closes it
-- only while ours stands in for it).
local ui = _G.BlackthornesTS.UI
function ui:CloseWithShop(which) if self.openedFor == which then self.openedFor = nil end end
ui.openedFor = "auction"
fake.Open()
env.RunTimers(0.1)
suite.check("ours open: Tradeskills' own window goes", ui.openedFor == nil)
fake.Close()
ui.openedFor = "auction"
fail = true
fake.Open()
env.RunTimers(0.1)
suite.check("an error on opening leaves Tradeskills' own window open", ui.openedFor == "auction")
fake.Close()
fail = false
-- Ours opens, then fails as it looks again a moment later.
game._shown = true
env.Fire("AUCTION_HOUSE_SHOW")
ui.openedFor = "auction"
local cover = AH.Cover
AH.Cover = function() error("boom") end
env.RunTimers(0.1)
AH.Cover = cover
suite.check("so does an error a moment after", AH.failedThisVisit and ui.openedFor == "auction")
ui.openedFor = nil
fake.Close()
fail = true
fake.Open()
suite.check("an error on opening brings the game's window back", not frame:IsShown() and game:GetAlpha() == 1)
suite.check("with no button", not BackShown())
fake.Close()
fail = false

-- The game builds its window on the auction house's first open, after we
-- hear of it: our button comes once the window is there.
db.useGameAH = true
_G.AuctionHouseFrame = nil
game._shown = true
env.Fire("AUCTION_HOUSE_SHOW")
suite.check("no game's window yet, no button and nothing breaks", not BackShown())
_G.AuctionHouseFrame = game
env.RunTimers(0.1)
suite.check("our button comes with the game's window", BackShown())
fake.Close()
db.useGameAH = false

Untouched("the game's window", game)
Untouched("its close button", close)

-- A game's window without a close button where we look: our button still
-- shows, at its top right corner.
fake.Open()
Click(blizzard)
game.CloseButton = nil
_G.AuctionHouseFrameCloseButton = nil
AH:Apply()
local point, relative, relPoint = Back():GetPoint(1)
suite.check("without a close button, it sits at the top right", BackShown() and point == "TOPRIGHT"
    and relative == game and relPoint == "TOPRIGHT", tostring(point) .. " " .. tostring(relPoint))
Click(Back())
fake.Close()

-- Without Tradeskills, Blizzard AH sits next to the gems.
local ns2 = env.Load(nil, { before = function() fake.Install(env) end })
fake.Open()
local frame2 = ns2.AuctionWindow.frame
local button2 = frame2.gameAH
env.Layout()
suite.check("without Tradeskills, no Scan", not frame2.scan:IsShown())
suite.check("Blizzard AH shows", button2:IsShown())
suite.check("next to the gems", button2:GetRight() < frame2.fold:GetLeft()
    and frame2.fold:GetLeft() - button2:GetRight() < 40,
    tostring(button2:GetRight()) .. " " .. tostring(frame2.fold:GetLeft()))
Click(button2)
suite.check("it swaps there too", not frame2:IsShown() and ns2.AuctionWindow.gameButton:IsShown())
Click(ns2.AuctionWindow.gameButton)
suite.check("and back", frame2:IsShown())
fake.Close()

-- German.
local ns3 = env.Load("deDE", { before = function() fake.Install(env) end })
fake.Open()
local button3 = ns3.AuctionWindow.frame.gameAH
suite.check("German: Blizzard-AH", env.Plain(button3.label._text) == "Blizzard-AH", env.Plain(button3.label._text))
Click(button3)
suite.check("German: the game's button keeps the addon's name",
    env.Plain(ns3.AuctionWindow.gameButton.label._text) == "Blackthornes UI")
fake.Close()

-- Another auction addon can shrink the game's window to a dot to keep it
-- out of sight and grow it back later (it sets its scale to a thousandth
-- while its own auction window is up). Our button, made in the
-- shrunk window, took its sizes from the dot: grown back, its gold edge
-- covered the screen in a yellow box, and it reached across the window's
-- title, so a click there brought ours back.
local ns4 = env.Load(nil, { before = function() fake.Install(env) end })
local S4, Glass4 = ns4.Theme.S, ns4.Glass
-- In game, words measured in a window shrunk to a dot come out far too
-- wide. The fake measures words the same at any scale, so here they are
-- made to measure as the game's do.
local Region = getmetatable(UIParent:CreateFontString())
local plainWidth = Region.GetStringWidth
function Region:GetStringWidth()
    local width = plainWidth(self)
    local screen, own = UIParent:GetEffectiveScale(), self:GetEffectiveScale()
    if own < screen / 10 then width = width * screen / own end
    return width
end
local game4 = _G.AuctionHouseFrame
local function FullSize(what, button)
    local edge = Glass4.Px(button, 2)
    suite.check(what .. ": its edge is as thin as on a full-size window",
        math.abs(button.rim:GetHeight() - edge) < 0.001 and math.abs(button.rims[3]:GetWidth() - edge) < 0.001,
        tostring(button.rim:GetHeight()) .. " " .. tostring(edge))
    suite.check(what .. ": so is its bevel", math.abs(button.bevelTop:GetHeight() - edge) < 0.001,
        button.bevelTop:GetHeight())
    local words = button.label:GetStringWidth()
    suite.check(what .. ": it is only as wide as its words", button:GetWidth() > words
        and button:GetWidth() < words + S4(60), tostring(button:GetWidth()) .. " " .. tostring(words))
end
fake.Open()
game4:SetScale(0.001)
Click(ns4.AuctionWindow.frame.gameAH)
local back4 = ns4.AuctionWindow.gameButton
suite.check("shrunk by another addon, our button still comes", back4 and back4:IsShown())
game4:SetScale(1)
FullSize("made in a shrunk window and grown back", back4)
-- Made at full size, then the window is shrunk and the swap made again.
Click(back4)
game4:SetScale(0.001)
Click(ns4.AuctionWindow.frame.gameAH)
game4:SetScale(1)
suite.check("the same button comes back", ns4.AuctionWindow.gameButton == back4 and back4:IsShown())
FullSize("shown again in a shrunk window", back4)
Region.GetStringWidth = plainWidth
fake.Close()

suite.done()
