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
    { auctionID = 21, itemKey = Key(2840), status = 0, quantity = 20, timeLeft = 2, buyoutAmount = 7000 },
    { auctionID = 22, itemKey = Key(2852), status = 1, quantity = 1, timeLeft = 3, buyoutAmount = 19000 },
    { auctionID = 23, itemKey = Key(2770), status = 0, quantity = 5, timeLeft = 1, buyoutAmount = 1500 },
}
tsfake.auctionRows = {
    { auctionID = 23, mine = true, itemID = 2770, quantity = 5, unit = 300, state = "undercut", rival = 290, gap = 10 },
    { auctionID = 21, mine = true, itemID = 2840, quantity = 20, unit = 350, state = "cheapest" },
    { alt = true, who = "Alt-1", itemID = 2852, quantity = 2, unit = 9000, state = "unknown" },
}

fake.Open()
Window:SelectTab("auctions")
env.RunTimers(2.5)
env.Fire("OWNED_AUCTIONS_UPDATED")
env.RunTimers(0.2)
local tab = OwnUI.tabs.auctions
local list = tab.list
suite.check("our auctions plus the other character's", #list.data == 4, #list.data)
suite.check("sold first, then undercut, then cheapest, then the alt",
    list.data[1].auctionID == 22 and list.data[2].auctionID == 23 and list.data[3].auctionID == 21 and list.data[4].alt)
suite.check("undercut says how much under", Text(list.rows[2].cells.mark):find("under", 1, true) ~= nil)
suite.check("in red", list.rows[2].cells.mark._textColor[1] > 0.9)
suite.check("Tradeskills' line under the name", Text(list.rows[2].detail) == "5 @ 300  cheapest 290  10 under")
suite.check("Cheapest marked", Text(list.rows[3].cells.mark) == "Cheapest")
suite.check("the alt's row says to log in", Text(list.rows[4].cells.mark) == "Log in to cancel"
    and Text(list.rows[4].detail):find("Alt-1", 1, true) ~= nil)
Click(list.rows[4])
suite.check("the alt's row can't be picked", tab.picked == nil)

suite.check("Cancel Next counts the undercut ones", Text(tab.cancelNext.label) == "Cancel next (1)"
    and tab.cancelNext:IsEnabled())
Click(tab.cancelNext)
suite.check("Cancel Next cancels through Tradeskills", tsfake.Called("CancelNext") ~= nil)
Click(tab.checkPlaces)
suite.check("Check Places through Tradeskills", tsfake.Called("CheckPlaces") ~= nil)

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
