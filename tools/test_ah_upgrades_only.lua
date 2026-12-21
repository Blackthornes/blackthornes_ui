-- Buy's Upgrades Only switch: shown in the Filter menu only while
-- Blackthornes Equipment can judge, it keeps the rows Equipment calls an
-- upgrade (its Compare:IsUpgrade, the green arrow's answer). It works on the
-- list at once, only on the player's own searches, asks a long list a few
-- dozen rows a frame, waits for items the game hasn't loaded, asks a random
-- suffix by its own link from Tradeskills, and asks for more of a search
-- it leaves short.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_upgrades_only")

local function Click(button, mouse)
    button:GetScript("OnClick")(button, mouse or "LeftButton")
end
local function Names(list)
    local out = {}
    for _, row in ipairs(list.rows) do
        if row:IsShown() then out[#out + 1] = env.Plain(row.cells[list.columns[1].key]._text) end
    end
    return table.concat(out, ",")
end
-- Runs only the timers due now, not the ones they start: one frame.
local function OneFrame()
    local due = {}
    for i = #env.timers, 1, -1 do
        if env.timers[i].at <= env.time then due[#due + 1] = table.remove(env.timers, i) end
    end
    for i = #due, 1, -1 do
        if not due[i].cancelled then due[i].fn() end
    end
end

--------------------------------------------------------------------------------
-- Without Equipment: the menu is as it was.
--------------------------------------------------------------------------------

do
    local ns = env.Load(nil, { before = function()
        fake.Install(env)
        _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    end })
    fake.favorites = {}
    fake.Open()
    local Buy = ns.AuctionBuy
    Click(Buy.filterButton)
    suite.check("no Equipment: no Upgrades Only", Buy.upgradesSwitch == nil and not env.HasText(Buy.menu, "Upgrades Only"))
    suite.check("no Equipment: the game's switches only", #Buy.switches == 8, #Buy.switches)
    suite.check("no Equipment: nothing to judge", not ns.BuyUpgrades:Shown())
end

--------------------------------------------------------------------------------
-- With Equipment.
--------------------------------------------------------------------------------

-- Items: 6001 to 6004 gear, 2840 a commodity, 6010 a ring with suffixes.
local UPGRADES = { [6001] = true, [6003] = true }
local asked = {}
local raises = false
local suffixLinks = {}
local function Equipment()
    return { Compare = {
        IsUpgrade = function(_, item)
            asked[#asked + 1] = item
            if raises then error("Equipment broke") end
            if type(item) == "string" then return item:find(":1:12731", 1, true) ~= nil end
            return UPGRADES[item] == true
        end,
    } }
end

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    fake.info[6001] = { name = "Moccasins of the White Hare", quality = 2, icon = 1, commodity = false, vendor = 50 }
    fake.info[6002] = { name = "Harbinger Boots", quality = 2, icon = 1, commodity = false, vendor = 50 }
    fake.info[6003] = { name = "Thunderbrow Ring", quality = 3, icon = 1, commodity = false, vendor = 50 }
    fake.info[6004] = { name = "Plains Ring", quality = 2, icon = 1, commodity = false, vendor = 50 }
    fake.info[6010] = { name = "Lupine Slippers", quality = 2, icon = 1, commodity = false, vendor = 50 }
    _G.BlackthornesTS = { Prices = {
        WatchScans = function() return true end,
        -- A plain function, as Tradeskills' Prices.SuffixLink is.
        SuffixLink = function(itemID, suffix) return suffixLinks[itemID .. ":" .. suffix] end,
    } }
    _G.BlackthornesEquipment = Equipment()
end })
local Search, Buy, Window, Upgrades = ns.AuctionSearch, ns.AuctionBuy, ns.AuctionWindow, ns.BuyUpgrades
local F = Enum.AuctionHouseFilter

local function Row(id, suffix)
    local key = C_AuctionHouse.MakeItemKey(id)
    key.itemSuffix = suffix or 0
    return { itemKey = key, totalQuantity = 3, minPrice = 1000 }
end
local function Answer(rows)
    fake.browse = rows
    env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    env.RunTimers(0.1)
end

fake.favorites = {}
fake.Open()
suite.check("Equipment can judge", Upgrades:Shown())

-- The menu: ours right under Usable Only, off, before Rarity.
Click(Buy.filterButton)
local menu = Buy.menu
local switch = Buy.upgradesSwitch
suite.check("the switch shows", switch ~= nil and switch:IsShown() and env.HasText(menu, "Upgrades Only:"))
suite.check("off at the start", not switch:IsOn() and not Buy.upgradesOnly)
local usable
for _, s in ipairs(Buy.switches) do
    if s.filter == F.UsableOnly then usable = s end
end
local function Top(frame) return select(2, frame:GetRect()) + select(4, frame:GetRect()) end
local _, rarityTop
for _, region in ipairs({ menu:GetRegions() }) do
    if region._text and env.Plain(region._text) == "Rarity" then rarityTop = Top(region) end
end
suite.check("right under Usable Only", usable and Top(switch) < Top(usable) and Top(usable) - Top(switch) < 40,
    usable and (Top(usable) - Top(switch)))
suite.check("above the Rarity heading", rarityTop and Top(switch) > rarityTop)
suite.check("the menu grew to hold it", select(2, switch:GetRect()) > select(2, menu:GetRect()))
suite.check("the game's switches are all still there", #Buy.switches == 8, #Buy.switches)
suite.check("plain button before", Buy.filterButton.style == "plain")
Click(Buy.filterButton)

-- A search: two upgrades, two not, a commodity.
env.Type(Buy.box, "boots")
Click(Buy.searchButton)
env.RunTimers(2.5)
Answer({ Row(6001), Row(6002), Row(6003), Row(6004), Row(2840) })
suite.check("everything shows with it off", #Buy.results.data == 5, #Buy.results.data)
suite.check("nothing asked of Equipment with it off", #asked == 0, #asked)

-- On: the list changes at once, with no new search.
local sent = fake.Count("SendBrowseQuery")
Click(Buy.filterButton)
Click(switch)
suite.check("the switch is on", switch:IsOn() and Buy.upgradesOnly)
suite.check("the Filter button shows a filter is on", Buy.filterButton.style == "picked")
env.RunTimers(0.1)
suite.check("only the upgrades", Names(Buy.results) == "Moccasins of the White Hare,Thunderbrow Ring", Names(Buy.results))
suite.check("no new search", fake.Count("SendBrowseQuery") == sent)
suite.check("a commodity is never asked about", (function()
    for _, item in ipairs(asked) do if item == 2840 then return false end end
    return true
end)())
suite.check("each gear row asked once", #asked == 4, #asked)

-- Drawn again (a sort, a name coming in): the kept answers, nothing asked.
Buy:Redraw()
env.RunTimers(0.1)
suite.check("answers are kept", #asked == 4, #asked)

-- Off again: everything back. Reset turns it off too.
Click(switch)
env.RunTimers(0.1)
suite.check("off: everything back", #Buy.results.data == 5, #Buy.results.data)
suite.check("off: the button is plain", Buy.filterButton.style == "plain", tostring(Buy.filterButton.style) .. " min=" .. tostring(Buy.minLevel:GetText()) .. " max=" .. tostring(Buy.maxLevel:GetText()) .. " up=" .. tostring(Buy.upgradesOnly))
Click(switch)
env.RunTimers(0.1)
Click(Buy.resetButton)
env.RunTimers(0.1)
suite.check("Reset turns it off", not switch:IsOn() and not Buy.upgradesOnly and #Buy.results.data == 5)
Click(Buy.filterButton)

-- A picked row that isn't an upgrade leaves the pane when it goes.
Click(Buy.filterButton)
for _, row in ipairs(Buy.results.data) do
    if row.itemID == 6002 then Buy:Pick(row) end
end
suite.check("Harbinger Boots picked", Buy.picked and Buy.picked.itemID == 6002)
Click(switch)
env.RunTimers(0.1)
suite.check("a picked row that went is let go", Buy.picked == nil)
Click(Buy.filterButton)

-- Gear put on: every answer is asked again.
UPGRADES[6003] = nil
local before = #asked
env.Fire("PLAYER_EQUIPMENT_CHANGED", 11, false)
env.RunTimers(1)
suite.check("new gear: asked again", #asked > before, #asked - before)
suite.check("new gear: the new answer shows", Names(Buy.results) == "Moccasins of the White Hare", Names(Buy.results))
UPGRADES[6003] = true

--------------------------------------------------------------------------------
-- An item the game hasn't loaded waits, then is asked.
--------------------------------------------------------------------------------

Upgrades:Forget()
asked = {}
fake.unloaded[6003] = true
Buy:Search()
env.RunTimers(2.5)
Answer({ Row(6001), Row(6003) })
suite.check("not loaded: left out for now", Names(Buy.results) == "Moccasins of the White Hare", Names(Buy.results))
suite.check("not loaded: not asked of Equipment", #asked == 1, #asked)
env.RunTimers(1)
suite.check("not loaded: not asked over and over", #asked == 1, #asked)
fake.LoadItem(6003)
env.RunTimers(0.5)
suite.check("loaded: asked and shown", Names(Buy.results) == "Moccasins of the White Hare,Thunderbrow Ring", Names(Buy.results))

--------------------------------------------------------------------------------
-- A random suffix: asked by its own link, from Tradeskills.
--------------------------------------------------------------------------------

asked = {}
Buy:Search()
env.RunTimers(2.5)
Answer({ Row(6010, 14327), Row(6001) })
suite.check("an unseen suffix stays out", Names(Buy.results) == "Moccasins of the White Hare", Names(Buy.results))
suite.check("and is never asked by its bare ID", (function()
    for _, item in ipairs(asked) do if item == 6010 then return false end end
    return true
end)())
-- A search shows Tradeskills the suffix: asked by its link.
suffixLinks["6010:14327"] = "item:6010::::::::::::1:12731"
env.Fire("ITEM_SEARCH_RESULTS_UPDATED", C_AuctionHouse.MakeItemKey(6010))
env.RunTimers(1)
suite.check("a seen suffix is asked by its link", asked[#asked] == "item:6010::::::::::::1:12731", tostring(asked[#asked]))
suite.check("and shows when it is an upgrade", Names(Buy.results) == "Lupine Slippers,Moccasins of the White Hare"
    or Names(Buy.results) == "Moccasins of the White Hare,Lupine Slippers", Names(Buy.results))

--------------------------------------------------------------------------------
-- Only the player's own searches: Favorites and a list's search show all.
--------------------------------------------------------------------------------

fake.favorites = { [6002] = true }
Buy:SearchFavorites()
env.RunTimers(2.5)
Answer({ Row(6002), Row(6004) })
suite.check("Favorites show everything", #Buy.results.data == 2, #Buy.results.data)
Buy:SearchItems({ 6002, 6004 })
env.RunTimers(2.5)
Answer({ Row(6002), Row(6004) })
suite.check("a list's search shows everything", #Buy.results.data == 2, #Buy.results.data)

--------------------------------------------------------------------------------
-- A long list is asked a few dozen rows a frame.
--------------------------------------------------------------------------------

Upgrades:Forget()
asked = {}
local many = {}
for i = 1, 100 do
    local id = 7000 + i
    fake.info[id] = { name = "Ring " .. i, quality = 2, icon = 1, commodity = false, vendor = 5 }
    UPGRADES[id] = i % 25 == 0
    many[i] = Row(id)
end
Buy:Search()
env.RunTimers(2.5)
fake.browse = many
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
suite.check("nothing asked in the event itself", #asked == 0, #asked)
suite.check("Searching while the answers come", env.Plain(Buy.results.empty._text) == "Searching"
    and Buy.results.empty:IsShown())
OneFrame()
suite.check("one frame asks a few dozen", #asked == Upgrades.PER_FRAME, #asked)
OneFrame()
suite.check("the next frame the next few dozen", #asked == 2 * Upgrades.PER_FRAME, #asked)
env.RunTimers(0.1)
suite.check("every row asked once", #asked == 100, #asked)
suite.check("the four upgrades show", #Buy.results.data == 4, #Buy.results.data)

--------------------------------------------------------------------------------
-- A short list asks for the rest of the search.
--------------------------------------------------------------------------------

fake.browseFull = false
local more = fake.Count("RequestMoreBrowseResults")
Buy:Redraw()
env.RunTimers(2.5)
suite.check("a short list asks for more", fake.Count("RequestMoreBrowseResults") == more + 1,
    fake.Count("RequestMoreBrowseResults") - more)
fake.browseFull = true

-- With it off, a short list waits for the scroll as before.
Click(Buy.filterButton)
Click(switch)
Click(Buy.filterButton)
env.RunTimers(0.1)
Buy:Search()
env.RunTimers(2.5)
fake.browseFull = false
Answer({ Row(6001), Row(6002) })
more = fake.Count("RequestMoreBrowseResults")
Buy:Redraw()
env.RunTimers(2.5)
suite.check("off: a redraw asks for nothing more", fake.Count("RequestMoreBrowseResults") == more, fake.Count("RequestMoreBrowseResults") - more)
fake.browseFull = true

--------------------------------------------------------------------------------
-- Equipment raising: the row stays out and nothing breaks.
--------------------------------------------------------------------------------

Click(Buy.filterButton)
Click(switch)
Click(Buy.filterButton)
Upgrades:Forget()
raises = true
Buy:Search()
env.RunTimers(2.5)
Answer({ Row(6001), Row(6002) })
env.RunTimers(0.5)
suite.check("Equipment raising: nothing shows, nothing breaks", #Buy.results.data == 0
    and env.Plain(Buy.results.empty._text) == "Nothing found.", env.Plain(Buy.results.empty._text or ""))
raises = false

-- The auction house closing forgets every answer.
fake.Close()
suite.check("closing forgets the answers", Upgrades:Answer({ itemID = 6001, itemKey = C_AuctionHouse.MakeItemKey(6001),
    equipment = true, commodity = false }) == nil)

suite.done()
