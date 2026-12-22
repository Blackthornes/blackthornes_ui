-- Lists: a Shift-click on an item while one of your lists shows puts it in
-- Add Item:. It hears the click through each call the game may use for it
-- (as Tradeskills' own list does), needs Shift, and leaves an open chat box
-- and a list's name being typed alone.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("ah_listshift")

local chatBox       -- the chat box being typed in, or nil
local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
    -- The game's three ways in: the old global, the newer table, and the
    -- click handler the bags call.
    _G.ChatEdit_InsertLink = function() return chatBox ~= nil end
    _G.ChatEdit_GetActiveWindow = function() return chatBox end
    _G.ChatFrameUtil = {
        InsertLink = function() return chatBox ~= nil end,
        GetActiveWindow = function() return chatBox end,
    }
    _G.HandleModifiedItemClick = function() return true end
end })
local Lists, Window = ns.AuctionLists, ns.AuctionWindow

local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end
local function Link(id, name) return "|cffffffff|Hitem:" .. id .. "|h[" .. name .. "]|h|r" end
local bar, cloth = Link(2840, "Copper Bar"), Link(2589, "Linen Cloth")

tsfake.lists = {
    { name = "Tailoring", id = 1, items = { { id = 2589, want = 20 } } },
}
fake.Open()
Window:SelectTab("lists")
env.Layout()
for _, row in ipairs(Lists.picker.rows) do
    if row:IsShown() and row.data and row.data.name == "Tailoring" then Click(row) end
end
local box = Lists.addBox
local function Typed() return box:GetText() or "" end
suite.check("one of your lists shows, with Add Item:", box:IsShown() and Typed() == "")

local function Reset()
    box:SetText("")
    box:ClearFocus()
end

-- Shift-click, chat closed: each of the game's ways in fills the box.
env.shift = true
_G.ChatEdit_InsertLink(bar)
suite.check("the old chat call fills Add Item:", Typed() == bar and box:HasFocus(), box:GetText())
Reset()
_G.ChatFrameUtil.InsertLink(bar)
suite.check("the newer chat call fills Add Item:", Typed() == bar and box:HasFocus(), box:GetText())
Reset()
_G.HandleModifiedItemClick(bar)
suite.check("the bags' click fills Add Item:", Typed() == bar and box:HasFocus(), box:GetText())
Reset()

-- Chat open: the link is for chat. The box and the typing stay put.
chatBox = {}
_G.ChatEdit_InsertLink(bar)
_G.ChatFrameUtil.InsertLink(bar)
_G.HandleModifiedItemClick(bar)
suite.check("chat open: Add Item: stays as it was", Typed() == "" and not box:HasFocus(), box:GetText())
-- Unless the player is typing in Add Item: itself.
box:SetFocus()
_G.HandleModifiedItemClick(bar)
suite.check("typing in Add Item: takes the link even so", Typed() == bar)
chatBox = nil
Reset()

-- Without Shift (a Ctrl-click to try it on): not ours.
env.shift = false
_G.HandleModifiedItemClick(bar)
suite.check("no Shift: nothing taken", Typed() == "" and not box:HasFocus())
env.shift = true

-- Something that is not an item: not ours.
_G.ChatEdit_InsertLink("|cffffff00|Hquest:123|h[A Quest]|h|r")
suite.check("not an item: nothing taken", Typed() == "")

-- A list's name being typed: the click is not for the list.
Click(Lists.tools.rename)
suite.check("naming the list", Lists.nameBox:HasFocus())
box:ClearFocus()
_G.HandleModifiedItemClick(bar)
suite.check("naming a list: nothing taken", Typed() == "" and not box:HasFocus())
Lists.naming = nil
Lists.nameBox:ClearFocus()
Lists:Draw()

-- A Shift-click on the list's own row links it and leaves Add Item: alone.
_G.IsModifiedClick = function() return true end
local first = Lists.items.rows[1]
first:GetScript("OnClick")(first, "LeftButton")
suite.check("the list's own row is not added again", Typed() == "" and not box:HasFocus(), box:GetText())
_G.IsModifiedClick = nil

-- The queue's own list has no Add Item:, so there is nothing to put it in.
Click(Lists.picker.rows[1])
suite.check("the queue's list is open", Lists:Picked().queue == true)
_G.HandleModifiedItemClick(bar)
suite.check("no Add Item: on it: nothing taken", Typed() == "" and not box:HasFocus(), box:GetText())

-- Another tab showing: not ours.
Window:SelectTab("buy")
_G.HandleModifiedItemClick(cloth)
suite.check("another tab: nothing taken", Typed() == "")

suite.done()
