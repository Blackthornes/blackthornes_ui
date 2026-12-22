-- Things the Lists tab left behind.
--
-- 1. Delete read Confirm for good after one click: a minute later, after a
--    look at another tab, and on the next visit, one click deleted the list.
--    Confirm also sat on Rules, since the row was laid out before its word
--    changed.
-- 2. Copy says "then Escape", but Escape only took the keyboard away. The
--    line stayed up over the list's name, on other tabs and on the next
--    visit, with two buttons that both read Cancel.
-- 3. Another list opened at the row the last one was scrolled to.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_lists_leftover")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window = ns.AuctionLists, ns.AuctionWindow

local function Text(fs) return env.Plain(fs._text) end
local function Label(button) return Text(button.label) end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

local long, other = {}, {}
for i = 1, 60 do long[i], other[i] = { id = 2589 + i, want = 1 }, { id = 5000 + i, want = 1 } end
tsfake.lists = { { name = "Tailoring", id = 1, items = long }, { name = "Raid Night", id = 2, items = other } }

local function Open()
    fake.Open()
    Window:SelectTab("lists")
    env.Layout()
end
Open()
Click(Lists.picker.rows[2])
suite.check("Tailoring is open", Text(Lists.title) == "Tailoring")

--------------------------------------------------------------------------------
-- 1. Delete lets go
--------------------------------------------------------------------------------

local delete, rules = Lists.tools.delete, Lists.tools.rules
local function Asked() return Label(delete) == "Confirm" end

Click(delete)
suite.check("one click reads Confirm", Asked())
env.Layout()
suite.check("Confirm keeps clear of Rules", rules:GetRight() < delete:GetLeft(),
    tostring(rules:GetRight()) .. " " .. tostring(delete:GetLeft()))
env.RunTimers(3)
suite.check("three seconds on: still Confirm", Asked())
env.RunTimers(1.5)
suite.check("after four it reads Delete again", not Asked() and Label(delete) == "Delete")
Click(delete)
suite.check("so the next click only asks", Asked() and #tsfake.lists == 2)

Window:SelectTab("buy")
Window:SelectTab("lists")
suite.check("another tab and back: Delete", not Asked())
Click(delete)
suite.check("and the next click only asks", Asked() and #tsfake.lists == 2)

fake.Close()
Open()
suite.check("the next visit: Delete", Text(Lists.title) == "Tailoring" and not Asked())
Click(delete)
suite.check("and one click deletes nothing", Asked() and #tsfake.lists == 2)

-- The first click's four seconds do not end a later one's early.
Click(Lists.picker.rows[3])
suite.check("another list: Delete", not Asked())
Click(delete)
env.RunTimers(2)
Click(Lists.picker.rows[2])
Click(delete)
env.RunTimers(2.5)
suite.check("each click has its own four seconds", Asked())
env.RunTimers(2)
suite.check("then it lets go", not Asked())

--------------------------------------------------------------------------------
-- 2. Copy closes
--------------------------------------------------------------------------------

local function Copying() return Lists.nameBox:IsShown() or not Lists.title:IsShown() end
local function Cancels()
    local n = 0
    for _, button in ipairs({ Lists.make, Lists.cancel }) do
        if button:IsShown() and Label(button) == "Cancel" then n = n + 1 end
    end
    return n
end
local function Escape() Lists.nameBox:GetScript("OnEscapePressed")(Lists.nameBox) end

Click(Lists.tools.copy)
suite.check("Copy shows the line", Copying() and Lists.nameBox:GetText() ~= "")
suite.check("one Cancel", Cancels() == 1 and not Lists.make:IsShown())
env.Layout()
suite.check("right beside the line", Lists.cancel:GetLeft() - Lists.nameBox:GetRight() < 20)
Escape()
suite.check("Escape closes it", not Copying())
Click(Lists.tools.copy)
Click(Lists.cancel)
suite.check("so does Cancel", not Copying())
Click(Lists.tools.copy)
Window:SelectTab("buy")
Window:SelectTab("lists")
suite.check("so does another tab", not Copying())
Click(Lists.tools.copy)
fake.Close()
Open()
suite.check("it is gone on the next visit", not Copying())

-- New List keeps its two buttons. Escape closes that one too.
Click(Lists.newList)
suite.check("New List: Make List and Cancel", Lists.make:IsShown() and Label(Lists.make) == "Make List"
    and Lists.cancel:IsShown() and Cancels() == 1)
env.Layout()
suite.check("side by side", Lists.cancel:GetLeft() > Lists.make:GetRight())
Lists.nameBox:SetText("Half a na")
Window:SelectTab("buy")
Window:SelectTab("lists")
suite.check("a name half typed waits on another tab", Lists.nameBox:IsShown() and Lists.nameBox:GetText() == "Half a na")
Escape()
suite.check("Escape closes it, and makes no list", not Copying() and #tsfake.lists == 2)
Click(Lists.newList)
fake.Close()
Open()
suite.check("and it is gone on the next visit", not Copying())

--------------------------------------------------------------------------------
-- 3. A list opens at its top
--------------------------------------------------------------------------------

Click(Lists.picker.rows[2])
env.Layout()
Lists:Draw()
Lists.items:Scroll(25)
suite.check("Tailoring scrolled down", Lists.items.offset == 25)
Lists:Draw()
suite.check("a redraw keeps the row", Lists.items.offset == 25)
Click(Lists.picker.rows[3])
suite.check("Raid Night opens at its first row", Text(Lists.title) == "Raid Night" and Lists.items.offset == 0,
    tostring(Lists.items.offset))
Lists.items:Scroll(12)
Click(Lists.picker.rows[3])
suite.check("the open one picked again stays where it is", Lists.items.offset == 12)

suite.done()
