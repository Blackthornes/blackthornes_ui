-- Tradeskills' drawer stays shown under ours, faded with its mouse off.
-- Tradeskills refreshes it whenever the bags move (UI/PostPanel.lua,
-- PostPanel:Refresh), and each refresh on its Sell view does
--     self.overcutBox:EnableMouse(not average)
-- (UI/PostPanel.lua:3551), and builds a new row when the list grows
-- (Widgets' AcquireRow makes row buttons as they are needed).
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("drawer_box")

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Window = ns.AuctionWindow

-- The drawer as Tradeskills shows it when the auction house opens: the
-- Overcutting check box and one sell row.
local drawer = env.New("Frame", UIParent, "BlackthornesTSPostPanel")
drawer:EnableMouse(true)
drawer:SetAlpha(1)
_G.BlackthornesTSPostPanel = drawer
local overcut = env.New("CheckButton", drawer)
overcut:EnableMouse(true)
local flipped = 0
overcut:SetScript("OnClick", function() flipped = flipped + 1 end)
local row1 = env.New("Button", drawer)

fake.Open()
env.RunTimers(1)
suite.check("ours is open and the drawer is faded", Window.frame:IsShown() and drawer:GetAlpha() == 0)
suite.check("the drawer's pieces take no mouse at open", not overcut:IsMouseClickEnabled()
    and not row1:IsMouseClickEnabled())

-- The bags move (the player posts an item). Tradeskills refreshes its
-- drawer: the box's mouse goes back on, and a new row is built.
-- The real client's EnableMouse(true) turns clicks and mouse-over on
-- together. The fake game's EnableMouse leaves the two flags Veil cleared
-- as they are, which hides this; set them as the client does.
overcut:EnableMouse(true)
overcut:SetMouseClickEnabled(true)
overcut:SetMouseMotionEnabled(true)
local row2 = env.New("Button", drawer)
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(2)

-- Tradeskills shows the drawer again (its own OnShow), which is the one
-- place we cover it a second time.
drawer:Hide()
drawer:Show()
env.RunTimers(2)
suite.check("a row built after the first cover is caught by the second", not row2:IsMouseClickEnabled())
print(string.format("  after the second cover: overcut box takes clicks = %s", tostring(overcut:IsMouseClickEnabled())))
suite.check("the unseen Overcutting box takes no clicks", not overcut:IsMouseClickEnabled(),
    "the faded box takes clicks again, and a second cover skips it: a click there flips Tradeskills' Overcutting unseen")
suite.done()
