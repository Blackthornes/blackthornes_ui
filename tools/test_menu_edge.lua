-- With Unlock Bar on, a very short bar at the right edge of the screen: a
-- menu row's flyout opened past the edge, its words cut off. With no room
-- on the right it opens on the menu's left.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("menu_edge")

local function Run(tag, left, width, low, wanted)
    local ns = env.Load(nil, { before = function()
        _G.BlackthornesMinimap = { entries = {
            farmer = { key = "farmer", order = 0, name = "Blackthornes Farmer", icon = "f", open = function() end },
        } }
        _G.BlackthornesFarmer = {
            L = setmetatable({}, { __index = function(_, k) return k end }),
            UI = { Show = function() end, ShowTab = function() end },
        }
        _G.BlackthornesUIDB = { bar = { unlocked = true, width = width,
            spot = { "TOPLEFT", "TOPLEFT", left, low and -(env.SCREEN_H - 100) or -100 } } }
    end })
    local Menu = ns.Menu
    env.Layout()
    Menu:Toggle()
    env.Layout()
    Menu:ShowFlyout(Menu.rows[1])
    env.Layout()
    local ml, _, mw = env.Rect(Menu.frame)
    local fl, _, fw = env.Rect(Menu.flyout)
    suite.check(tag .. ": the flyout is on the screen", fl >= 0 and fl + fw <= env.SCREEN_W + 0.5,
        ("%d to %d of %d"):format(fl, fl + fw, env.SCREEN_W))
    local rim = ns.Glass.Px(Menu.frame, 2)
    if wanted == "left" then
        suite.check(tag .. ": on the menu's left, sharing its rim", math.abs(fl + fw - rim - ml) < 0.6,
            (fl + fw) .. " " .. ml)
    else
        suite.check(tag .. ": on the menu's right, sharing its rim", math.abs(ml + mw - rim - fl) < 0.6,
            (ml + mw) .. " " .. fl)
    end
end

local W = env.SCREEN_W
Run("in the middle", 400, 400, false, "right")
Run("at the right edge", W - 200, 200, false, "left")
Run("low, at the right edge", W - 200, 200, true, "left")

suite.done()
