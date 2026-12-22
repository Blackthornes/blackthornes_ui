-- Tradeskills' view of your auctions on our Auctions tab: undercut first
-- with how much under, Cheapest, your other characters' auctions, Cancel
-- Next and Check Places through Tradeskills; without it, as before.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_tsauctions")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.UnitGUID = function(unit) return unit == "player" and "Player-1-0001" or nil end
    _G.BlackthornesTS = tsfake.New()
end })
local OwnUI, Window = ns.AuctionOwnTabs, ns.AuctionWindow

local function Key(id) return C_AuctionHouse.MakeItemKey(id) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Text(fs) return env.Plain(fs._text) end

fake.owned = {
    { auctionID = 21, itemKey = Key(2840), status = 0, quantity = 20, timeLeft = 2, buyoutAmount = 350 },
    { auctionID = 22, itemKey = Key(2852), status = 1, quantity = 1, timeLeft = 3, buyoutAmount = 19000 },
    { auctionID = 23, itemKey = Key(2770), status = 0, quantity = 5, timeLeft = 1, buyoutAmount = 300 },
    { auctionID = 24, itemKey = Key(2852), status = 0, quantity = 1, timeLeft = 1, buyoutAmount = 8800 },
}
tsfake.auctionRows = {
    { auctionID = 23, mine = true, itemID = 2770, quantity = 5, unit = 300, state = "undercut", rival = 290, gap = 10, left = 25300 },
    { auctionID = 21, mine = true, itemID = 2840, quantity = 20, unit = 350, state = "cheapest" },
    { auctionID = 24, mine = true, itemID = 2852, quantity = 1, unit = 8800, state = "unknown" },
    { alt = true, who = "Player-1-0002", itemID = 2852, quantity = 2, unit = 9000, state = "unknown" },
}
tsfake.names = { ["Player-1-0002"] = "Brannoc Stormfallow" }
tsfake.scanAge = { [2852] = 7300 }

fake.Open()
Window:SelectTab("auctions")
env.RunTimers(2.5)
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
local tab = OwnUI.tabs.auctions
local list = tab.list
suite.check("our auctions plus the other character's", #list.data == 5, #list.data)
suite.check("sold first, then undercut, then cheapest, then the unknown, then the alt",
    list.data[1].auctionID == 22 and list.data[2].auctionID == 23 and list.data[3].auctionID == 21 and list.data[4].auctionID == 24 and list.data[5].alt)
suite.check("undercut says how much under", Text(list.rows[2].cells.mark):find("under", 1, true) ~= nil)
suite.check("in red", list.rows[2].cells.mark._textColor[1] > 0.9)
suite.check("the price each under the name of a stack", Text(list.rows[2].detail) == "3s 0c each", Text(list.rows[2].detail))
suite.check("the hours left, from Tradeskills", Text(list.rows[2].cells.time) == "7h")
suite.check("no scan can judge it: how old the last one is", Text(list.rows[4].detail) == "Scanned 2h ago")
suite.check("a sold one has no second line", Text(list.rows[1].detail) == "")
suite.check("Cheapest marked", Text(list.rows[3].cells.mark) == "Cheapest")
suite.check("the alt's row says to log in", Text(list.rows[5].cells.mark) == "Log in to cancel")
suite.check("and names the character in full, then the price each",
    Text(list.rows[5].detail):find("^Brannoc Stormfallow   90s 0c each") ~= nil, Text(list.rows[5].detail))
-- The line under an alt's name says what its right end has no room for.
local alt = tsfake.auctionRows[4]
suite.check("an alt's with no fresh scan says how old the last one is",
    Text(list.rows[5].detail):find("Scanned 2h ago$") ~= nil, Text(list.rows[5].detail))
alt.state, alt.gap = "undercut", 1000
OwnUI:Draw("auctions")
suite.check("an alt's auction that is undercut says by how much",
    Text(list.rows[5].detail) == "Brannoc Stormfallow   90s 0c each   10s 0c under", Text(list.rows[5].detail))
alt.state, alt.gap = "cheapest", nil
OwnUI:Draw("auctions")
suite.check("a cheapest one does not", Text(list.rows[5].detail) == "Brannoc Stormfallow   90s 0c each", Text(list.rows[5].detail))
-- A long name and a big price: the price each goes, never the name.
tsfake.names["Player-1-0002"] = "Maximiliana Stormfallowmere"
-- The game gives words that wrap no more than the room they have.
local detail = list.rows[5].detail
local room = detail:GetWidth()
detail.GetStringWidth = function(self) return math.min(self:GetUnboundedStringWidth(), room) end
alt.state, alt.gap, alt.unit = "undercut", 129999, 1239999
OwnUI:Draw("auctions")
suite.check("with no room for it all, whose it is and how far under stay",
    Text(list.rows[5].detail) == "Maximiliana Stormfallowmere   12g 99s 99c under", Text(list.rows[5].detail))
suite.check("on one line", detail:GetUnboundedStringWidth() <= room)
alt.state = "unknown"
OwnUI:Draw("auctions")
suite.check("not undercut: the price each stays before the last scan", Text(list.rows[5].detail)
    == "Maximiliana Stormfallowmere   123g 99s 99c each", Text(list.rows[5].detail))
detail.GetStringWidth = nil
tsfake.names["Player-1-0002"], alt.unit = "Brannoc Stormfallow", 9000
alt.state = "unknown"
-- The last minute of an auction.
tsfake.auctionRows[1].left = 40
OwnUI:Draw("auctions")
suite.check("under a minute left reads 1m, never just now", Text(list.rows[2].cells.time) == "1m", Text(list.rows[2].cells.time))
tsfake.auctionRows[1].left = 25300
OwnUI:Draw("auctions")
suite.check("it opens on the one undercut the most", tab.picked == 23 and list.rows[2].isPicked)
Click(list.rows[5])
suite.check("the alt's row can't be picked", tab.picked == 23)

suite.check("Cancel Next counts the undercut ones", Text(tab.cancelNext.label) == "Cancel Next (1)"
    and tab.cancelNext:IsEnabled())
Click(tab.cancelNext)
suite.check("Cancel Next cancels through Tradeskills", tsfake.Called("CancelNext") ~= nil)
Click(tab.checkPlaces)
suite.check("Check Places through Tradeskills", tsfake.Called("CheckPlaces") ~= nil)
-- What it found shows on each row it could place.
tsfake.auctionRows[2].ahead = 0
OwnUI:Draw("auctions")
suite.check("first in line says so", Text(list.rows[3].detail) == "3s 50c each   First in line", Text(list.rows[3].detail))
tsfake.auctionRows[2].ahead, tsfake.auctionRows[2].more = nil, 40
OwnUI:Draw("auctions")
suite.check("so do others at your price", Text(list.rows[3].detail) == "3s 50c each   40 more at your price")

-- Our own Cancel still works on a picked row, in two clicks.
Click(list.rows[3])
suite.check("a row of ours can be picked", tab.picked == 21)
Click(tab.cancel)
suite.check("first click arms", Text(tab.cancel.label) == "Confirm")

-- Nothing undercut: Cancel Next waits.
tsfake.auctionRows[1].state = "cheapest"
OwnUI:Draw("auctions")
suite.check("no undercut: Cancel Next waits", Text(tab.cancelNext.label) == "Cancel Next" and not tab.cancelNext:IsEnabled())

suite.done()
