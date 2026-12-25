-- The mouse wheel in our auction house, with Tradeskills' "Mouse Wheel" on:
-- it does the job of our tab showing (Sell lists the next stack through
-- Tradeskills' own wheel, Auctions cancels the next undercut one, Snipe
-- buys on wheel up), and on every other tab it stays the player's. A list
-- lets the turn through while the wheel has a job.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_wheel")

-- The game's override bindings: one owner and button per key.
local bindings = {}
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
    _G.SetOverrideBindingClick = function(owner, _, key, button)
        if env.inCombat then error("blocked in a fight") end
        bindings[key] = { owner = owner, button = button }
    end
    _G.ClearOverrideBindings = function(owner)
        if env.inCombat then error("blocked in a fight") end
        for key, b in pairs(bindings) do if b.owner == owner then bindings[key] = nil end end
    end
    _G.GetBindingAction = function(key)
        local b = bindings[key]
        return b and ("CLICK " .. b.button .. ":LeftButton") or ""
    end
end })
local Window = ns.AuctionWindow
local ts = _G.BlackthornesTS
local config = tsfake.config

-- The game's own window and the drawer sit under ours, faded. Each holds a
-- list that takes the wheel, as the game's lists do: one under our Ready to
-- Sell, one under our Post button.
local gameList = env.New("Frame", _G.AuctionHouseFrame)
gameList._rect = { 200, 320, 600, 500 }
gameList:EnableMouseWheel(true)
local drawer = env.New("Frame", UIParent, "BlackthornesTSPostPanel")
drawer._rect = { 1300, 300, 400, 540 }
drawer:EnableMouse(true)
drawer:SetAlpha(1)
_G.BlackthornesTSPostPanel = drawer
local drawerList = env.New("Frame", drawer)
drawerList._rect = { 1300, 300, 400, 540 }
drawerList:EnableMouseWheel(true)

-- Tradeskills' own wheel, as it holds the wheel: while its drawer shows on a
-- view with a job (Sell lists, Auctions cancels) and "Mouse Wheel" is on.
local tsOwner = {}
ts.AuctionWheel = { GAP = 0.35, JOBS = { sell = "list", auctions = "cancel" } }
local function TSUpdate()
    local job = ts.AuctionWheel.JOBS[ts.PostPanel.view or "sell"]
    if config.mouseWheelListing == true and job then
        bindings.MOUSEWHEELUP = { owner = tsOwner, button = "BlackthornesTSWheelList" }
        bindings.MOUSEWHEELDOWN = { owner = tsOwner, button = "BlackthornesTSWheelCancel" }
        ts.AuctionWheel.bound = true
        -- Its lists let the turn through while it holds the wheel.
        drawerList:EnableMouseWheel(false)
    else
        for key, b in pairs(bindings) do if b.owner == tsOwner then bindings[key] = nil end end
        ts.AuctionWheel.bound = false
        -- Letting go, it turns its lists' wheel back on.
        drawerList:EnableMouseWheel(true)
    end
end
-- Its two buttons and its turn, as Tradeskills has them: either button
-- calls AuctionWheel:Turn, which does the drawer view's job.
function ts.AuctionWheel:Turn(up)
    local job = self.JOBS[ts.PostPanel.view or "sell"]
    if job == "list" then
        ts.PostPanel:ListNext()
        return true
    end
    return false
end
function ts.AuctionWheel:List() return self:Turn(true) end
function ts.AuctionWheel:Cancel() return self:Turn(false) end
for name, method in pairs({ BlackthornesTSWheelList = "List", BlackthornesTSWheelCancel = "Cancel" }) do
    local button = env.New("Button", UIParent, name)
    _G[name] = button
    button:SetScript("OnClick", function(_, _, down)
        if down == false then return end
        ts.AuctionWheel[method](ts.AuctionWheel)
    end)
end
local setView = ts.PostPanel.SetView
function ts.PostPanel:SetView(view) setView(self, view) TSUpdate() end

-- A turn of the wheel: the button bound to it gets a click, pressed then let go.
local function Turn(key)
    local b = bindings[key]
    if not b then return nil end
    local button = _G[b.button]
    if not button then return b.button end
    button:GetScript("OnClick")(button, "LeftButton", true)
    button:GetScript("OnClick")(button, "LeftButton", false)
    return b.button
end
local function Ours(key) return bindings[key] and bindings[key].owner ~= tsOwner end

local function Inside(frame, x, y)
    local left, bottom, width, height = env.Rect(frame)
    return left ~= nil and x >= left and x <= left + width and y >= bottom and y <= bottom + height
end

-- The frame a turn over (x, y) goes to: one shown that takes the wheel.
-- None means the turn reaches the binding.
local function WheelTaker(x, y)
    for _, frame in ipairs(env.Descendants(UIParent)) do
        if type(frame.IsMouseWheelEnabled) == "function" and frame:IsMouseWheelEnabled()
                and frame:IsVisible() and Inside(frame, x, y) then
            return frame
        end
    end
    return nil
end
local function Middle(frame)
    local left, bottom, width, height = env.Rect(frame)
    return left + width / 2, bottom + height / 2
end

local function Passes(list)
    if list.body:IsMouseWheelEnabled() then return false end
    for _, row in ipairs(list.rows) do if row:IsMouseWheelEnabled() then return false end end
    return true
end
local function Keeps(list)
    if not list.body:IsMouseWheelEnabled() then return false end
    for _, row in ipairs(list.rows) do if not row:IsMouseWheelEnabled() then return false end end
    return true
end

--------------------------------------------------------------------------------
-- Mouse Wheel off: the wheel is the player's on every tab
--------------------------------------------------------------------------------

ts.PostPanel.view = "sell"
config.mouseWheelListing = false
fake.Open()
env.RunTimers(0.5)
suite.check("ours opens on Buy", Window.current == "buy")
suite.check("on Buy the drawer stands on a view with no job", ts.PostPanel.view == "buy", ts.PostPanel.view)
suite.check("Mouse Wheel off: nothing holds the wheel", next(bindings) == nil)
Window:SelectTab("auctions")
suite.check("Mouse Wheel off: nothing holds it on Auctions either", next(bindings) == nil)
local ownList = ns.AuctionOwnTabs.tabs.auctions.list
suite.check("Mouse Wheel off: the Auctions list scrolls", Keeps(ownList))

--------------------------------------------------------------------------------
-- Mouse Wheel on
--------------------------------------------------------------------------------

ts.Config:Set("mouseWheelListing", true)
env.RunTimers(0.2)
suite.check("on Auctions both turns are ours", Ours("MOUSEWHEELUP") and Ours("MOUSEWHEELDOWN"))
suite.check("the Auctions list lets the turn through", Passes(ownList))
tsfake.Clear()
Turn("MOUSEWHEELDOWN")
suite.check("a turn on Auctions cancels the next undercut one", tsfake.Count("CancelNext") == 1)
Turn("MOUSEWHEELUP")
suite.check("a flick cancels one, not several", tsfake.Count("CancelNext") == 1)
env.time = env.time + 0.5
Turn("MOUSEWHEELUP")
suite.check("the next notch after a moment cancels the next", tsfake.Count("CancelNext") == 2)

-- Buy: no job, and Tradeskills lets go too.
Window:SelectTab("buy")
env.RunTimers(0.2)
suite.check("on Buy nothing holds the wheel", next(bindings) == nil)
suite.check("on Buy the drawer has no job", ts.PostPanel.view == "buy")
suite.check("the Buy list scrolls", Keeps(ns.AuctionBuy.results))
tsfake.Clear()
suite.check("a turn on Buy lists nothing", Turn("MOUSEWHEELUP") == nil and tsfake.Count("ListNext") == 0)

-- Sell: Tradeskills' own wheel lists the next stack.
Window:SelectTab("sell")
env.RunTimers(0.2)
suite.check("on Sell the drawer is on Sell", ts.PostPanel.view == "sell")
suite.check("on Sell Tradeskills' own wheel holds it", bindings.MOUSEWHEELUP and bindings.MOUSEWHEELUP.owner == tsOwner)
suite.check("the Ready to Sell list lets the turn through", Passes(ns.AuctionReady.list))

-- A turn must reach the binding wherever the mouse rests on our Sell tab.
-- The faded game window and drawer still took the wheel (only their clicks
-- and mouse-over were off), so a turn over one of their lists scrolled a
-- list no one could see and nothing went up.
local rx, ry = env.Rect(ns.AuctionReady.list) + 280, 700
local px, py = Middle(ns.AuctionSell.postButton)
suite.check("the game's list lies under Ready to Sell", Inside(gameList, rx, ry) and Inside(ns.AuctionReady.list, rx, ry))
suite.check("the drawer's list lies under Post", Inside(drawerList, px, py))
local taker = WheelTaker(rx, ry)
suite.check("over Ready to Sell, nothing out of sight takes the turn", taker == nil,
    taker == gameList and "the game's own list" or tostring(taker))
taker = WheelTaker(px, py)
suite.check("over Post, nothing out of sight takes the turn", taker == nil,
    taker == drawerList and "the drawer's list" or tostring(taker))

-- Sell with an item picked: a turn posts it, as Post does (the owner picked
-- it, 2026-12-11). Before, a turn did only List Next, so with Red Wolf Meat
-- picked and nothing left to list, each turn said "nothing in your bags
-- worth listing right now" and nothing went up.
local Selling = ns.AuctionSelling
fake.Bag(0, 1, 2840, 3)
ns.SellBags:Read()
tsfake.Clear()
fake.calls = {}
env.time = env.time + 1
Turn("MOUSEWHEELUP")
suite.check("nothing picked: a turn lists the next stack", tsfake.Count("ListNext") == 1 and fake.Count("PostCommodity") == 0)
Selling:Pick(ns.SellBags:ByItem(2840))
Selling:SetQuantity(1)
Selling:SetPrice(393, true)
suite.check("the picked item can go up", Selling:CanPost())
tsfake.Clear()
env.time = env.time + 1
Turn("MOUSEWHEELUP")
local post = fake.Called("PostCommodity")
suite.check("a turn posts the picked item", post ~= nil and post[3] == 1 and post[4] == 393,
    post and (tostring(post[3]) .. " at " .. tostring(post[4])) or "no post")
suite.check("and lists nothing else", tsfake.Count("ListNext") == 0)
Turn("MOUSEWHEELDOWN")
suite.check("a flick posts once", fake.Count("PostCommodity") == 1 and tsfake.Count("ListNext") == 0)
env.time = env.time + 0.5
Turn("MOUSEWHEELDOWN")
suite.check("while it is on its way, a turn waits", fake.Count("PostCommodity") == 1 and tsfake.Count("ListNext") == 0)
fake.bags[0][1].count = 2
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
env.RunTimers(0.5)
suite.check("gone up with some left: still picked", Selling.item ~= nil and Selling.item.itemID == 2840)
env.time = env.time + 0.5
Turn("MOUSEWHEELDOWN")
suite.check("either way the wheel turns, the next turn posts again", fake.Count("PostCommodity") == 2
    and tsfake.Count("ListNext") == 0)
-- The game never says it went up: after a while the wheel works again.
env.time = env.time + Selling.WAIT + 0.1
Turn("MOUSEWHEELUP")
suite.check("a listing that never says it went up holds the wheel a moment only", fake.Count("PostCommodity") == 3)
fake.bags[0][1] = nil
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 2)
env.RunTimers(0.5)
suite.check("all of it gone up: the form waits", Selling.item == nil)
env.time = env.time + 1
Turn("MOUSEWHEELUP")
suite.check("then a turn lists the next stack again", tsfake.Count("ListNext") == 1 and fake.Count("PostCommodity") == 3)

-- From Sell to Auctions: Tradeskills lets the wheel go and turns its lists'
-- wheel back on. Faded under ours, they must not take the turn that cancels.
Window:SelectTab("auctions")
env.RunTimers(0.2)
suite.check("on Auctions the turns are ours again", Ours("MOUSEWHEELUP") and Ours("MOUSEWHEELDOWN"))
taker = WheelTaker(px, py)
suite.check("over Auctions, the drawer's list takes no turn", taker == nil,
    taker == drawerList and "the drawer's list" or tostring(taker))

-- Bids and Lists: no job.
Window:SelectTab("bids")
env.RunTimers(0.2)
suite.check("on Bids nothing holds the wheel", next(bindings) == nil)
suite.check("the Ready to Sell list scrolls again", Keeps(ns.AuctionReady.list))
Window:SelectTab("lists")
env.RunTimers(0.2)
suite.check("on Lists nothing holds the wheel", next(bindings) == nil)

-- Snipe: wheel up buys, with Snipe's own wheel switch.
config.snipeWheel = false
Window:SelectTab("snipe")
env.RunTimers(0.2)
suite.check("Snipe's wheel switch off: nothing holds the wheel", next(bindings) == nil)
ts.Config:Set("snipeWheel", true)
env.RunTimers(0.2)
suite.check("on Snipe the wheel is ours", Ours("MOUSEWHEELUP"))
suite.check("the drawer's own Snipe list stands down", ts.PostPanel.view ~= "snipe")
tsfake.Clear()
Turn("MOUSEWHEELDOWN")
suite.check("wheel down on Snipe buys nothing", tsfake.Count("BuyNext") == 0)
env.time = env.time + 0.5
Turn("MOUSEWHEELUP")
suite.check("wheel up on Snipe buys the top find", tsfake.Count("BuyNext") == 1)

-- Folded: the wheel is the player's.
Window:SelectTab("auctions")
env.RunTimers(0.2)
Window:SetFolded(true)
env.RunTimers(0.2)
suite.check("folded: nothing holds the wheel", next(bindings) == nil)
Window:SetFolded(false)
env.RunTimers(0.2)
suite.check("open again: Auctions holds it again", Ours("MOUSEWHEELUP"))
-- Folded from Sell too, where Tradeskills' own wheel had it.
Window:SelectTab("sell")
env.RunTimers(0.2)
Window:SetFolded(true)
env.RunTimers(0.2)
tsfake.Clear()
env.time = env.time + 1
Turn("MOUSEWHEELUP")
suite.check("folded from Sell: a turn (zooming the camera) lists nothing",
    tsfake.Count("ListNext") == 0 and next(bindings) == nil, tsfake.Count("ListNext"))
Window:SetFolded(false)
Window:SelectTab("auctions")
env.RunTimers(0.2)

-- Bindings can't change in a fight: it waits for the end.
env.inCombat = true
Window:SelectTab("buy")
env.RunTimers(0.2)
suite.check("in a fight the binding waits", Ours("MOUSEWHEELUP"))
env.inCombat = false
env.Fire("PLAYER_REGEN_ENABLED")
env.RunTimers(0.2)
suite.check("after the fight it lets go", next(bindings) == nil)

-- Another addon takes the wheel: it is taken back when Auctions shows again.
Window:SelectTab("auctions")
env.RunTimers(0.2)
bindings.MOUSEWHEELUP = { owner = {}, button = "SomeoneElse" }
env.Fire("UPDATE_BINDINGS")
env.RunTimers(0.2)
suite.check("taken back from another addon", Ours("MOUSEWHEELUP"))

-- The auction house closes: the wheel is the player's, the drawer as it was.
fake.Close()
env.RunTimers(0.2)
suite.check("closed: nothing of ours holds the wheel", not Ours("MOUSEWHEELUP") and not Ours("MOUSEWHEELDOWN"))
suite.check("the drawer goes back to the view it had", ts.PostPanel.view == "sell", ts.PostPanel.view)

suite.done()
