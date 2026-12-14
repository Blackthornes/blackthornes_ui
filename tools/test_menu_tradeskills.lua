-- The emblem menu: Tradeskills' rows.
-- In Tradeskills, "crafting" is a tab that is only there while its window is
-- docked beside a profession window (UI.DOCK_TABS, TSTabs.DockTab). Asked for
-- anywhere else, UI:SelectTab("crafting") hides every page and shows an empty
-- holder (proved on Tradeskills' own code in ts_crafting_tab.lua).
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("menu_tradeskills")

local asked = {}
local ns = env.Load(nil, { before = function()
    _G.BlackthornesMinimap = { entries = {
        tradeskills = { key = "tradeskills", order = 2, name = "Blackthornes Tradeskills", icon = "ts-icon",
            open = function() end, settings = function() end },
    } }
    _G.BlackthornesTS = {
        L = setmetatable({}, { __index = function(_, k) return k end }),
        UI = {
            Show = function() asked[#asked + 1] = "show" end,
            SelectTab = function(_, key) asked[#asked + 1] = "tab " .. key end,
        },
        -- As Tradeskills answers (UI/Main.lua, TSTabs.DockTab).
        TSTabs = { DockTab = function(key) return key == "auctionhouse" or key == "crafting" or key == "mail" end },
        Queue = { ShowQueue = function() asked[#asked + 1] = "queue" end },
    }
end })
local Menu, Bar = ns.Menu, ns.Bar

-- The player clicks the emblem, hovers Tradeskills, clicks each row.
Bar.emblem:GetScript("OnClick")(Bar.emblem, "LeftButton")
local row = Menu.rows[1]
suite.check("the Tradeskills row is there", env.Plain(row.text._text) == "Tradeskills", row.text._text)
row:GetScript("OnEnter")(row)
suite.check("its flyout opens", Menu.flyout:IsVisible())
local shown, rows, dockOnly = {}, {}, nil
for _, fr in ipairs(Menu.flyoutRows) do
    if fr:IsVisible() then
        shown[#shown + 1] = env.Plain(fr.text._text)
        rows[#rows + 1] = fr
    end
end
-- A click closes the menu, so the rows were gathered first.
for _, fr in ipairs(rows) do
    do
        asked = {}
        fr:GetScript("OnClick")(fr, "LeftButton")
        for _, what in ipairs(asked) do
            local key = what:match("^tab (.+)$")
            if key and _G.BlackthornesTS.TSTabs.DockTab(key) then dockOnly = key end
        end
    end
end
suite.check("the flyout has Tradeskills' windows", #shown >= 4, table.concat(shown, ", "))
suite.check("no row asks for a tab that is only there beside a profession window",
    dockOnly == nil, "asked for the docked-only tab '" .. tostring(dockOnly) .. "': Tradeskills' window opens empty")
suite.done()
