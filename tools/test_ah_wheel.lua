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
    else
        for key, b in pairs(bindings) do if b.owner == tsOwner then bindings[key] = nil end end
        ts.AuctionWheel.bound = false
    end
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

config.mouseWheelListing = true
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
config.snipeWheel = true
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

-- Without Tradeskills there is no wheel job at all.
suite.done()
