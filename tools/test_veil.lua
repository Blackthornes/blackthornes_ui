-- Veil: a game frame goes out of sight by alpha and mouse only, and comes
-- back exactly as it was. Never Hide, Show or SetPoint on it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("veil")

local ns = env.Load()
local Veil = ns.Veil
suite.check("Veil is there", type(Veil) == "table" and type(Veil.Cover) == "function")

local frame = env.GameFrame("AuctionHouseFrame", 10, 100, 800, 500)
frame:EnableMouse(true)
frame:SetAlpha(1)
local child = env.New("Button", frame)
child:EnableMouse(true)
local quiet = env.New("Frame", frame)
quiet:EnableMouse(false)

suite.check("covering says done", Veil:Cover(frame) == true)
suite.check("the frame is see-through", frame:GetAlpha() == 0)
suite.check("it takes no clicks", not frame:IsMouseClickEnabled())
suite.check("its button takes no clicks", not child:IsMouseClickEnabled())
suite.check("it still counts as shown, so the game keeps it open", frame:IsShown())
suite.check("Veil knows it covers it", Veil:Covers(frame))

suite.check("uncovering says done", Veil:Uncover(frame) == true)
suite.check("alpha back", frame:GetAlpha() == 1)
suite.check("mouse back", frame:IsMouseClickEnabled() and child:IsMouseClickEnabled())
suite.check("a piece that never took the mouse still doesn't", not quiet:IsMouseClickEnabled())
suite.check("not covered any more", not Veil:Covers(frame))

for _, method in ipairs({ "Hide", "Show", "SetPoint" }) do
    suite.check("no " .. method .. " on the game's frame", #env.Calls(frame, method) == 0)
end

-- In a fight a protected piece waits.
local locked = env.New("Button", frame)
locked:EnableMouse(true)
locked._protected = true
env.inCombat = true
suite.check("in a fight a protected piece has to wait", Veil:Cover(frame) == false)
suite.check("the protected piece kept its mouse", locked:IsMouseClickEnabled())
suite.check("the rest is covered", frame:GetAlpha() == 0 and not child:IsMouseClickEnabled())
env.inCombat = false
suite.check("after the fight it finishes", Veil:Cover(frame) == true and not locked:IsMouseClickEnabled())
Veil:Uncover(frame)
suite.check("all back after", locked:IsMouseClickEnabled() and frame:GetAlpha() == 1)

suite.done()
