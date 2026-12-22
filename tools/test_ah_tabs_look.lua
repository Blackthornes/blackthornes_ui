-- Lists, Snipe and Favors in the Buy and Sell look (2026-12-22): one bronze
-- button on each, money in coin columns that end under their heading, your
-- gold and every box of the foot on one line, and nothing over anything
-- else with German and Russian words, long names, long lists or big money.
-- Each is opened as tools/preview.py draws it (tools/preview_scenes_ah.lua).

local env, suite, ns

-- A piece's left, bottom, right and top; words by how wide they draw.
local function Box(piece)
    local l, b, w, h = env.Rect(piece)
    if not l then return nil end
    if piece._kind == "FontString" then
        local words = env.TextWidth(env.Plain(piece._text or ""), piece._fontSize or 12)
        if piece._justifyH == "RIGHT" then l = l + w - math.min(w, words) end
        w = math.min(w, words)
    end
    return l, b, l + w, b + h
end

--- Each piece shown ends before the next one starts.
local function InOrder(scene, what, pieces)
    local last, bad = nil, nil
    for i, piece in ipairs(pieces) do
        if piece:IsVisible() then
            local l, _, r = Box(piece)
            if last and l < last - 0.01 then bad = bad or ("piece %d starts at %.1f, %.1f taken"):format(i, l, last) end
            last = math.max(last or r, r)
        end
    end
    suite.check(scene .. ": " .. what .. " keep clear of each other", last ~= nil and not bad, bad)
end

local function Middle(piece)
    local _, b, _, t = Box(piece)
    return (b + t) / 2
end

local function OnTheFoot(scene, pieces)
    local want, bad = ns.AuctionSell.MIDDLE, nil
    local _, foot = env.Rect(ns.AuctionWindow.frame)
    for i, piece in ipairs(pieces) do
        if piece:IsVisible() and math.abs(Middle(piece) - foot - want) > 0.6 then
            bad = bad or ("piece %d at %.1f, not %.1f"):format(i, Middle(piece) - foot, want)
        end
    end
    suite.check(scene .. ": the foot is on one line", not bad, bad)
end

local function Check(scene, tab)
    env = dofile(lfs_cwd .. "/tools/testenv.lua")
    suite = suite or env.NewSuite("ah_tabs_look")
    dofile(lfs_cwd .. "/tools/preview_scenes_ah.lua")[scene].build(env)
    ns = env.ns
    env.Layout()
    local gold = ns.AuctionWindow.frame.gold
    local bronze, tight = 0, nil
    for _, o in ipairs(env.objects) do
        if o._kind == "Button" and o.label and o.SetStyle and o:IsVisible() then
            if o.style == "main" or o.style == "picked" then bronze = bronze + 1 end
            local words = env.TextWidth(env.Plain(o.label._text or ""), o.label._fontSize or 12)
            local room = o.label._wordWrap and math.huge or o:GetWidth()
            if not o.mark and words > room then tight = env.Plain(o.label._text) end
        end
    end
    suite.check(scene .. ": one bronze button", bronze == 1, bronze)
    suite.check(scene .. ": every button holds its words", not tight, tight)

    if tab == "lists" then
        local Lists = ns.AuctionLists
        InOrder(scene, "the row over the lists", { Lists.newList, Lists.paste, Lists.title, Lists.tools.save,
            Lists.tools.rename, Lists.tools.copy, Lists.tools.rules, Lists.tools.delete })
        InOrder(scene, "the naming row", { Lists.paste, Lists.nameLabel, Lists.nameBox, Lists.make, Lists.cancel })
        InOrder(scene, "the foot's boxes", { gold, Lists.addBox, Lists.add, Lists.fit, Lists.spendBox, Lists.buySets,
            Lists.total, Lists.searchAll })
        InOrder(scene, "the foot's labels", { Lists.addRow.label, Lists.fitRow.label, Lists.spendRow.label,
            Lists.totalRow.label })
        OnTheFoot(scene, { gold, Lists.addBox, Lists.add, Lists.fit, Lists.spendBox, Lists.buySets, Lists.total,
            Lists.searchAll })
        -- The picker ends short of the line down, your gold too.
        local split = Box(ns.AuctionWindow.frame) + ns.Theme.S(500)
        suite.check(scene .. ": the lists and your gold stay left of the line",
            select(3, Box(Lists.paste)) < split and select(3, Box(Lists.picker)) < split and select(3, Box(gold)) < split)
    elseif tab == "snipe" then
        local Snipe = ns.AuctionSnipe
        InOrder(scene, "the foot", { gold, Snipe.summary, Snipe.go, Snipe.buyTop })
        InOrder(scene, "the pass and the buttons", { Snipe.pass, Snipe.go, Snipe.buyTop })
        OnTheFoot(scene, { gold, Snipe.go, Snipe.buyTop })
        local _, paneFoot = Box(Snipe.pane)
        local _, frameFoot = env.Rect(ns.AuctionWindow.frame)
        suite.check(scene .. ": the settings end over the foot's line", paneFoot >= frameFoot + ns.AuctionSell.FOOT_LINE)
        for _, part in ipairs({ Snipe.sound, Snipe.picker }) do
            if part:IsVisible() then
                suite.check(scene .. ": a setting ends over the foot's line", select(2, Box(part)) >= paneFoot - 0.01)
            end
        end
    else
        local Favors = ns.AuctionFavors
        InOrder(scene, "the row over the list", { Favors.title, Favors.have, Favors.togo })
        InOrder(scene, "the foot", { gold, Favors.note, Favors.buy })
        OnTheFoot(scene, { gold, Favors.note, Favors.buy })
    end
    return ns
end

for _, scene in ipairs({ "ah-lists", "ah-lists-suggest", "ah-lists-sets", "ah-lists-de", "ah-lists-ru", "ah-lists-copy-ru",
    "ah-lists-new", "ah-lists-empty", "ah-lists-sets-ru" }) do Check(scene, "lists") end
for _, scene in ipairs({ "ah-snipe", "ah-snipe-lists", "ah-snipe-de", "ah-snipe-lists-ru", "ah-snipe-empty-ru" }) do
    Check(scene, "snipe")
end
for _, scene in ipairs({ "ah-favors", "ah-favors-de", "ah-favors-done-ru", "ah-favors-empty" }) do Check(scene, "favors") end

-- Coins end under their heading, whichever columns a list leaves off.
local function EndsUnder(list, key, coins)
    local heading = select(3, Box(list.headings[key].text))
    local furthest
    for _, row in ipairs(list.rows) do
        if row:IsVisible() then
            for _, text in ipairs(row[coins]) do
                if env.Plain(text._text or "") ~= "" then
                    furthest = math.max(furthest or 0, select(3, Box(text)))
                end
            end
        end
    end
    return furthest ~= nil and math.abs(furthest - heading) < 0.6, ("%s, heading %s"):format(tostring(furthest), tostring(heading))
end
Check("ah-lists", "lists")
suite.check("Cost ends under its heading", EndsUnder(ns.AuctionLists.items, "cost", "costCoins"))
Check("ah-favors", "favors")
suite.check("Price ends under its heading with no copper to show", EndsUnder(ns.AuctionFavors.list, "price", "priceCoins"))
Check("ah-snipe", "snipe")
suite.check("Snipe's Average and Price too", EndsUnder(ns.AuctionSnipe.finds, "average", "worthCoins")
    and EndsUnder(ns.AuctionSnipe.finds, "price", "priceCoins"))

-- The pass runs along the foot's own line, its whole width at the end.
local Snipe = ns.AuctionSnipe
local l, b, r = Box(Snipe.fill)
local fl, _, fr = Box(Snipe.finds)
suite.check("the pass starts with the finds and is as far as the pass",
    math.abs(l - fl) < 0.6 and math.abs((r - l) / (fr - fl) - 412 / 1240) < 0.01, (r - l) / (fr - fl))

-- A tab opened while a price is held shows its time at once.
suite.check("the price's time shows under Buy from the first draw", Snipe.finds.rows[1].hold:IsVisible()
    and Snipe.finds.rows[1].hold:GetWidth() > 1 and Snipe.timer:IsShown())

-- The names as you type stand over Add Item:'s label, not on it.
Check("ah-lists-suggest", "lists")
local pop, label = ns.AuctionLists.suggest, ns.AuctionLists.addRow.label
suite.check("the names stand clear of Add Item:", pop:IsVisible() and select(2, Box(pop)) >= select(4, Box(label)) - 0.6,
    ("%.1f over %.1f"):format(select(2, Box(pop)), select(4, Box(label))))

suite.done()
