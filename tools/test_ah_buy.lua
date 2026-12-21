-- The Buy tab: the search row, the categories, the Filter menu, Favorites
-- and the results list. Every query waits behind the gate; results that are
-- not ours never fill our list.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local suite = env.NewSuite("ah_buy")

local values = { [2840] = 400, [2770] = 200 }
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
    _G.BlackthornesTS_API = { version = 1, GetPrice = function(id) return values[id] end }
end })
local Search, Buy, Window = ns.AuctionSearch, ns.AuctionBuy, ns.AuctionWindow
local Sort, F = Enum.AuctionHouseSortOrder, Enum.AuctionHouseFilter

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Row(id, count, price, mine)
    return { itemKey = Key(id), totalQuantity = count, minPrice = price, containsOwnerItem = mine or false }
end
local function Click(button, mouse)
    button:GetScript("OnClick")(button, mouse or "LeftButton")
end
local function Results() return Buy.results end
local function RowWith(list, text)
    for _, row in ipairs(list.rows) do
        if row:IsShown() and row.cells and env.Plain(row.cells[list.columns[1].key]._text) == text then return row end
    end
    return nil
end
local function Names(list)
    local out = {}
    for i, row in ipairs(list.rows) do
        if row:IsShown() then out[#out + 1] = env.Plain(row.cells[list.columns[1].key]._text) end
    end
    return table.concat(out, ",")
end

-- The categories come from the game's own list; the token is left out.
local cats = Search:Categories()
suite.check("two categories, the token left out", #cats == 2, #cats)
suite.check("names from the game", cats[1].name == "Weapons" and cats[2].name == "Trade Goods")
suite.check("children kept", #cats[2].children == 2 and cats[2].children[1].name == "Metal & Stone")
suite.check("filters kept", cats[2].children[1].filters[1].subClassID == 7)

local groups = Search:FilterGroups()
suite.check("filter groups from the game", #groups == 2 and #groups[1].filters == 2 and #groups[2].filters == 6)
suite.check("filter names from the game", groups[1].filters[2].name == "Usable Only")
suite.check("group names from the game", groups[2].name == "Rarity")

-- Opening the auction house opens ours on Buy.
fake.favorites = {}
fake.Open()
suite.check("Buy is the first tab", Window.current == "buy")
local page = Window.pages.buy
suite.check("the Buy page shows", page and page:IsShown())
suite.check("no favorites, so nothing is asked for on open", fake.Count("SendBrowseQuery") == 0
    and fake.Count("SearchForFavorites") == 0)
suite.check("the search row", Buy.box and Buy.star and Buy.filterButton and Buy.searchButton)
suite.check("Search is the main button", Buy.searchButton.style == "main")
local heads = Results().headings
suite.check("the results headings", env.Plain(heads.name.text._text) == "Item"
    and env.Plain(heads.count.text._text) == "Available" and env.Plain(heads.price.text._text) == "Price"
    and env.Plain(heads.value.text._text) == "Value")
suite.check("no headings over an empty list", not Results().heading:IsShown())
suite.check("Price sorts first", Results().sortKey == "price" and not Results().sortReverse)

-- The category list: Favorites first, then the game's categories.
suite.check("categories listed", Names(Buy.cats) == "Favorites,Weapons,Trade Goods", Names(Buy.cats))

-- A search goes through the gate with the words and the sort.
env.Type(Buy.box, "copper")
Click(Buy.searchButton)
env.RunTimers(0.1)
local query = fake.Called("SendBrowseQuery")
suite.check("Search sends one browse query", fake.Count("SendBrowseQuery") == 1)
suite.check("with the words", query and query[1].searchString == "copper")
suite.check("sorted by price first", query[1].sorts[1].sortOrder == Sort.Price and query[1].sorts[1].reverseSort == false)
suite.check("no category, no class filter", #query[1].itemClassFilters == 0)
suite.check("the default filters", (function()
    local on = {}
    for _, f in ipairs(query[1].filters) do on[f] = true end
    return on[F.CommonQuality] and on[F.EpicQuality] and not on[F.UsableOnly]
end)())
suite.check("waiting says so", Results().empty:IsShown() and env.Plain(Results().empty._text) == "Searching")
suite.check("a gold line under Searching", Buy.glint:IsShown())

-- Two more before the gate is ready: the last replaces the one waiting.
env.Type(Buy.box, "linen")
Click(Buy.searchButton)
env.Type(Buy.box, "cloth")
Buy.box:GetScript("OnEnterPressed")(Buy.box)
env.RunTimers(0.1)
suite.check("the gate spaces them", fake.Count("SendBrowseQuery") == 1)
env.RunTimers(2.5)
suite.check("the waiting one was replaced", fake.Count("SendBrowseQuery") == 2, fake.Count("SendBrowseQuery"))
suite.check("Enter searches too, with the newest words", fake.Called("SendBrowseQuery")[1].searchString == "cloth")

-- Results come back.
fake.browse = { Row(2840, 3425, 349), Row(2770, 10467, 250, true), Row(2852, 224, 19000) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
suite.check("three results", #Results().data == 3, #Results().data)
local bar = RowWith(Results(), "Copper Bar")
suite.check("names from the game", bar ~= nil, Names(Results()))
suite.check("available counted", env.Plain(bar.cells.count._text) == "3,425", bar.cells.count._text)
suite.check("price in coins", env.CoinsText(bar) == "3s 49c", env.CoinsText(bar))
suite.check("an icon", bar.icon._texture == 133217, bar.icon._texture)
suite.check("value as a percent of Tradeskills' value", env.Plain(bar.cells.value._text) == "87%", bar.cells.value._text)
local good = { bar.cells.value:GetTextColor() }
suite.check("under 90 is green", good[2] > 0.8 and good[1] < 0.5)
local ore = RowWith(Results(), "Copper Ore")
suite.check("over 110 is red", env.Plain(ore.cells.value._text) == "125%" and ({ ore.cells.value:GetTextColor() })[1] > 0.9)
local pants = RowWith(Results(), "Copper Chain Pants")
suite.check("no value, no percent", env.Plain(pants.cells.value._text) == "")
suite.check("quality colours the name", ({ pants.cells.name:GetTextColor() })[1] < 0.5)
suite.check("the searching words go", not Results().empty:IsShown())
suite.check("and the gold line", not Buy.glint:IsShown())

-- Someone else's search does not fill our list.
C_AuctionHouse.SendBrowseQuery({ searchString = "scan", sorts = {}, filters = {}, itemClassFilters = {} })
fake.browse = { Row(2589, 50, 20) }
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
suite.check("results that are not ours are not shown", #Results().data == 3 and RowWith(Results(), "Copper Bar") ~= nil)
suite.check("ours says it lost the slot", not Search:IsOurs())

-- Asked again: ours again.
fake.browse = { Row(2840, 3425, 349), Row(2770, 10467, 250, true), Row(2852, 224, 19000) }
Click(Buy.searchButton)
env.RunTimers(2.5)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
suite.check("ours again", Search:IsOurs() and #Results().data == 3)

-- Price and Name sort on the server; Available and Value sort here.
local before = fake.Count("SendBrowseQuery")
Click(Results().headings.price)
env.RunTimers(2.5)
suite.check("Price again sorts high to low on the server", fake.Count("SendBrowseQuery") == before + 1
    and fake.Called("SendBrowseQuery")[1].sorts[1].reverseSort == true)
Click(Results().headings.name)
env.RunTimers(2.5)
suite.check("Item sorts by name on the server", fake.Called("SendBrowseQuery")[1].sorts[1].sortOrder == Sort.Name)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
before = fake.Count("SendBrowseQuery")
Click(Results().headings.count)
env.RunTimers(2.5)
suite.check("Available sorts here", fake.Count("SendBrowseQuery") == before)
suite.check("fewest first", Names(Results()) == "Copper Chain Pants,Copper Bar,Copper Ore", Names(Results()))
Click(Results().headings.value)
suite.check("Value sorts here, no value last", Names(Results()) == "Copper Bar,Copper Ore,Copper Chain Pants", Names(Results()))
Click(Results().headings.value)
suite.check("Value again flips, no value still last", Names(Results()) == "Copper Ore,Copper Bar,Copper Chain Pants", Names(Results()))

-- Paging: the end in view asks for more once, while the list is not full.
fake.browseFull = false
before = fake.Count("RequestMoreBrowseResults")
Click(Buy.searchButton)
env.RunTimers(2.5)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(2.5)
suite.check("more asked for once", fake.Count("RequestMoreBrowseResults") == before + 1, fake.Count("RequestMoreBrowseResults"))
Results():Refresh()
env.RunTimers(2.5)
suite.check("not twice for the same rows", fake.Count("RequestMoreBrowseResults") == before + 1)
fake.browse[#fake.browse + 1] = Row(2589, 80, 25)
fake.browseFull = true
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
env.RunTimers(2.5)
suite.check("added rows show", #Results().data == 4 and RowWith(Results(), "Linen Cloth") ~= nil)
suite.check("full, so no more asked for", fake.Count("RequestMoreBrowseResults") == before + 1)

-- A name not known yet shows once the game sends it, in one redraw.
fake.unknownNames[2589] = true
Click(Buy.searchButton)
env.RunTimers(2.5)
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
suite.check("a row with no name yet waits", RowWith(Results(), "Linen Cloth") == nil and #Results().data == 4)
local redraws = 0
local refresh = Results().Refresh
Results().Refresh = function(self, ...) redraws = redraws + 1; return refresh(self, ...) end
fake.unknownNames[2589] = nil
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 2589)
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 2589)
env.Fire("ITEM_KEY_ITEM_INFO_RECEIVED", 2589)
env.RunTimers(0.2)
Results().Refresh = refresh
suite.check("the name shows when it comes", RowWith(Results(), "Linen Cloth") ~= nil, Names(Results()))
suite.check("in one redraw", redraws == 1, redraws)

-- Categories: a click picks one, opens its children and searches in it.
Click(RowWith(Buy.cats, "Trade Goods"))
env.RunTimers(2.5)
suite.check("children open", Names(Buy.cats) == "Favorites,Weapons,Trade Goods,Metal & Stone,Cloth", Names(Buy.cats))
suite.check("the search keeps the class", fake.Called("SendBrowseQuery")[1].itemClassFilters[1].classID == 7)
Click(RowWith(Buy.cats, "Metal & Stone"))
env.RunTimers(2.5)
query = fake.Called("SendBrowseQuery")[1]
suite.check("a child narrows it", query.itemClassFilters[1].classID == 7 and query.itemClassFilters[1].subClassID == 7)
suite.check("the picked category is marked", RowWith(Buy.cats, "Metal & Stone").isPicked)
suite.check("the words stay", query.searchString == "cloth")
Click(RowWith(Buy.cats, "Metal & Stone"))
env.RunTimers(2.5)
suite.check("clicking the picked one again lets it go", fake.Called("SendBrowseQuery")[1].itemClassFilters[1].subClassID == nil)
suite.check("words in the box: no category shown in it", not Buy.hint:IsShown())
Buy.box:SetText("")
suite.check("an empty box shows the category picked, faint", Buy.hint:IsShown()
    and env.Plain(Buy.hint._text) == "Trade Goods")
env.Type(Buy.box, "cloth")
suite.check("typing hides it", not Buy.hint:IsShown())

-- Favorites: right-click a row, then the star searches them.
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local copperBar = RowWith(Results(), "Copper Bar")
Click(copperBar, "RightButton")
suite.check("right-click marks a favorite", fake.Called("SetFavoriteItem")[1] == 2840 and fake.Called("SetFavoriteItem")[2] == true)
env.Fire("AUCTION_HOUSE_FAVORITES_UPDATED")
env.RunTimers(0.1)
copperBar = RowWith(Results(), "Copper Bar")
suite.check("a favorite shows its star", copperBar.star and copperBar.star:IsShown())
Click(copperBar, "RightButton")
suite.check("again takes it off", fake.Called("SetFavoriteItem")[2] == false)
Click(copperBar, "RightButton")
before = fake.Count("SearchForFavorites")
Click(Buy.star)
env.RunTimers(2.5)
suite.check("the star searches favorites", fake.Count("SearchForFavorites") == before + 1)
Click(RowWith(Buy.cats, "Favorites"))
env.RunTimers(2.5)
suite.check("so does Favorites in the list", fake.Count("SearchForFavorites") == before + 2)
suite.check("Favorites is marked", RowWith(Buy.cats, "Favorites").isPicked)

-- A modified click hands the item to the game (a link in chat).
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
fake.modified = true
Click(RowWith(Results(), "Copper Bar"))
fake.modified = false
suite.check("a modified click links the item", fake.Count("HandleModifiedItemClick") == 1)

-- The Filter menu: the game's groups and names, with switches.
Click(Buy.filterButton)
local menu = Buy.menu
suite.check("Filter opens the menu", menu and menu:IsShown())
suite.check("the game's names", env.HasText(menu, "Usable Only:") and env.HasText(menu, "Uncommon:"))
suite.check("the game's group names", env.HasText(menu, "Rarity"))
suite.check("one switch each", #Buy.switches == 8, #Buy.switches)
local usable
for _, switch in ipairs(Buy.switches) do
    if switch.filter == F.UsableOnly then usable = switch end
end
suite.check("defaults from the game", usable and not usable:IsOn() and Buy.switches[4]:IsOn())
Click(usable)
env.Type(Buy.minLevel, "10")
env.Type(Buy.maxLevel, "20")
suite.check("a changed filter marks the button", Buy.filterButton.style == "picked")
Click(Buy.searchButton)
env.RunTimers(2.5)
query = fake.Called("SendBrowseQuery")[1]
local on = {}
for _, f in ipairs(query.filters) do on[f] = true end
suite.check("the switch reaches the search", on[F.UsableOnly])
suite.check("the level range too", query.minLevel == 10 and query.maxLevel == 20)
suite.check("Search closes the menu", not menu:IsShown())
Click(Buy.filterButton)
Click(Buy.resetButton)
suite.check("Reset puts the defaults back", not usable:IsOn() and Buy.minLevel:GetText() == "" and Buy.maxLevel:GetText() == "")
Click(Buy.filterButton)
suite.check("Filter again closes it", not menu:IsShown())
suite.check("defaults: the button is plain again", Buy.filterButton.style == "plain")

-- Enter in a Level Range box keeps the level and stops typing in the box.
-- The menu stays open and nothing searches until Search, so both ends and the
-- other filters can be set first (the owner's pick: closing the menu and
-- searching at once got in the way).
Click(Buy.filterButton)
suite.check("the menu is as solid as the window", menu.bodyAlpha >= 0.95, menu.bodyAlpha)
env.Type(Buy.minLevel, "20")
Buy.minLevel:SetFocus()
local sent = fake.Count("SendBrowseQuery")
Buy.minLevel:GetScript("OnEnterPressed")(Buy.minLevel)
env.RunTimers(2.5)
suite.check("Enter leaves the menu open", menu:IsShown())
suite.check("and stops typing in the box", not Buy.minLevel:HasFocus())
suite.check("the level is kept", Buy.minLevel:GetText() == "20" and Buy.filterButton.style == "picked")
suite.check("Enter doesn't search", fake.Count("SendBrowseQuery") == sent, fake.Count("SendBrowseQuery") - sent)
Click(Buy.searchButton)
env.RunTimers(2.5)
query = fake.Called("SendBrowseQuery")[1]
suite.check("Search searches with it", fake.Count("SendBrowseQuery") == sent + 1
    and query.minLevel == 20 and query.maxLevel == 0)
Click(Buy.filterButton)
suite.check("it is still there when the menu opens again", menu:IsShown() and Buy.minLevel:GetText() == "20")
Buy.minLevel:SetFocus()
Buy.minLevel:GetScript("OnTabPressed")(Buy.minLevel)
suite.check("Tab goes to the other box", Buy.maxLevel:HasFocus() and not Buy.minLevel:HasFocus())
Buy.maxLevel:ClearFocus()
Click(Buy.resetButton)
Click(Buy.filterButton)

-- Nothing found: the words in the middle of the whole width, no line,
-- no headings and no pane while nothing is picked.
env.Type(Buy.box, "mithril spurs")
Click(Buy.searchButton)
env.RunTimers(2.5)
fake.browse = {}
env.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
env.RunTimers(0.1)
local note = Results().empty
suite.check("Nothing found.", note:IsShown() and env.Plain(note._text) == "Nothing found.", note._text)
suite.check("no gold line under Nothing found.", not Buy.glint:IsShown())
suite.check("no headings over nothing", not Results().heading:IsShown())
suite.check("no pane while nothing is picked", not ns.AuctionBuyPane.pane:IsShown())
env.Layout()
local noteLeft, _, noteWidth = env.Rect(note)
local pageLeft, _, pageWidth = env.Rect(page)
suite.check("the words take the whole width", noteLeft + noteWidth > pageLeft + pageWidth * 0.95,
    (noteLeft + noteWidth) .. " vs " .. (pageLeft + pageWidth))

-- Without Tradeskills the Value column takes no room.
_G.BlackthornesTS, _G.BlackthornesTS_API = nil, nil
Buy:Redraw()
suite.check("no Tradeskills, no Value column", not Results().headings.value:IsShown())
_G.BlackthornesTS = { Prices = { WatchScans = function() return true end } }
_G.BlackthornesTS_API = { version = 1, GetPrice = function(id) return values[id] end }
Buy:Redraw()
suite.check("back with Tradeskills", Results().headings.value:IsShown())

-- An error in the tab brings back the game's window.
fake.Close()
suite.check("closing clears the results", #Search:Results() == 0)
fake.favorites = { [2840] = true }
fake.Open()
env.RunTimers(2.5)
suite.check("with favorites, opening shows them", fake.Count("SearchForFavorites") == before + 3, fake.Count("SearchForFavorites"))

suite.check("no Hide, Show or SetPoint on the game's window", #env.Calls(_G.AuctionHouseFrame, "Hide") == 0
    and #env.Calls(_G.AuctionHouseFrame, "Show") == 0 and #env.Calls(_G.AuctionHouseFrame, "SetPoint") == 0)

suite.done()
