-- The Want box on your own lists. A list's rows are a few frames handed
-- other items as the list scrolls or another list is picked. A Want box
-- being typed in keeps its number and the keyboard, but its row now holds
-- another item, and Enter saves the number on that one. Tradeskills' own
-- list fixed this (UI/ShoppingListsView.lua, row.wantFor: "a scroll can
-- hand the row another item while the box has focus"); ours has no such
-- guard.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("p1_want_row")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window = ns.AuctionLists, ns.AuctionWindow

local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

-- Two lists of your own. The first is long enough to scroll.
local long = { name = "Smithing", id = 1, items = {} }
for i = 1, 40 do long.items[i] = { id = 5000 + i, want = 1 } end
tsfake.lists = {
    long,
    { name = "Tailoring", id = 2, items = { { id = 2589, want = 20 }, { id = 2840, want = 3 } } },
}

fake.Open()
env.RunTimers(16)
Window:SelectTab("lists")
env.Layout()
Click(Lists.picker.rows[2])
suite.check("Smithing shows", Lists.items.rows[1].data.itemID == 5001 and Lists.items.rows[1].want:IsShown())

-- The game: Enter lets go of the keyboard, and the box hears that.
local function Enter(box)
    box:GetScript("OnEnterPressed")(box)
    box:GetScript("OnEditFocusLost")(box)
end

--------------------------------------------------------------------------------
-- 1. Typed, then the wheel turns before Enter
--------------------------------------------------------------------------------

local box = Lists.items.rows[1].want
box:SetFocus()
env.Type(box, "40")
tsfake.Clear()
Lists.items:Scroll(3)
suite.check("the list scrolled: the row holds another item", Lists.items.rows[1].data.itemID == 5004)
Enter(box)
local call = tsfake.Called("SetWant")
print("   scrolled: 40 typed for item 5001 was saved on item " .. tostring(call and call[3]))
local scrolledWrong = call ~= nil and call[3] ~= 5001

--------------------------------------------------------------------------------
-- 2. Typed, then another list is picked before Enter
--------------------------------------------------------------------------------

Lists.items:ScrollTo(0)
Lists:Draw()
box = Lists.items.rows[1].want
box:SetFocus()
env.Type(box, "55")
tsfake.Clear()
Click(Lists.picker.rows[3])
suite.check("Tailoring shows", Lists.items.rows[1].data.itemID == 2589)
Enter(box)
call = tsfake.Called("SetWant")
print("   other list: 55 typed for Smithing's item 5001 was saved on list " .. tostring(call and call[2])
    .. ", item " .. tostring(call and call[3]))
suite.check("a number typed for one item is never saved on another list's item",
    call == nil or (call[2] == 1 and call[3] == 5001),
    "list " .. tostring(call and call[2]) .. " item " .. tostring(call and call[3]) .. " want " .. tostring(call and call[4]))
suite.check("a number typed for one item is never saved on the item scrolled into its row", not scrolledWrong)

suite.done()
