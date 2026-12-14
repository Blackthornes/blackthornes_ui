-- After a drag the client anchors a frame by the ninth of the screen its
-- middle is in. Ours is 656 of 1200 units tall, so a drag of a few units
-- down from its first spot leaves it anchored LEFT, CENTER or RIGHT, and
-- KeepSpot saves that point. Folding sets only the height.
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("fold_anchor")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    -- What the client hands GetPoint after the window was dragged to the
    -- middle of the screen, as KeepSpot saved it last time.
    _G.BlackthornesUIDB = { windowSpots = { auctionHouse = { "CENTER", "CENTER", 40, -60 } } }
end })
local Window = ns.AuctionWindow

fake.Open()
env.RunTimers(1)
local frame = Window.frame
suite.check("ours is open", frame:IsShown())
local fold = frame.fold
local l0, b0, w0, h0 = env.Rect(frame)
local fl, fb, fw, fh = env.Rect(fold)
local gemTop = fb + fh
print(string.format("  open: window top at %.0f, the fold gem's top at %.0f", b0 + h0, gemTop))

fold:GetScript("OnClick")(fold, "LeftButton")
env.RunTimers(1)
local l1, b1, w1, h1 = env.Rect(frame)
local fl1, fb1, fw1, fh1 = env.Rect(fold)
print(string.format("  folded: window top at %.0f, the fold gem's top at %.0f", b1 + h1, fb1 + fh1))
suite.check("ours is folded", Window.folded == true)
suite.check("the folded strip stays where the window's top was", math.abs((b1 + h1) - (b0 + h0)) < 1,
    string.format("the strip and its fold gem jumped %.0f units down, out from under the mouse", (b0 + h0) - (b1 + h1)))
suite.done()
