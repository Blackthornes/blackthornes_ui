-- Lists tab, your own long list. The player clicks an item's Want box,
-- types a number, turns the mouse wheel over the list, then presses Enter.
-- Rows are reused by position: after the scroll the focused box (still
-- showing the typed number) sits on another item, and Enter saves the
-- number to that item. Tradeskills' own list guards exactly this
-- (ShoppingListsView: "a scroll can hand the row another item while the
-- box has focus", row.wantFor).

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("lists_want_scroll")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window = ns.AuctionLists, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

local items = {}
for i = 1, 40 do items[i] = { id = 5000 + i, want = i } end
tsfake.lists = { { name = "Big", id = 1, items = items } }

fake.Open()
Window:SelectTab("lists")
env.Layout()
Click(Lists.picker.rows[2])
local list = Lists.items
suite.check("a long list that scrolls", #list.data == 40 and list.visible < 40, list.visible)
local row = list.rows[3]
local typedFor = row.data.itemID
local box = row.want
box:SetFocus()
env.Type(box, "77")
list.body:GetScript("OnMouseWheel")(list.body, -1)      -- the wheel, while the box has the keyboard
box:GetScript("OnEnterPressed")(box)
box:GetScript("OnEditFocusLost")(box)
local call = tsfake.Called("SetWant")
suite.check("77 is saved for the item it was typed for",
    call == nil or (call[3] == typedFor and call[4] == 77),
    "typed for " .. typedFor .. ", saved as SetWant(" .. tostring(call and call[3]) .. ", " .. tostring(call and call[4]) .. ")")
