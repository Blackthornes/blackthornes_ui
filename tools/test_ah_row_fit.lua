-- Every row in our auction house holds what is on it: its words, its second
-- line and its buttons and boxes sit inside the row, top to foot, on every
-- tab. Rows were made smaller (2026-12-17); this keeps a later size change
-- from pushing a line or a button over the row's edge.
--
-- Each tab is opened as tools/preview.py draws it (tools/preview_scenes_ah.lua),
-- with the fake game's line height (1.2 times the font size), which is taller
-- than the game's, so a fit here fits in game.

local SCENES = {
    "ah-buy-look", "ah-buy-look-ruby", "ah-sell-look", "ah-sell-look-de", "ah-sell",
    "ah-auctions", "ah-auctions-places", "ah-auctions-many-de", "ah-bids", "ah-bids-de", "ah-lists", "ah-lists-sets",
    "ah-lists-suggest", "ah-lists-de", "ah-lists-sets-ru", "ah-snipe", "ah-snipe-de", "ah-snipe-lists-ru",
    "ah-favors", "ah-favors-de",
}
local SLACK = 0.5       -- game units

local suite
for _, scene in ipairs(SCENES) do
    local env = dofile(lfs_cwd .. "/tools/testenv.lua")
    suite = suite or env.NewSuite("ah_row_fit")
    local scenes = dofile(lfs_cwd .. "/tools/preview_scenes_ah.lua")
    scenes[scene].build(env)
    env.Layout()

    local rows, misses = 0, {}
    local function Inside(row, part, what)
        local _, rb, _, rh = env.Rect(row)
        local _, b, _, h = env.Rect(part)
        if not (rb and b) then return end
        if b < rb - SLACK or b + h > rb + rh + SLACK then
            misses[#misses + 1] = ("%s %.1f..%.1f outside the row %.1f..%.1f"):format(
                what, b, b + h, rb, rb + rh)
        end
    end
    for _, o in ipairs(env.objects) do
        if o._kind == "Button" and o.owner and o.slot and o.data ~= nil and o:IsVisible() then
            rows = rows + 1
            for _, region in ipairs(o._regions) do
                local text = region._kind == "FontString" and env.Plain(region._text) or ""
                if text ~= "" and region:IsVisible() then Inside(o, region, '"' .. text .. '"') end
            end
            for _, child in ipairs(o._children) do
                if (child._kind == "Button" or child._kind == "EditBox") and child:IsVisible() then
                    Inside(o, child, child._kind)
                end
            end
        end
    end
    suite.check(scene .. ": rows are drawn", rows > 0, rows)
    suite.check(scene .. ": every row holds its words and buttons", #misses == 0, misses[1])
end

suite.done()
