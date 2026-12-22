-- Lists tab, your own list sorted by Have. The player types a new Want in
-- one row's box; the bags change (BAG_UPDATE_DELAYED) and the list redraws
-- in its new order while the box still has the keyboard. The rows are
-- reused by position, so the box (with the typed number, kept because it
-- has focus) now sits on another item's row, and Enter saves the number
-- to THAT item.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("lists_want_recycled")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    _G.BlackthornesTS = tsfake.New()
end })
local Lists, Window = ns.AuctionLists, ns.AuctionWindow
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

tsfake.unit = { [2589] = 120, [2592] = 200 }
tsfake.have = { [2589] = 4, [2592] = 0 }
tsfake.lists = { { name = "Tailoring", id = 1, items = { { id = 2589, want = 20 }, { id = 2592, want = 5 } } } }

fake.Open()
Window:SelectTab("lists")
env.Layout()
Click(Lists.picker.rows[2])
Click(Lists.items.headings.have)            -- sort by Have, most first
local function Order()
    local ids = {}
    for i, line in ipairs(Lists.items.data) do ids[i] = line.itemID end
    return table.concat(ids, " ")
end
suite.check("sorted by Have: Linen (4) then Wool (0)", Order() == "2589 2592", Order())

-- The player clicks Wool's Want box and types 12.
local box = Lists.items.rows[2].want
suite.check("row 2 is Wool", Lists.items.rows[2].data.itemID == 2592)
box:SetFocus()
env.Type(box, "12")
-- Ten Wool Cloth land in the bags meanwhile (a buy, a mail, a trade).
tsfake.have[2592] = 10
env.Fire("BAG_UPDATE_DELAYED")
env.RunTimers(0.2)
-- Enter.
box:GetScript("OnEnterPressed")(box)
box:GetScript("OnEditFocusLost")(box)
local call = tsfake.Called("SetWant")
suite.check("the 12 typed in Wool's box is saved for Wool",
    call and call[3] == 2592 and call[4] == 12,
    "SetWant(" .. tostring(call and call[3]) .. ", " .. tostring(call and call[4]) .. "); row 2 now holds "
    .. tostring(Lists.items.rows[2].data.itemID) .. ", order " .. Order())
