-- Our auction house window is S(2880) x S(1180): 1600 x 656 game units, the
-- mockups' 4K pixels at the owner's UI scale (the smallest, where UIParent is
-- 2133 x 1200). With the game's default UI scale UIParent is 768 tall
-- whatever the screen, so 1365 wide on any 16:9 screen (1080p, 1440p, 4K).
-- There the window is wider than the screen: its right end, with the close
-- gem, the fold gem and Scan, is off the screen. Nothing scales it to fit.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_fits_screen")

-- The game's default UI scale on a 16:9 screen.
env.SCREEN_W, env.SCREEN_H = 768 * 16 / 9, 768

local ns = env.Load(nil, { before = function() fake.Install(env) end })
local Window = ns.AuctionWindow

fake.Open()
local frame = Window.frame
suite.check("our window opens", frame and frame:IsShown())

local l, b, w, h = env.Rect(frame)
suite.check("the window is no wider than the screen", w <= env.SCREEN_W,
    ("window %.0f wide, screen %.0f"):format(w, env.SCREEN_W))
local gl, _, gw = env.Rect(frame.close)
suite.check("the close gem is on the screen", gl + gw <= env.SCREEN_W,
    ("close gem's right end at %.0f, screen ends at %.0f"):format(gl + gw, env.SCREEN_W))

suite.done()
