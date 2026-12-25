-- The Want box on your own lists. A list's rows are a few frames handed
-- other items as the list scrolls or another list is picked. A Want box
-- being typed in keeps its number only for the item it was typed for.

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
suite.check("a number typed for one item is never saved on another list's item",
    call == nil or (call[2] == 1 and call[3] == 5001),
    "list " .. tostring(call and call[2]) .. " item " .. tostring(call and call[3]) .. " want " .. tostring(call and call[4]))
suite.check("a number typed for one item is never saved on the item scrolled into its row", not scrolledWrong)

--------------------------------------------------------------------------------
-- 3. Typed, then a list is picked that has no Want box in that row: a shorter
--    list, an empty one or the craft queue's. The number is still kept.
--------------------------------------------------------------------------------

local tailoring = tsfake.lists[2]
tsfake.lists[3] = { name = "Empty", id = 3, items = {} }
Lists:Draw()

local function TypeIn(row, text)
    Lists.items:ScrollTo(0)
    box = Lists.items.rows[row].want
    box:SetFocus()
    env.Type(box, text)
    tsfake.Clear()
end
local function Saved(index, id, want)
    env.RunTimers(0.1)
    call = tsfake.Called("SetWant")
    return call ~= nil and call[2] == index and call[3] == id and call[4] == want
end
local function Told()
    return "list " .. tostring(call and call[2]) .. " item " .. tostring(call and call[3])
        .. " want " .. tostring(call and call[4])
end

Click(Lists.picker.rows[2])
TypeIn(3, "33")
Click(Lists.picker.rows[3])
suite.check("Tailoring has no third row", not Lists.items.rows[3]:IsShown())
suite.check("a shorter list picked: the number is saved for its item", Saved(1, 5003, 33), Told())

Click(Lists.picker.rows[2])
TypeIn(1, "44")
Click(Lists.picker.rows[4])
suite.check("an empty list picked: saved", Saved(1, 5001, 44), Told())

tsfake.queueLines = { { itemID = 2840, want = 10, have = 0, need = 10, unit = 350, cost = 3500 } }
Click(Lists.picker.rows[2])
TypeIn(1, "66")
Click(Lists.picker.rows[1])
suite.check("the queue's list has no Want box", Lists.items.rows[1]:IsShown() and not Lists.items.rows[1].want:IsShown())
suite.check("the craft queue's list picked: saved", Saved(1, 5001, 66), Told())
suite.check("and the box lets go of the keyboard", not box:HasFocus())

Click(Lists.picker.rows[2])
TypeIn(1, "66")
Click(Lists.picker.rows[1])
env.RunTimers(0.1)
suite.check("a number left as it was saves nothing", tsfake.Called("SetWant") == nil)

-- The list it was typed on is deleted: the lists after it move up one, and
-- none of them may take the number.
table.insert(tailoring.items, { id = 5001, want = 7 })
Click(Lists.picker.rows[2])
TypeIn(1, "77")
table.remove(tsfake.lists, 1)
Lists:Draw()
env.RunTimers(0.1)
suite.check("a deleted list's number goes to no other list", tsfake.Called("SetWant") == nil
    and tailoring.items[3].want == 7, tailoring.items[3].want)

suite.done()
