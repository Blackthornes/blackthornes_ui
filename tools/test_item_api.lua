-- Looking at items. Forever has no GetItemInfo global, only C_Item's, so
-- every look at an item goes through ns.ItemInfo (Core/Init.lua). No file the
-- game loads asks the old globals. An item the game hasn't loaded yet is
-- asked for, and a list that drew it without a name is drawn again once its
-- name comes in.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("item_api")

-- No file the game loads asks the old item globals, which Forever lacks.
local OLD = { "GetItemInfo", "GetItemInfoInstant", "GetItemIcon", "GetItemCount", "GetItemQualityColor" }
local toc = assert(io.open(lfs_cwd .. "/Blackthornes_UI.toc"))
local files, slips = 0, {}
for line in toc:lines() do
    local path = line:gsub("%s+$", "")
    if not path:match("^#") and path:match("%.lua$") then
        path = path:gsub("\\", "/")
        local file = assert(io.open(lfs_cwd .. "/" .. path))
        local text = file:read("*a")
        file:close()
        files = files + 1
        for _, name in ipairs(OLD) do
            local asks = text:find('Global("' .. name .. '"', 1, true)
                or text:find('rawget(_G, "' .. name .. '")', 1, true)
                or text:find('_G["' .. name .. '"]', 1, true)
                or text:find("_G%." .. name .. "[^%w_]")
                or text:find("[^%w_%.:\"]" .. name .. "%s*%(")
            if asks then
                slips[#slips + 1] = path .. " asks " .. name
            end
        end
    end
end
toc:close()
suite.check("every file the game loads was read", files > 30, files)
suite.check("no file asks the old item globals", #slips == 0, table.concat(slips, "; "))

local ns = env.Load(nil, { before = function() fake.Install(env) end })

suite.check("no GetItemInfo global, as on Forever", rawget(_G, "GetItemInfo") == nil)
local name, link, quality = ns.ItemInfo(2840)
suite.check("a loaded item gives its name, link and quality", name == "Copper Bar"
    and type(link) == "string" and link:find("|Hitem:2840", 1, true) and quality == 1)
suite.check("by its link too", ns.ItemInfo(link) == "Copper Bar")
suite.check("nothing asked of nothing", ns.ItemInfo(nil) == nil and ns.ItemInfo("") == nil)

fake.unloaded[2840] = true
fake.loadAsked = {}
suite.check("one not loaded yet gives nil", ns.ItemInfo(2840) == nil)
suite.check("and the game is asked to load it", fake.loadAsked[2840] == 1)
suite.check("its icon is known before it loads", ns.ItemIcon(2840) == 133217)

-- A list waiting on a name is drawn once for a burst of loads.
local draws = 0
ns.OnItemLoaded("test", function() draws = draws + 1 end)
ns.WaitForItem("test", 2840)
ns.WaitForItem("test", 2770)
fake.LoadItem(2840)
fake.LoadItem(2770)
env.RunTimers(0.2)
suite.check("a burst of loads draws the list once", draws == 1, draws)
fake.LoadItem(2840)
env.RunTimers(0.2)
suite.check("a load it no longer waits on draws nothing", draws == 1, draws)

-- An item that keeps loading without a name can't keep a list drawing
-- itself over and over.
draws = 0
for _ = 1, 5 do
    ns.WaitForItem("test", 2589)
    env.Fire("GET_ITEM_INFO_RECEIVED", 2589, true)
    env.RunTimers(0.2)
end
suite.check("an item that never names itself stops drawing the list", draws <= 3, draws)

-- An item the game can't find draws nothing.
draws = 0
ns.WaitForItem("test", 4000)
env.Fire("GET_ITEM_INFO_RECEIVED", 4000, false)
env.RunTimers(0.2)
suite.check("an item the game can't find draws nothing", draws == 0, draws)

suite.done()
