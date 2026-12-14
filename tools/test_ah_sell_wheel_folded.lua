-- Folded on Sell, the wheel still lists: folding our window from the Sell
-- tab leaves Tradeskills' drawer (faded under ours) on its Sell view, so
-- Tradeskills keeps the wheel bound. Every wheel turn anywhere (zooming the
-- camera) lists the next stack, with nothing of the auction house in view.
-- Folded from Auctions the wheel is let go (the repo test checks only that).
-- Harness copied from tools/test_ah_wheel.lua.
local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("sell_wheel_folded")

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
drawer._rect = { 810, 300, 400, 540 }
drawer:EnableMouse(true)
drawer:SetAlpha(1)
_G.BlackthornesTSPostPanel = drawer
local drawerList = env.New("Frame", drawer)
drawerList._rect = { 810, 300, 400, 540 }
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
config.mouseWheelListing = true
fake.Open()
env.RunTimers(0.5)
Window:SelectTab("sell")
env.RunTimers(0.2)
suite.check("on Sell Tradeskills' own wheel holds it", bindings.MOUSEWHEELUP and bindings.MOUSEWHEELUP.owner == tsOwner)

-- Control: folded from Auctions, nothing holds the wheel.
Window:SelectTab("auctions")
env.RunTimers(0.2)
Window:SetFolded(true)
env.RunTimers(0.2)
suite.check("control: folded from Auctions, nothing holds the wheel", next(bindings) == nil)
Window:SetFolded(false)
env.RunTimers(0.2)

-- Folded from Sell.
Window:SelectTab("sell")
env.RunTimers(0.2)
Window:SetFolded(true)
env.RunTimers(0.2)
tsfake.Clear()
env.time = env.time + 1
local button = Turn("MOUSEWHEELUP")
suite.check("folded from Sell: a wheel turn (camera zoom) lists nothing",
    tsfake.Count("ListNext") == 0 and next(bindings) == nil,
    "the wheel is bound to " .. tostring(button) .. ", List Next ran " .. tsfake.Count("ListNext")
    .. " time(s); drawer view " .. tostring(ts.PostPanel.view))

suite.done()
