-- Buy's Upgrades Only while answers are still on their way: rows whose
-- names or items are still loading, or more of the search being asked for,
-- read Searching, never "Nothing found.", and the gold line under it shows
-- as for any search. An item the game never loads stops being asked after
-- a few tries, so the list doesn't draw itself over and over. An ask for
-- more the game loses twice settles, one replaced at the gate by a newer
-- one doesn't count as lost, and rows that never hear from the game are
-- waited for a few seconds, never for good.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_upgrades_waiting")

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end
local function Names(list)
    local out = {}
    for _, row in ipairs(list.rows) do
        if row:IsShown() then out[#out + 1] = env.Plain(row.cells[list.columns[1].key]._text) end
    end
    return table.concat(out, ",")
end

local UPGRADES = { [6001] = true }
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    fake.info[6001] = { name = "Moccasins of the White Hare", quality = 2, icon = 1, commodity = false, vendor = 50 }
    fake.info[6002] = { name = "Harbinger Boots", quality = 2, icon = 1, commodity = false, vendor = 50 }
    fake.info[6003] = { name = "Plains Ring", quality = 2, icon = 1, commodity = false, vendor = 50 }
    _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    _G.BlackthornesEquipment = { Compare = { IsUpgrade = function(_, item) return UPGRADES[item] == true end } }
end })
local Buy, Search = ns.AuctionBuy, ns.AuctionSearch

local function Row(id) return { itemKey = C_AuctionHouse.MakeItemKey(id), totalQuantity = 3, minPrice = 1000 } end
local function Note() return Buy.results.empty:IsShown() and env.Plain(Buy.results.empty._text or "") or "" end
local function SearchFor(rows, full)
    Buy:Search()
    env.RunTimers(2.5)
    fake.browseFull = full ~= false
    fake.browse = rows
    env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
end

fake.favorites = {}
fake.Open()
Click(Buy.filterButton)
Click(Buy.upgradesSwitch)
Click(Buy.filterButton)
suite.check("Upgrades Only is on", Buy.upgradesOnly == true)

--------------------------------------------------------------------------------
-- Names still on their way (the first search of a visit).
--------------------------------------------------------------------------------

fake.unknownNames[6001], fake.unknownNames[6002] = true, true
SearchFor({ Row(6001), Row(6002) })
env.RunTimers(0.2)
suite.check("names coming: Searching, not Nothing found.", Note() == "Searching", Note())
suite.check("names coming: the gold line shows under it", Buy.glint:IsShown())
fake.unknownNames = {}
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 6001)
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 6002)
env.RunTimers(0.5)
suite.check("names in: the upgrade shows", Names(Buy.results) == "Moccasins of the White Hare", Names(Buy.results))
suite.check("names in: no note, no gold line", Note() == "" and not Buy.glint:IsShown())

--------------------------------------------------------------------------------
-- A page with no upgrades while the rest of the search is asked for.
--------------------------------------------------------------------------------

SearchFor({ Row(6002) }, false)
env.RunTimers(0.5)
suite.check("more asked for", Search.askingMore == true)
suite.check("more on its way: Searching, not Nothing found.", Note() == "Searching", Note())
suite.check("more on its way: the gold line shows", Buy.glint:IsShown())
fake.browseFull = true
fake.browse = { Row(6002), Row(6003) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
env.RunTimers(0.5)
suite.check("the whole house had none: Nothing found.", Note() == "Nothing found.", Note())
suite.check("Nothing found. has no gold line", not Buy.glint:IsShown())

-- An ask for more the game never answers: asked once more, then Nothing
-- found., and nothing asks again by itself.
local function Wait(seconds) for _ = 1, seconds * 2 do env.RunTimers(0.5) end end
local asks = fake.Count("RequestMoreBrowseResults")
SearchFor({ Row(6002) }, false)
Wait(2)
suite.check("lost: more asked for", fake.Count("RequestMoreBrowseResults") == asks + 1,
    fake.Count("RequestMoreBrowseResults") - asks)
suite.check("lost: more on its way reads Searching", Note() == "Searching" and Search.askingMore == true, Note())
Wait(6)
suite.check("lost: asked once more", fake.Count("RequestMoreBrowseResults") == asks + 2,
    fake.Count("RequestMoreBrowseResults") - asks)
Wait(7)
suite.check("lost twice: Nothing found.", Note() == "Nothing found.", Note())
suite.check("lost twice: no gold line", not Buy.glint:IsShown())
Wait(20)
Buy:Redraw()
Wait(1)
suite.check("lost twice: never asked a third time by itself", fake.Count("RequestMoreBrowseResults") == asks + 2,
    fake.Count("RequestMoreBrowseResults") - asks)
-- A new search asks for more again.
SearchFor({ Row(6002) }, false)
Wait(2)
suite.check("a new search asks for more again", fake.Count("RequestMoreBrowseResults") == asks + 3,
    fake.Count("RequestMoreBrowseResults") - asks)
fake.browseFull = true
fake.browse = { Row(6002) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
env.RunTimers(0.5)

--------------------------------------------------------------------------------
-- An item the game never loads: asked a few times, then left out.
--------------------------------------------------------------------------------

for _, success in ipairs({ false, true }) do
    local label = success and "loads with no name" or "the game can't find it"
    -- The game answers each ask to load a moment later, but never loads it.
    local request = C_Item.RequestLoadItemDataByID
    C_Item.RequestLoadItemDataByID = function(item)
        request(item)
        local id = tonumber(item)
        C_Timer.After(0.05, function() env.Fire("GET_ITEM_INFO_RECEIVED", id, success) end)
    end
    fake.unloaded[6003] = true
    ns.BuyUpgrades:Forget()
    SearchFor({ Row(6003) })
    fake.loadAsked[6003] = 0
    local redraws, redraw = 0, Buy.Redraw
    Buy.Redraw = function(...) redraws = redraws + 1 return redraw(...) end
    for _ = 1, 100 do env.RunTimers(0.1) end
    Buy.Redraw = redraw
    C_Item.RequestLoadItemDataByID = request
    suite.check(label .. ": asked only a few times", fake.loadAsked[6003] <= 4, fake.loadAsked[6003])
    suite.check(label .. ": the list stops drawing itself", redraws <= 5, redraws)
    suite.check(label .. ": it ends with Nothing found.", Note() == "Nothing found.", Note())
    fake.unloaded[6003] = nil
end

-- Gear put on: an item left out that way is asked again.
fake.unloaded[6003] = true
env.Fire("PLAYER_EQUIPMENT_CHANGED", 11, false)
env.RunTimers(1)
UPGRADES[6003] = true
fake.LoadItem(6003)
env.RunTimers(1)
suite.check("asked again after new gear, once it loads", Names(Buy.results) == "Plains Ring", Names(Buy.results))

-- Many suffixes of one item the game hasn't loaded yet all wait for that
-- one load: none is left out early.
fake.info[6004] = { name = "Lupine Slippers", quality = 2, icon = 1, commodity = false, vendor = 50 }
fake.unloaded[6004] = true
local function Suffix(id, suffix)
    local row = Row(id)
    row.itemKey.itemSuffix = suffix
    return row
end
local suffixes = { Suffix(6004, 14327), Suffix(6004, 14328), Suffix(6004, 14329), Suffix(6004, 14330), Suffix(6004, 14331) }
SearchFor(suffixes)
env.RunTimers(0.5)
suite.check("many suffixes of one item: all still wait for it", (function()
    for _, row in ipairs(Search:Results()) do
        if ns.BuyUpgrades:Answer(row) ~= nil then return false end
    end
    return #Search:Results() == 5
end)())
suite.check("many suffixes of one item: Searching", Note() == "Searching", Note())
fake.unloaded[6004] = nil

--------------------------------------------------------------------------------
-- An ask for more replaced at the gate by a newer one isn't counted as lost.
--------------------------------------------------------------------------------

fake.info[6006] = { name = "Harbinger Gloves", quality = 2, icon = 1, commodity = false, vendor = 50 }
fake.info[6007] = { name = "Harbinger Belt", quality = 2, icon = 1, commodity = false, vendor = 50 }
local gate = ns.Gate()
asks = fake.Count("RequestMoreBrowseResults")
SearchFor({ Row(6006) }, false)
Wait(2)
suite.check("replaced: the first ask for more went", fake.Count("RequestMoreBrowseResults") == asks + 1,
    fake.Count("RequestMoreBrowseResults") - asks)
-- No answer: it is asked once more, and that ask waits at the gate.
gate:Yield(30)
Wait(7)
-- The first ask's answer comes late: no upgrade, and still more to come.
fake.browse = { Row(6006), Row(6007) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
env.RunTimers(0.5)
suite.check("replaced: still asking for more", Search.askingMore == true and not Search.moreLost)
suite.check("replaced: still Searching", Note() == "Searching", Note())
gate.standDownUntil = 0
Wait(2)
suite.check("replaced: only the newest ask went", fake.Count("RequestMoreBrowseResults") == asks + 2,
    fake.Count("RequestMoreBrowseResults") - asks)
fake.browseFull = true
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
env.RunTimers(0.5)
suite.check("replaced: then Nothing found.", Note() == "Nothing found.", Note())

--------------------------------------------------------------------------------
-- A name or an item that never comes: Searching a few seconds, then
-- Nothing found.; a name that comes late still shows its row.
--------------------------------------------------------------------------------

fake.info[6008] = { name = "Harbinger Cloak", quality = 2, icon = 1, commodity = false, vendor = 50 }
fake.info[6009] = { name = "Harbinger Bracers", quality = 2, icon = 1, commodity = false, vendor = 50 }
ns.BuyUpgrades:Forget()
fake.unloaded[6009] = true          -- the game never says it loaded
fake.unknownNames[6008] = true      -- its name never comes
UPGRADES[6008] = true
SearchFor({ Row(6009), Row(6008) })
env.RunTimers(0.5)
suite.check("never comes: Searching at first", Note() == "Searching", Note())
suite.check("never comes: the item is still waited for", ns.BuyUpgrades:Answer(Search:Results()[1]) == nil)
Wait(Buy.JUDGE_WAIT + 1)
suite.check("never comes: Nothing found. after a few seconds", Note() == "Nothing found.", Note())
suite.check("never comes: no gold line then", not Buy.glint:IsShown())
fake.unknownNames = {}
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 6008)
env.RunTimers(0.5)
suite.check("a name that comes late still shows its upgrade", Names(Buy.results) == "Harbinger Cloak", Names(Buy.results))
fake.unloaded[6009] = nil

-- Only an item that never loads, and no other row: the same.
ns.BuyUpgrades:Forget()
fake.unloaded[6009] = true
SearchFor({ Row(6009) })
env.RunTimers(0.5)
suite.check("never loads, alone: Searching at first", Note() == "Searching", Note())
Wait(Buy.JUDGE_WAIT + 1)
suite.check("never loads, alone: Nothing found. after a few seconds", Note() == "Nothing found.", Note())
fake.unloaded[6009] = nil

--------------------------------------------------------------------------------
-- Someone else's search takes the game's answers while our ask for more
-- waits at the gate: the list stops reading Searching.
--------------------------------------------------------------------------------

SearchFor({ Row(6006) }, false)
gate:Yield(30)
Wait(1)
suite.check("taken: more waits at the gate", Search.askingMore == true and Note() == "Searching", Note())
C_AuctionHouse.SendBrowseQuery({ searchString = "linen", sorts = {}, filters = {} })
gate.standDownUntil = 0
Wait(2)
suite.check("taken: Searching ends", Note() == "Nothing found." and not Search.askingMore, Note())
suite.check("taken: no gold line", not Buy.glint:IsShown())
fake.browseFull = true

--------------------------------------------------------------------------------
-- Rows on screen and more the game never sends: asked twice, never again
-- (the list's end would ask on every redraw), with Upgrades Only on or off.
--------------------------------------------------------------------------------

for _, on in ipairs({ true, false }) do
    if Buy.upgradesOnly ~= on then
        Click(Buy.filterButton)
        Click(Buy.upgradesSwitch)
        Click(Buy.filterButton)
    end
    local label = on and "on" or "off"
    asks = fake.Count("RequestMoreBrowseResults")
    SearchFor({ Row(6001), Row(6002) }, false)
    Wait(120)
    suite.check(label .. ", rows shown: a lost ask for more is asked twice, never again",
        fake.Count("RequestMoreBrowseResults") - asks == 2, fake.Count("RequestMoreBrowseResults") - asks)
    suite.check(label .. ", rows shown: the rows stay", #Buy.results.data > 0, #Buy.results.data)
    fake.browseFull = true
end

suite.done()
