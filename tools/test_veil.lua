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

-- The wheel is a switch of its own: a list with its clicks off still takes
-- a turn of the wheel, and under ours it scrolled out of sight.
local scroll = env.New("Frame", frame)
scroll:EnableMouse(false)
scroll:EnableMouseWheel(true)
local still = env.New("Frame", frame)
still:EnableMouseWheel(false)
suite.check("covering with a list that takes the wheel says done", Veil:Cover(frame) == true)
suite.check("the list takes no turn of the wheel", not scroll:IsMouseWheelEnabled())
suite.check("its clicks stay as they were", not scroll:IsMouseClickEnabled())
scroll:EnableMouseWheel(true)
Veil:Cover(frame)
suite.check("turned on again by the game, covering again turns it off", not scroll:IsMouseWheelEnabled())
suite.check("uncovering says done", Veil:Uncover(frame) == true)
suite.check("the list takes the wheel again", scroll:IsMouseWheelEnabled())
suite.check("a piece that never took the wheel still doesn't", not still:IsMouseWheelEnabled())

-- In a fight a protected list keeps its wheel until the end.
scroll._protected = true
env.inCombat = true
suite.check("in a fight a protected list has to wait", Veil:Cover(frame) == false)
suite.check("the protected list kept its wheel", scroll:IsMouseWheelEnabled())
env.inCombat = false
suite.check("after the fight it finishes", Veil:Cover(frame) == true and not scroll:IsMouseWheelEnabled())
env.inCombat = true
suite.check("uncovering in a fight waits for the protected list", Veil:Uncover(frame) == false)
suite.check("it keeps its wheel off till then", not scroll:IsMouseWheelEnabled())
env.inCombat = false
suite.check("after the fight all is back", Veil:Uncover(frame) == true and scroll:IsMouseWheelEnabled())
scroll._protected = nil
for _, method in ipairs({ "Hide", "Show", "SetPoint" }) do
    suite.check("still no " .. method .. " on the game's frame", #env.Calls(frame, method) == 0)
end

-- A window caught as it fades in (another addon sets it to 0 as it shows,
-- then fades it up) comes back drawn in full, not at what was found then.
-- It stayed see-through until a reload.
for _, found in ipairs({ 0, 0.4 }) do
    local fading = env.GameFrame("AuctionHouseFrame", 10, 100, 800, 500)
    fading:SetAlpha(found)
    suite.check("covering a window at " .. found .. " says done", Veil:Cover(fading) == true)
    suite.check("uncovering it says done", Veil:Uncover(fading) == true)
    suite.check("a window found at " .. found .. " comes back in full", fading:GetAlpha() == 1)
end

suite.done()
