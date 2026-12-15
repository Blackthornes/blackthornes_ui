-- The emblem menu: one row per loaded addon from the shared minimap list,
-- a flyout of that addon's windows on hover, and Settings last.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("menu")

local calls = {}
local function Note(what) calls[#calls + 1] = what end
local function Setup()
    _G.BlackthornesMinimap = { entries = {
        pets = { key = "pets", order = 2, name = "Blackthornes Pets", icon = "pets-icon",
            open = function() Note("pets open") end, settings = function() Note("pets settings") end },
        farmer = { key = "farmer", order = 0, name = "Blackthornes Farmer", icon = "farmer-icon",
            open = function() error("boom") end, settings = function() Note("farmer settings") end,
            middle = function() Note("farmer middle") end },
    } }
    _G.BlackthornesFarmer = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        UI = { Show = function() Note("show") end, ShowTab = function(_, k) Note("tab " .. k) end },
    }
end

local ns = env.Load(nil, { before = Setup })
local Menu, Bar = ns.Menu, ns.Bar
suite.check("Menu loads", type(Menu) == "table")
suite.check("the menu starts closed", not (Menu.frame and Menu.frame:IsVisible()))

local emblem = Bar.emblem
emblem:GetScript("OnClick")(emblem, "LeftButton")
suite.check("a click on the emblem opens the menu", Menu.frame and Menu.frame:IsVisible())
suite.check("the emblem is lit while its menu is open", emblem.glow:IsShown())

local function Labels(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row:IsVisible() then out[#out + 1] = env.Plain(row.text._text) end
    end
    return table.concat(out, ",")
end
suite.check("rows run by order, then Settings", Labels(Menu.rows) == "Farmer,Pets,Settings", Labels(Menu.rows))
suite.check("rows show the addon's icon", Menu.rows[1].icon._texture == "farmer-icon", Menu.rows[1].icon._texture)

-- The menu hangs from the bar under the emblem.
local ml, mb, mw, mh = env.Rect(Menu.frame)
local bl, bb = env.Rect(Bar.frame)
suite.near("the menu's top is the bar's bottom", mb + mh, bb, 0.01)
suite.near("the menu starts at the bar's left", ml, bl, 0.01)
suite.check("the menu is a drop-down with a gold line", Menu.frame.goldTop ~= nil)

-- Clicks.
local pets = Menu.rows[2]
calls = {}
pets:GetScript("OnClick")(pets, "LeftButton")
suite.check("a left-click opens that addon", table.concat(calls, ", ") == "pets open", table.concat(calls, ", "))
suite.check("and closes the menu", not Menu.frame:IsVisible())
Menu:Toggle()
calls = {}
pets:GetScript("OnClick")(pets, "RightButton")
suite.check("a right-click opens its settings", table.concat(calls, ", ") == "pets settings", table.concat(calls, ", "))
Menu:Toggle()
calls = {}
local farmer = Menu.rows[1]
local ok = pcall(farmer:GetScript("OnClick"), farmer, "LeftButton")
suite.check("an open that raises is no error", ok)
Menu:Toggle()
calls = {}
farmer:GetScript("OnClick")(farmer, "MiddleButton")
suite.check("a middle-click does the addon's middle-click", table.concat(calls, ", ") == "farmer middle", table.concat(calls, ", "))

-- Hover shows that addon's windows.
Menu:Toggle()
farmer:GetScript("OnEnter")(farmer)
suite.check("hover opens a flyout", Menu.flyout and Menu.flyout:IsVisible())
local fl = Labels(Menu.flyoutRows)
suite.check("the flyout lists Farmer's windows", fl:find("^Search,Rankings,Grind") ~= nil, fl)
suite.check("the hovered row stays lit", farmer.isPicked == true)
local fl1 = env.Rect(Menu.flyout)
suite.near("the flyout's left rim lies on the menu's right one", fl1, ml + mw - ns.Glass.Px(Menu.frame, 2), 0.01)
calls = {}
local first = Menu.flyoutRows[1]
first:GetScript("OnClick")(first, "LeftButton")
suite.check("a window's row opens it", table.concat(calls, ", ") == "show, tab search", table.concat(calls, ", "))
suite.check("and closes the menu and flyout", not Menu.frame:IsVisible() and not Menu.flyout:IsVisible())

Menu:Toggle()
pets:GetScript("OnEnter")(pets)
suite.check("an addon with no windows has no flyout", not Menu.flyout:IsVisible())
local settings = Menu.rows[3]
settings:GetScript("OnEnter")(settings)
suite.check("Settings has no flyout", not Menu.flyout:IsVisible())

-- Settings opens ours.
local opened = 0
ns.Settings = ns.Settings or {}
local realOpen = ns.Settings.Open
ns.Settings.Open = function() opened = opened + 1 end
settings:GetScript("OnClick")(settings, "LeftButton")
suite.check("Settings opens ours", opened == 1)
ns.Settings.Open = realOpen

-- Escape closes it.
local found = false
for _, name in ipairs(_G.UISpecialFrames) do if name == Menu.frame:GetName() then found = true end end
suite.check("Escape closes the menu", found)
Menu:Close()
suite.check("closed, the emblem's light goes", not emblem.glow:IsShown())

-- With no shared list, only Settings.
local ns2 = env.Load()
ns2.Menu:Toggle()
suite.check("no shared list: only Settings", Labels(ns2.Menu.rows) == "Settings", Labels(ns2.Menu.rows))

suite.done()
