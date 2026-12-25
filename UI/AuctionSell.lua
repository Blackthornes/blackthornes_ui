--------------------------------------------------------------------------------
-- UI/AuctionSell.lua: the Sell tab (the new look, 2026-12-15; mockup
-- bui-look-ideas 2-ah-sell).
--
-- Across the top, with Tradeskills loaded: its switches in one row
-- (UI/AuctionReady.lua). Left: a narrow list, Tradeskills' Ready to Sell or
-- our In Your Bags (what the auction house takes, with its count). Then the
-- item picked, its icon and name large, and beside them the small price
-- line (UI/SellGraph.lua, from Tradeskills). Under them Listed Now leads
-- the tab: Price Each in gold, silver and copper columns, sorted by it,
-- and Available; the player's own marked Yours. The price in the post form
-- drops in where it lands, as the one row that glows, with Your Price and
-- how many sell before it. A click on a listing takes its price. Under the
-- list, one strip: Quantity: with Max, Price Each:, Starting Bid: (items
-- only), Duration: in the game's words, Deposit:, then Total: in a fixed
-- column by Post. Over Post, with Tradeskills, its own words when its
-- Ready to Sell checks hold the price back (far under its usual price, a
-- vendor pays more, how far under market the player's own price is); when
-- Post asks first it reads Confirm until the second click.
--
-- An item dropped on the tab, or handed over by the game's own window (its
-- SetPostItem), is picked. Logic/AuctionSelling.lua does the asking and the
-- posting. With Tradeskills a price or count typed is kept as its own for
-- List Next.
--------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local Sell = ns.NewModule("AuctionSell")
local Theme, Glass = ns.Theme, ns.Glass
local Z = Theme.sizes
local S = Theme.S
local Selling, Bags = ns.AuctionSelling, ns.SellBags

local function Window() return ns.AuctionWindow end
local function TS() return ns.Read and ns.Read.Tradeskills end

-- Where things sit, in the mockup's pixels: from the window's top, or
-- from its foot for the strip, so the strip keeps the mockup's room under
-- it whatever the window's height.
local HEADER_LINE = S(100)      -- the line under the tabs
local TOP_MID = S(143)          -- the middle of Tradeskills' row of switches
local TOP_LINE = S(184)         -- the line under that row
Sell.BODY_TOP = S(196)          -- the rail, the item and Listed Now start here
Sell.BODY_TOP_PLAIN = S(110)    -- without the row of switches
local EDGE = S(6)               -- the lines across stop this far from the sides
local RAIL_LEFT, RAIL_WIDTH = S(20), S(580)
local SPLIT_X, SPLIT_FOOT = S(616), S(21)
local MAIN_LEFT, MAIN_RIGHT = S(640), S(20)
Sell.FOOT_LINE = S(171)         -- the line over the strip, up from the foot
Sell.MIDDLE = S(87)             -- the strip's boxes, List Next and your gold
local LABEL_TOP = S(153)        -- the strip's labels, up from the foot to their top

-- The rail.
local RAIL_PAD = S(14)
local RAIL_TITLE_TOP, RAIL_COUNT_TOP = S(10), S(18)
local RAIL_LINE = S(56)
local RAIL_LIST = S(60)
local RAIL_EMPTY_TOP = S(326)

-- The item.
local ICON, ICON_LEFT, ICON_TOP = S(76), S(10), S(4)
local NAME_LEFT, NAME_TOP = S(108), S(20)
local GRAPH_LEFT, GRAPH_TOP = S(940), S(8)

-- Listed Now, from its own left edge.
local LISTED_TOP = S(104)
local ROW = Z.row
local PRICE_RIGHT = S(354)      -- the heading's right; the coins end 34 short
local COIN_INSET, COIN_COLUMN = S(34), S(72)
local COUNT_WIDTH = S(146)
local WORDS_GAP = S(20)
local BEFORE_LEFT = S(660)      -- "2 sell before yours"
local NOTE_DROP = S(120)        -- Nothing found. sits this far under the rows
local EMPTY_TOP = S(520)        -- the words for a list with no rows, on the other tabs

-- The strip.
local BOX_HEIGHT = S(60)
local QUANTITY_BOX = S(110)
local MAX_GAP, MAX_WIDTH, MAX_HEIGHT = S(12), S(96), S(56)
local MONEY_BOX, MONEY_COIN, MONEY_GAP, MONEY_STEP = S(80), S(20), S(6), S(122)
-- The room inside each end of a money box: small, so a narrowed silver or
-- copper box still shows two numbers, and gold three.
local MONEY_PAD = S(10)
local DURATION_WIDTH, DURATION_GAP, DURATION_HEIGHT = S(150), S(10), S(56)
local BLOCK_GAP, MIN_GAP, LEAST_GAP = S(62), S(20), S(8)
local SMALL_BOX = S(56)         -- silver and copper boxes when room is short
local POST_WIDTH, POST_HEIGHT = S(300), S(68)
local TOTAL_LEFT = S(340)       -- Total's column, from Post's left
local TOTAL_GAP = S(60)         -- the least room between Total and Post
local TOTAL_SPARE = S(30)       -- room Total keeps to grow a digit in place
local TOTAL_SIZE = S(45)
local WARNING_GAP = S(30)       -- the least room between Total's label and the words over Post
-- Total's coins: smaller than its numbers and set off them (the mockup's).
Sell.TOTAL_COIN = { size = TOTAL_SIZE * 0.68, room = TOTAL_SIZE * 0.1 }
local STRIP_PAD = S(14)

local function Big(n)
    local fn = rawget(_G, "BreakUpLargeNumbers")
    if type(fn) == "function" then
        local ok, text = pcall(fn, n)
        if ok then return text end
    end
    return tostring(n)
end

-- The game's quality color, poor, rare and epic a lighter shade on the
-- glass (Theme.QualityColor).
local function QualityColor(quality)
    local r, g, b = Theme.QualityColor(quality or 1)
    if r then return r, g, b end
    return Theme.Unpack("text")
end

local function TipLeave()
    local tip = rawget(_G, "GameTooltip")
    if type(tip) == "table" then tip:Hide() end
end

local function HLine(parent)
    return Glass.Etch(parent)
end

--------------------------------------------------------------------------------
-- The rail: In Your Bags, or Tradeskills' Ready to Sell
--------------------------------------------------------------------------------

--- The rail's heading, its count and, when it is empty, its words.
function Sell:RailWords(title, count, empty)
    self.railTitle:SetText(title or "")
    self.railCount:SetText(count and count > 0 and tostring(count) or "")
    self.railEmpty:SetText(empty or "")
    self.railEmpty:SetShown((empty or "") ~= "")
end

--- A list in the rail: under its heading line, down to the line over the
--- strip.
function Sell:PlaceRailList(list)
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", self.rail, "TOPLEFT", 0, -RAIL_LIST)
    list:SetPoint("BOTTOMRIGHT", self.rail, "BOTTOMRIGHT", 0, Sell.FOOT_LINE + Glass.Px(self.rail, 2))
end

--- A button at the rail's foot, at its right, on the strip's middle.
function Sell:PlaceRailFoot(button)
    button:ClearAllPoints()
    button:SetPoint("RIGHT", self.rail, "BOTTOMRIGHT", 0, Sell.MIDDLE)
end

local function SortBags(rows, sort)
    if not sort then return end
    local field = sort.key
    for i, row in ipairs(rows) do row.order = i end
    table.sort(rows, function(a, b)
        local x, y = a[field], b[field]
        if field == "name" then x, y = x or "", y or "" end
        if x == nil and y == nil then return a.order < b.order end
        if x == nil then return false end
        if y == nil then return true end
        if x == y then return a.order < b.order end
        if sort.reverse then return x > y end
        return x < y
    end)
end

function Sell:DrawBags(read)
    local list = self.bags
    if not list then return end
    local rows = read and Bags:Read() or (Bags.rows or Bags:Read())
    local ts = TS()
    local hasValue = ts ~= nil and ts:Present()
    local shown = {}
    for i, row in ipairs(rows) do
        row.value = hasValue and ts:Price(row.itemID) or nil
        shown[i] = row
    end
    SortBags(shown, self.bagSort or { key = "name" })
    list:SetData(shown)
    self:RailWords(L["In Your Bags"], #shown,
        #shown == 0 and L["Nothing in your bags worth listing right now."] or nil)
end

-- A bag row: the icon, the name (wrapping) and the count at the right;
-- under the name, Tradeskills' value each when it knows one.
local BAG_ROW, BAG_LINE, BAG_TOP = S(50), S(30), S(12)
local BAG_TOP_TWO = S(6)        -- the name's top when a value line sits under it
local BAG_VALUE_MID = S(19)     -- the value line's middle, up from the row's foot
local BAG_TEXT, BAG_COUNT = S(70), S(90)
local BAG_VALUE = S(18)         -- what a value line adds to the row

local function BagNameWidth(width)
    return math.max(S(80), width - BAG_TEXT - BAG_COUNT)
end

local function MakeBag(row)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetSize(Z.icon, Z.icon)
    holder:SetPoint("LEFT", row, "LEFT", S(17), 0)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", Glass.Pixel(holder), -Glass.Pixel(holder))
    icon:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -Glass.Pixel(holder), Glass.Pixel(holder))
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.edge = Glass.IconEdges(holder)
    row.icon = icon
    local name = Glass.Text(row, Z.fontRow, "text")
    name:SetPoint("TOPLEFT", row, "TOPLEFT", BAG_TEXT, -BAG_TOP)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(true)
    row.name = name
    local count = Glass.Text(row, Z.fontHeading, "muted")
    count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -RAIL_PAD, -BAG_TOP)
    count:SetJustifyH("RIGHT")
    row.count = count
    local detail = Glass.Text(row, Z.fontSmall, "muted")
    detail:SetJustifyH("LEFT")
    row.detail = detail
end

local function FillBag(row, data)
    local list = row.owner
    row.icon:SetTexture(data.icon)
    row.edge:SetQuality(data.quality)
    row.name:SetWidth(BagNameWidth(list:RowWidth()))
    row.name:SetText(data.name or "")
    row.name:SetTextColor(QualityColor(data.quality))
    row.count:SetText(Big(data.count or 0))
    row.count:SetTextColor(Theme.Unpack(row.isPicked and "accentHi" or "muted"))
    -- With a value line: the name a little higher, the value by the foot.
    local top = data.value and BAG_TOP_TWO or BAG_TOP
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", BAG_TEXT, -top)
    row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -RAIL_PAD, -top)
    row.detail:SetText(Glass.Coins(data.value) or "")
    row.detail:ClearAllPoints()
    row.detail:SetPoint("LEFT", row, "BOTTOMLEFT", BAG_TEXT, BAG_VALUE_MID)
end

local function BagEnter(row, data)
    local tip = rawget(_G, "GameTooltip")
    if type(tip) ~= "table" then return end
    tip:SetOwner(row, "ANCHOR_RIGHT")
    if type(tip.SetBagItem) == "function" and data.bag then
        pcall(tip.SetBagItem, tip, data.bag, data.slot)
    elseif type(tip.SetHyperlink) == "function" and data.link then
        pcall(tip.SetHyperlink, tip, data.link)
    end
    tip:Show()
end

--------------------------------------------------------------------------------
-- Listed Now
--------------------------------------------------------------------------------

--- The listings with your price dropped in where it lands: after every
--- listing at your price or under it. Your row says how many of the others
--- sell before it. Nothing to drop in while searching, with no item or no
--- price.
function Sell.ListedRows(listings, price, quantity, searching)
    local rows = {}
    listings = type(listings) == "table" and listings or {}
    local yours
    if not searching and type(price) == "number" and price > 0 then
        local before, after = 0, 0
        for i, row in ipairs(listings) do
            if row.price and not row.bidOnly and row.price <= price then
                after = i
                -- Only others' units count: a level can hold some of yours.
                if not row.mine then
                    before = before + math.max(0, (row.count or 0) - (row.mineCount or 0))
                end
            end
        end
        yours = { yours = true, price = price, count = quantity or 0, before = before }
        for i, row in ipairs(listings) do
            rows[#rows + 1] = row
            if i == after then rows[#rows + 1] = yours end
        end
        if after == 0 then table.insert(rows, 1, yours) end
    else
        for i, row in ipairs(listings) do rows[i] = row end
    end
    return rows, yours
end

-- Money in three columns, each lined up on its right edge.
local function NewCoins(row, size)
    local coins = {}
    for i = 1, 3 do
        local text = Glass.Text(row, size or Z.fontRow, "text")
        text:SetJustifyH("RIGHT")
        coins[i] = text
    end
    return coins
end
local function MakeCoins(row, size) row.coins = NewCoins(row, size) end

--- A second or third money column on a row: its coins (Sell.NewCoins)
--- show `copper` in `cell`, `trim` columns left off at the right.
function Sell.CoinsIn(coins, cell, copper, trim, key)
    local parts = { Glass.CoinColumns(copper, key) }
    for i, text in ipairs(coins) do
        text:ClearAllPoints()
        text:SetPoint("RIGHT", cell, "RIGHT", -((3 - i) - (trim or 0)) * COIN_COLUMN, 0)
        text:SetText(parts[i] or "")
    end
end

--- The coin columns no row uses at the right (no copper anywhere, or whole
--- gold everywhere): left off, so the numbers end under their heading.
--- `field`: the row's key for the money, or a function that gives it;
--- `fallback`: the key that shows when a row has no `field`.
function Sell.CoinTrim(rows, field, fallback)
    local trim = 2
    for _, row in ipairs(rows) do
        local copper
        if type(field) == "function" then
            copper = field(row)
        else
            copper = row[field] or (fallback and row[fallback]) or nil
        end
        if type(copper) == "number" and copper > 0 then
            if copper % 100 ~= 0 then return 0 end
            if copper % 10000 ~= 0 then trim = 1 end
        end
    end
    return trim
end

local function MakeListed(row)
    MakeCoins(row)
    local before = Glass.Text(row, Z.fontRow, "accentHi")
    before:SetJustifyH("LEFT")
    row.before = before

    -- Your price glows: a bronze wash fading across and a gold left edge.
    local wash = row:CreateTexture(nil, "BACKGROUND", nil, 3)
    wash:SetPoint("TOPLEFT", row, "TOPLEFT")
    wash:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT")
    Glass.Horizontal(wash, "yoursFrom", "yoursMid")
    local rest = row:CreateTexture(nil, "BACKGROUND", nil, 3)
    rest:SetPoint("TOPLEFT", wash, "TOPRIGHT")
    rest:SetPoint("BOTTOMLEFT", wash, "BOTTOMRIGHT")
    Glass.Horizontal(rest, "yoursMid", "yoursTo")
    local edge = row:CreateTexture(nil, "BORDER", nil, 3)
    edge:SetPoint("TOPLEFT", row, "TOPLEFT")
    edge:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT")
    edge:SetWidth(Glass.Px(row, 4))
    Glass.Vertical(edge, "goldLight", "goldDeep")
    row.glow = { wash, rest, edge }
    local function Split(self)
        local width = self:GetWidth() or 0
        wash:SetWidth(math.max(0.01, width * 0.40))
        rest:SetWidth(math.max(0.01, width * 0.35))
    end
    row:HookScript("OnSizeChanged", Split)
    Split(row)
end

-- A row may set its own coinInset and coinColumn (the Buy tab's results).
local function PlaceCoins(row)
    local cell = row.cells.price
    local inset, column = row.coinInset or COIN_INSET, row.coinColumn or COIN_COLUMN
    if row.coinsInset == inset and row.coinsColumn == column then return end
    row.coinsInset, row.coinsColumn = inset, column
    for i, text in ipairs(row.coins) do
        text:ClearAllPoints()
        -- Copper first from the right, then silver, then gold.
        text:SetPoint("RIGHT", cell, "RIGHT", -(inset + (3 - i) * column), 0)
    end
end

local function FillListed(row, data)
    PlaceCoins(row)
    local g, s, c = Glass.CoinColumns(data.price)
    row.coins[1]:SetText(g or "")
    row.coins[2]:SetText(s or "")
    row.coins[3]:SetText(c or "")
    local yours = data.yours == true
    for _, tex in ipairs(row.glow) do tex:SetShown(yours) end
    row.cells.count:SetText(yours and (data.count > 0 and Big(data.count) or "") or Big(data.count or 0))
    row.cells.count:SetTextColor(Theme.Unpack(yours and "accentHi" or "text"))
    local words = row.cells.words
    words:SetWordWrap(false)
    if yours then
        words:SetText(L["Your Price"])
        words:SetTextColor(Theme.Unpack("accentHi"))
        -- before is nil when the rows end before yours: how many is not known.
        local text = data.before == nil and "" or data.before > 0 and L.Format("%d sell before yours", data.before)
            or data.tie or L["Yours sells first"]
        row.before:SetText(text)
        local start = math.max(BEFORE_LEFT, PRICE_RIGHT + COUNT_WIDTH + WORDS_GAP + (words:GetStringWidth() or 0) + S(24))
        row.before:ClearAllPoints()
        row.before:SetPoint("LEFT", row, "LEFT", start, 0)
        row.before:Show()
    else
        words:SetText((data.mine or (data.mineCount or 0) > 0) and L["Yours"] or "")
        words:SetTextColor(Theme.Unpack("muted"))
        row.before:Hide()
    end
end

--- Price Each in its three columns: `copper` in gold, silver and copper,
--- or all in the one Theme color `key`.
function Sell.FillCoins(row, copper, key)
    PlaceCoins(row)
    local g, s, c = Glass.CoinColumns(copper, key)
    row.coins[1]:SetText(g or "")
    row.coins[2]:SetText(s or "")
    row.coins[3]:SetText(c or "")
end

Sell.NewCoins, Sell.MakeCoins, Sell.MakeListed, Sell.FillListed = NewCoins, MakeCoins, MakeListed, FillListed
Sell.LISTED_ROW, Sell.LISTED_TOP, Sell.NOTE_DROP = ROW, LISTED_TOP, NOTE_DROP

--- Listed Now, the same table on Sell and Buy: Price Each in coin columns
--- (the sorted heading), Available, then words. opts: onClick, fill (in
--- place of the Sell rows' own), make (more parts on each row), extra
--- (columns after Price Each, such as the percent), columns (in place of
--- Available and the words), priceLabel (in place of Price Each), clip
--- (false: only whole rows, none cut at the foot).
function Sell.NewListed(parent, opts)
    opts = opts or {}
    local columns = {
        { key = "price", label = opts.priceLabel or L["Price Each"], width = PRICE_RIGHT - Z.rowPad, align = "RIGHT" },
    }
    for _, column in ipairs(opts.extra or {}) do columns[#columns + 1] = column end
    for _, column in ipairs(opts.columns or {
        { key = "count", label = L["Available"], width = COUNT_WIDTH, align = "RIGHT" },
        { key = "gap", label = "", width = WORDS_GAP },
        { key = "words", label = "" },
    }) do
        columns[#columns + 1] = column
    end
    local list = Glass.List(parent, {
        columns = columns,
        rowHeight = ROW,
        clip = opts.clip ~= false,
        thinBar = true,
        make = function(row, list)
            MakeListed(row)
            if opts.make then opts.make(row, list) end
        end,
        fill = opts.fill or FillListed,
        onClick = opts.onClick,
        onEnter = opts.onEnter,
        onLeave = opts.onLeave,
        onScrollEnd = opts.onScrollEnd,
    })
    list:SetSort("price", false)
    return list
end

--- Where Nothing found. or Searching sits: centred under the rows.
function Sell:DrawListedNote(text, rows)
    local note = self.listedNote
    note:SetText(text or "")
    note:SetShown((text or "") ~= "")
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", self.listed.body, "TOPLEFT", 0, -(rows * ROW + NOTE_DROP))
    note:SetPoint("TOPRIGHT", self.listed.body, "TOPRIGHT", 0, -(rows * ROW + NOTE_DROP))
end

function Sell:DrawListings()
    local list = self.listed
    if not list then return end
    if not Selling.item then
        list:SetData({})
        self:DrawListedNote(nil, 0)
        return
    end
    local searching = Selling.state == "waiting"
    local listings = not searching and Selling:Listings() or {}
    local rows = Sell.ListedRows(listings, Selling.price, Selling.quantity, searching)
    list:SetData(rows)
    local note
    if searching then
        note = L["Searching"]
    elseif #(listings or {}) == 0 then
        note = L["Nothing found."]
    end
    self:DrawListedNote(note, #rows)
end

--------------------------------------------------------------------------------
-- The strip
--------------------------------------------------------------------------------

local function Block(parent, label)
    local block = CreateFrame("Frame", nil, parent)
    block:SetHeight(BOX_HEIGHT)
    local text = Glass.Text(block, Z.fontHeading, "label")
    text:SetPoint("TOPLEFT", block, "BOTTOMLEFT", 0, LABEL_TOP - Sell.MIDDLE + BOX_HEIGHT / 2)
    text:SetText(label)
    block.label = text
    return block
end

Sell.Block, Sell.HLine = Block, HLine
-- The strip's sizes, for the other tabs' strips.
Sell.STRIP = {
    BOX_HEIGHT = BOX_HEIGHT, QUANTITY_BOX = QUANTITY_BOX, MAX_GAP = MAX_GAP, MAX_WIDTH = MAX_WIDTH,
    MAX_HEIGHT = MAX_HEIGHT, BLOCK_GAP = BLOCK_GAP, POST_WIDTH = POST_WIDTH, POST_HEIGHT = POST_HEIGHT,
    TOTAL_LEFT = TOTAL_LEFT, TOTAL_GAP = TOTAL_GAP, TOTAL_SIZE = TOTAL_SIZE, STRIP_PAD = STRIP_PAD,
    MONEY = { box = MONEY_BOX, height = BOX_HEIGHT, coin = MONEY_COIN, coinGap = MONEY_GAP,
        step = MONEY_STEP, size = Z.fontRow, pad = MONEY_PAD },
}

--- Total:, large, in its column left of the strip's big `button`. The money
--- goes on `block.text`; block:Fit() then moves money wider than the column
--- (a Total in the thousands of gold) left instead of under the button.
function Sell.NewTotal(parent, button)
    local block = Block(parent, L["Total:"])
    local text = Glass.Text(block, TOTAL_SIZE, "text")
    text:SetPoint("LEFT", block, "LEFT", 0, 0)
    block.text = text
    function block:Fit()
        local need = math.ceil(math.max(self.label:GetStringWidth() or 0, text:GetStringWidth() or 0)) + TOTAL_GAP
        local left = math.max(TOTAL_LEFT, need)
        if left == self.left then return end
        self.left = left
        self:ClearAllPoints()
        self:SetPoint("LEFT", button, "LEFT", -left, 0)
        self:SetWidth(left - TOTAL_GAP)
    end
    block:Fit()
    return block
end

--- The lines of a tab in this look: across under the tabs and, with `row`,
--- under a row of its own; down at `split` (from the page's left); and over
--- the foot, in two parts with a split.
function Sell.NewLines(page, split, row)
    local function Across(y)
        local line = Glass.Etch(page)
        line:SetPoint("TOPLEFT", page, "TOPLEFT", EDGE, -y)
        line:SetPoint("TOPRIGHT", page, "TOPRIGHT", -EDGE, -y)
    end
    local function Foot(left, right)
        local line = HLine(page)
        line:SetPoint("TOPLEFT", page, "BOTTOMLEFT", left, Sell.FOOT_LINE)
        line:SetPoint("TOPRIGHT", page, right and "BOTTOMLEFT" or "BOTTOMRIGHT", right or -MAIN_RIGHT, Sell.FOOT_LINE)
    end
    Across(HEADER_LINE)
    if row then Across(Sell.BODY_TOP) end
    if split then
        local down = Glass.Etch(page, true)
        down:SetPoint("TOPLEFT", page, "TOPLEFT", split, -(row and Sell.BODY_TOP or HEADER_LINE))
        down:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", split, SPLIT_FOOT)
        Foot(MAIN_RIGHT, split - S(16))
        Foot(split + MAIN_RIGHT)
    else
        Foot(MAIN_RIGHT)
    end
end

--- Words for a list with no rows (Searching, or nothing in it): larger,
--- in the middle between `left` and `right`.
function Sell.CenterEmpty(list, page, left, right)
    local empty = list.empty
    Theme.Font(empty, Z.fontTab, "muted")
    empty:SetJustifyH("CENTER")
    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", page, "TOPLEFT", left, -EMPTY_TOP)
    empty:SetPoint("TOPRIGHT", page, "TOPLEFT", right, -EMPTY_TOP)
end

function Sell:BuildStrip(page)
    local strip = CreateFrame("Frame", nil, page)
    strip:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", MAIN_LEFT, 0)
    strip:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -MAIN_RIGHT, 0)
    strip:SetHeight(Sell.FOOT_LINE)
    self.strip = strip
    local line = HLine(strip)
    line:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, 0)
    line:SetPoint("TOPRIGHT", strip, "TOPRIGHT", 0, 0)

    -- Quantity: with Max.
    local quantity = Block(strip, L["Quantity:"])
    local box = Glass.Input(quantity, { numeric = true, width = QUANTITY_BOX, height = BOX_HEIGHT, size = Z.fontRow })
    box:SetPoint("LEFT", quantity, "LEFT", 0, 0)
    box:SetMaxLetters(6)
    box:SetScript("OnTextChanged", function(self, byPlayer)
        if byPlayer then
            Selling:SetQuantity(tonumber(self:GetText()) or 0)
            Sell:KeepSoon("quantity")
        end
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    local max = Glass.Button(quantity, L["Max"], {
        width = MAX_WIDTH, height = MAX_HEIGHT,
        onClick = function()
            Selling:Max()
            Sell:FillForm()
        end,
    })
    max:SetPoint("LEFT", box, "RIGHT", MAX_GAP, 0)
    quantity:SetWidth(QUANTITY_BOX + MAX_GAP + MAX_WIDTH)
    quantity.content = quantity:GetWidth()
    self.quantityRow, self.quantityBox, self.maxButton = quantity, box, max

    local moneyOpts = { box = MONEY_BOX, height = BOX_HEIGHT, coin = MONEY_COIN, coinGap = MONEY_GAP,
        step = MONEY_STEP, size = Z.fontRow, pad = MONEY_PAD }

    -- Price Each:
    local priceRow = Block(strip, L["Price Each:"])
    local price = Glass.MoneyInput(priceRow, moneyOpts)
    price:SetPoint("LEFT", priceRow, "LEFT", 0, 0)
    price.OnChange = function(copper)
        Selling:SetPrice(copper, true)
        Sell:KeepSoon("price")
    end
    priceRow:SetWidth(price:GetWidth())
    priceRow.content = price:GetWidth()
    self.priceRow, self.price = priceRow, price

    -- Starting Bid: (items only).
    local bidRow = Block(strip, L["Starting Bid:"])
    local bid = Glass.MoneyInput(bidRow, moneyOpts)
    bid:SetPoint("LEFT", bidRow, "LEFT", 0, 0)
    bid.OnChange = function(copper) Selling:SetBid(copper) end
    bidRow:SetWidth(bid:GetWidth())
    bidRow.content = bid:GetWidth()
    self.bidRow, self.bid = bidRow, bid

    -- Duration: in the game's words, the one picked bronze.
    local durationRow = Block(strip, L["Duration:"])
    self.durationButtons = {}
    local x = 0
    for _, d in ipairs(Selling:Durations()) do
        local button = Glass.Button(durationRow, d.label, {
            width = DURATION_WIDTH, height = DURATION_HEIGHT,
            onClick = function() Selling:SetDuration(d.value) end,
        })
        button:SetPoint("LEFT", durationRow, "LEFT", x, 0)
        button.value = d.value
        x = x + DURATION_WIDTH + DURATION_GAP
        self.durationButtons[#self.durationButtons + 1] = button
    end
    durationRow:SetWidth(math.max(1, x - DURATION_GAP))
    self.durationRow = durationRow

    local depositRow = Block(strip, L["Deposit:"])
    local deposit = Glass.Text(depositRow, Z.fontRow, "text")
    deposit:SetPoint("LEFT", depositRow, "LEFT", 0, 0)
    depositRow:SetWidth(S(160))
    self.depositRow, self.deposit = depositRow, deposit

    local post = Glass.Button(strip, L["Post"], {
        main = true, width = POST_WIDTH, height = POST_HEIGHT, size = S(27),
        onClick = function() Selling:Post() end,
    })
    post:SetPoint("RIGHT", strip, "BOTTOMRIGHT", -STRIP_PAD, Sell.MIDDLE)
    self.postButton = post

    -- Over Post, on the labels' line: Tradeskills' words when its checks
    -- hold the price back.
    local warning = Glass.Text(strip, Z.fontHeading, "warn")
    warning:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT", -STRIP_PAD, LABEL_TOP)
    warning:SetJustifyH("RIGHT")
    warning:SetWordWrap(false)
    warning:Hide()
    self.warning = warning

    local totalRow = Block(strip, L["Total:"])
    totalRow:SetWidth(TOTAL_LEFT - TOTAL_GAP)
    totalRow:SetPoint("LEFT", post, "LEFT", -TOTAL_LEFT, 0)
    local total = Glass.Text(totalRow, TOTAL_SIZE, "text")
    total:SetPoint("LEFT", totalRow, "LEFT", 0, 0)
    self.totalRow, self.total = totalRow, total
end

--- How far Total starts from Post's left: its own column, or further
--- left for money wider than the column. Also returns the least it needs.
function Sell:TotalLeft()
    local label = self.totalRow.label:GetStringWidth() or 0
    local need = math.ceil(math.max(label, self.total:GetStringWidth() or 0)) + TOTAL_GAP
    -- The words over Post keep clear of Total's label.
    if self.warning:IsShown() then
        local words = self.warning:GetStringWidth() or 0
        need = math.max(need, math.ceil(words + WARNING_GAP + label - POST_WIDTH))
    end
    return math.max(TOTAL_LEFT, need), need
end

--- Lays the strip's blocks left to right; Starting Bid only for an item.
--- When they would run into Total, the gaps close up.
function Sell:LayoutForm()
    local item = Selling.item
    local withBid = item ~= nil and not item.commodity
    self.bidRow:SetShown(withBid)
    local blocks = { self.quantityRow, self.priceRow }
    if withBid then blocks[#blocks + 1] = self.bidRow end
    blocks[#blocks + 1] = self.durationRow
    blocks[#blocks + 1] = self.depositRow
    -- Deposit is as wide as its money.
    self.depositRow.content = math.max(S(100), math.ceil(self.deposit:GetStringWidth() or 0))
    -- Duration's buttons take their full width when there is room, and
    -- come down to their words when Starting Bid needs the room.
    self:SizeDurations(DURATION_WIDTH)
    self.priceRow.content = self.price:Lay()
    self.bidRow.content = self.bid:Lay()
    local totalLeft, totalNeed = self:TotalLeft()
    local function Widths()
        local used = 0
        for _, block in ipairs(blocks) do
            -- As wide as its boxes, or its label when that is longer, so a
            -- long German or Russian label never runs over the next block.
            local width = math.max(block.content or 0, math.ceil(block.label:GetStringWidth() or 0))
            block:SetWidth(width)
            block.label:SetWidth(width)
            used = used + width
        end
        return (self.strip:GetWidth() or 0) - STRIP_PAD - POST_WIDTH - totalLeft - STRIP_PAD - used
    end
    -- One gap between each two blocks and one before Total, all the same.
    local gaps = #blocks
    local room = Widths()
    -- Short of the full gaps (Starting Bid, long words, a gold deposit):
    -- Total moves toward Post first, as far as its money allows with room
    -- to grow a digit, so typing a price doesn't move the boxes.
    local least = totalNeed + TOTAL_SPARE
    if room < BLOCK_GAP * gaps and totalLeft > least then
        totalLeft = totalLeft - math.min(BLOCK_GAP * gaps - room, totalLeft - least)
        room = Widths()
    end
    -- Still short: the silver and copper boxes narrow (they hold two
    -- numbers), then the Duration buttons come down toward their words.
    if room < BLOCK_GAP * gaps then
        self.priceRow.content = self.price:Lay(SMALL_BOX)
        self.bidRow.content = self.bid:Lay(SMALL_BOX)
        room = Widths()
    end
    if room < MIN_GAP * gaps then
        self:SizeDurations(DURATION_WIDTH - (MIN_GAP * gaps - room) / #self.durationButtons)
        room = Widths()
    end
    self.totalRow:ClearAllPoints()
    self.totalRow:SetPoint("LEFT", self.postButton, "LEFT", -totalLeft, 0)
    self.totalRow:SetWidth(totalLeft - TOTAL_GAP)
    self.totalLeft = totalLeft
    local gap = math.max(LEAST_GAP, math.min(BLOCK_GAP, room / gaps))
    local x = STRIP_PAD
    for _, block in ipairs(blocks) do
        block:ClearAllPoints()
        block:SetPoint("LEFT", self.strip, "BOTTOMLEFT", x, Sell.MIDDLE)
        x = x + (block:GetWidth() or 0) + gap
    end
end

--- Sizes the three Duration buttons to `width` each, never under their
--- longest words.
function Sell:SizeDurations(width)
    local need = 0
    for _, button in ipairs(self.durationButtons) do
        need = math.max(need, (button.label:GetStringWidth() or 0) + 2 * S(18))
    end
    width = math.floor(math.max(need, math.min(DURATION_WIDTH, width)) + 0.5)
    local x = 0
    for _, button in ipairs(self.durationButtons) do
        button.fixedWidth = width
        button:SetWidth(width)
        button:ClearAllPoints()
        button:SetPoint("LEFT", self.durationRow, "LEFT", x, 0)
        x = x + width + DURATION_GAP
    end
    self.durationRow.content = math.max(1, x - DURATION_GAP)
end

-- Does a money input hold the keyboard while showing `copper`? Then the
-- player is typing it. A focused input showing anything else lets go of
-- the keyboard, so it can be written.
local function TypingMoney(input, copper)
    local focused = false
    for _, b in ipairs(input.boxes) do focused = focused or b:HasFocus() end
    if not focused then return false end
    if (input:GetCopper() or 0) == (copper or 0) then return true end
    for _, b in ipairs(input.boxes) do
        if b:HasFocus() then b:ClearFocus() end
    end
    return false
end

--- Puts the values into the boxes. A box the player is typing in keeps it;
--- any other change (another item, Max, a listing clicked, a listing gone
--- up) is written in, so the boxes always show what Post sends.
function Sell:FillForm()
    if not self.strip then return end
    local box = self.quantityBox
    local quantity = Selling.quantity or 0
    local typing = box:HasFocus() and (tonumber(box:GetText()) or 0) == quantity
    if not typing then
        if box:HasFocus() then box:ClearFocus() end
        box:SetText(Selling.item and quantity > 0 and tostring(quantity) or "")
    end
    if not TypingMoney(self.price, Selling.price) then
        if Selling.item and Selling.price then self.price:SetCopper(Selling.price) else self.price:Clear() end
    end
    if not TypingMoney(self.bid, Selling.bid) then
        if Selling.bid then self.bid:SetCopper(Selling.bid) else self.bid:Clear() end
    end
    self:DrawForm()
end

--- The parts that follow from the values: duration, deposit, total, Post,
--- and where your price lands in Listed Now.
function Sell:DrawForm()
    if not self.strip then return end
    local duration = Selling:Duration()
    for _, button in ipairs(self.durationButtons) do button:SetPicked(button.value == duration) end
    local deposit = Selling.item and Selling:Deposit()
    self.deposit:SetText(deposit and (Glass.Coins(deposit) or "") or "")
    -- A deposit that grew to gold (a longer post, more of it) takes its
    -- room from the gaps before it runs into Total.
    local need = math.max(S(100), math.ceil(self.deposit:GetStringWidth() or 0))
    local total = Selling.item and Selling:Total()
    self.total:SetText(total and (Glass.Coins(total, Sell.TOTAL_COIN) or "") or "")
    local warned = self:DrawWarning()
    self.postButton:SetLabel(Selling:Armed() and L["Confirm"] or L["Post"])
    -- So does a Total that would reach Post: it moves left. Words over
    -- Post that came, went or changed are laid out again too, so a long
    -- line gone gives its room back.
    local _, totalNeed = self:TotalLeft()
    if warned or need ~= self.depositRow.content or totalNeed > (self.totalLeft or TOTAL_LEFT) then
        self:LayoutForm()
    end
    if Selling:CanPost() then self.postButton:Enable() else self.postButton:Disable() end
    if Selling.item then self.maxButton:Enable() else self.maxButton:Disable() end
    ns.SellGraph:SetYourPrice(Selling.item and Selling.price)
    self:DrawListings()
end

--- Tradeskills' words over Post for the form's price. True when their
--- width changed (they came, went or changed).
function Sell:DrawWarning()
    local ts = TS()
    local words = ts and ts.GuardWords and ts:GuardWords(Selling:Guard()) or nil
    local before = self.warning:IsShown() and math.ceil(self.warning:GetStringWidth() or 0) or 0
    self.warning:SetText(words or "")
    self.warning:SetShown(words ~= nil)
    local after = words and math.ceil(self.warning:GetStringWidth() or 0) or 0
    return before ~= after
end

function Sell:DrawItem()
    if not self.strip then return end
    local item = Selling.item
    -- The new item's words first, so it is laid out for them, not the
    -- last one's.
    self:DrawWarning()
    self.holder:SetShown(item ~= nil)
    self.name:SetShown(item ~= nil)
    if item then
        self.icon:SetTexture(item.icon)
        self.iconEdge:SetQuality(item.quality)
        self.name:SetText(item.name or "")
        self.name:SetTextColor(QualityColor(item.quality))
    end
    self:LayoutForm()
    ns.SellGraph:SetItem(item)
    self:FillForm()
    if self.bags and self.bags:IsShown() then self.bags:Refresh() end
    if ns.AuctionReady.shown and ns.AuctionReady.list then ns.AuctionReady.list:Refresh() end
end

--- A price or count the player typed is kept as Tradeskills' own for the
--- item this visit, so its List and List Next use it (a moment after the
--- last key, so it is told once).
function Sell:KeepSoon(what)
    local item = Selling.item
    local ts = TS()
    if not (item and ts and ts:HasSell()) then return end
    self.keep = self.keep or {}
    self.keep[what] = item.itemID
    ns.Coalesce("auctionSell.keep", 0.4, function()
        local keep = Sell.keep or {}
        Sell.keep = nil
        local now = Selling.item
        if not now then return end
        if keep.price == now.itemID then ts:KeepPrice(now.itemID, Selling.price, now.commodity) end
        if keep.quantity == now.itemID then ts:KeepQuantity(now.itemID, Selling.quantity, Selling:Available()) end
    end)
end

--------------------------------------------------------------------------------
-- Building the page
--------------------------------------------------------------------------------

--- An item let go over the tab is picked.
function Sell:Drop()
    local cursor = rawget(_G, "C_Cursor")
    local loc = cursor and type(cursor.GetCursorItem) == "function" and cursor.GetCursorItem()
    if not loc then return end
    ns.CallGlobal("ClearCursor")
    Sell:PickFromGame(loc)
end

function Sell:Build(page)
    self.page = page
    local function Drop() Sell:Drop() end

    local header = HLine(page)
    header:SetPoint("TOPLEFT", page, "TOPLEFT", EDGE, -HEADER_LINE)
    header:SetPoint("TOPRIGHT", page, "TOPRIGHT", -EDGE, -HEADER_LINE)

    -- Tradeskills' row of switches (UI/AuctionReady.lua fills it).
    local top = CreateFrame("Frame", nil, page)
    top:SetHeight(Z.switchRow)
    top:SetPoint("LEFT", page, "TOPLEFT", 0, -TOP_MID)
    top:SetPoint("RIGHT", page, "TOPRIGHT", 0, -TOP_MID)
    self.top = top
    local topLine = HLine(page)
    topLine:SetPoint("TOPLEFT", page, "TOPLEFT", EDGE, -TOP_LINE)
    topLine:SetPoint("TOPRIGHT", page, "TOPRIGHT", -EDGE, -TOP_LINE)
    self.topLine = topLine

    -- Everything under it, moved up when there is no row of switches.
    local body = CreateFrame("Frame", nil, page)
    body:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    self.body = body

    -- An item dropped anywhere on the item's side is picked.
    local pane = CreateFrame("Frame", nil, body)
    pane:SetPoint("TOPLEFT", body, "TOPLEFT", MAIN_LEFT, 0)
    pane:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -MAIN_RIGHT, 0)
    pane:EnableMouse(true)
    pane:SetScript("OnReceiveDrag", Drop)
    pane:SetScript("OnMouseUp", Drop)
    self.pane = pane

    -- The rail.
    local rail = CreateFrame("Frame", nil, body)
    rail:SetPoint("TOPLEFT", body, "TOPLEFT", RAIL_LEFT, 0)
    rail:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", RAIL_LEFT, 0)
    rail:SetWidth(RAIL_WIDTH)
    self.rail = rail
    local title = Glass.Text(rail, Z.fontTab, "text")
    title:SetPoint("TOPLEFT", rail, "TOPLEFT", RAIL_PAD, -RAIL_TITLE_TOP)
    self.railTitle = title
    local count = Glass.Text(rail, Z.fontHeading, "muted")
    count:SetPoint("TOPRIGHT", rail, "TOPRIGHT", -RAIL_PAD, -RAIL_COUNT_TOP)
    count:SetJustifyH("RIGHT")
    self.railCount = count
    local railLine = HLine(rail)
    railLine:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, -RAIL_LINE)
    railLine:SetPoint("TOPRIGHT", rail, "TOPRIGHT", 0, -RAIL_LINE)
    local railFoot = HLine(rail)
    railFoot:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, Sell.FOOT_LINE)
    railFoot:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", 0, Sell.FOOT_LINE)
    local empty = Glass.Text(rail, Z.fontRow, "muted")
    empty:SetPoint("TOPLEFT", rail, "TOPLEFT", S(30), -RAIL_EMPTY_TOP)
    empty:SetPoint("TOPRIGHT", rail, "TOPRIGHT", -S(30), -RAIL_EMPTY_TOP)
    empty:SetJustifyH("CENTER")
    empty:SetWordWrap(true)
    empty:Hide()
    self.railEmpty = empty

    local split = Glass.Etch(body, true)
    split:SetPoint("TOPLEFT", body, "TOPLEFT", SPLIT_X, 0)
    split:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", SPLIT_X, SPLIT_FOOT)

    local bags = Glass.List(rail, {
        noHeading = true,
        columns = {},
        rowHeight = BAG_ROW,
        heightOf = function(data, width)
            local lines = 1
            local measure = Sell.measure
            measure:SetWidth(BagNameWidth(width))
            measure:SetText(data.name or "")
            local ok, n = pcall(measure.GetNumLines, measure)
            if ok and type(n) == "number" and n > 1 then lines = n end
            return BAG_ROW + (lines - 1) * BAG_LINE + (data.value and BAG_VALUE or 0)
        end,
        clip = true,
        make = MakeBag,
        fill = FillBag,
        onClick = function(row, data)
            if ns.CallGlobal("IsModifiedClick") and data.link then
                ns.CallGlobal("HandleModifiedItemClick", data.link)
                return
            end
            Sell:Pick(data)
        end,
        onEnter = BagEnter,
        onLeave = TipLeave,
    })
    self.measure = Glass.Text(rail, Z.fontRow, "text")
    self.measure:SetAlpha(0)
    self.measure:SetWordWrap(true)
    self.measure:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, 0)
    self:PlaceRailList(bags)
    bags:SetPicked(function(data) return Selling.item ~= nil and Selling.item.key == data.key end)
    self.bags = bags

    -- The item picked: its icon and name, large.
    local holder = CreateFrame("Button", nil, body)
    holder:SetSize(ICON, ICON)
    holder:SetPoint("TOPLEFT", body, "TOPLEFT", MAIN_LEFT + ICON_LEFT, -ICON_TOP)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", Glass.Pixel(holder), -Glass.Pixel(holder))
    icon:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -Glass.Pixel(holder), Glass.Pixel(holder))
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    self.iconEdge = Glass.IconEdges(holder)
    holder:SetScript("OnReceiveDrag", Drop)
    holder:SetScript("OnClick", Drop)
    self.holder, self.icon = holder, icon
    local name = Glass.Text(body, Z.fontItem, "text")
    name:SetPoint("TOPLEFT", body, "TOPLEFT", MAIN_LEFT + NAME_LEFT, -NAME_TOP)
    name:SetWidth(GRAPH_LEFT - NAME_LEFT - S(40))
    name:SetJustifyH("LEFT")
    name:SetWordWrap(true)
    self.name = name

    -- The small price line by the name (with Tradeskills).
    ns.SellGraph:Build(body, Drop)
    ns.SellGraph.frame:SetPoint("TOPLEFT", body, "TOPLEFT", MAIN_LEFT + GRAPH_LEFT, -GRAPH_TOP)

    -- Listed Now.
    local listed = Sell.NewListed(body, {
        make = function(row) row:SetScript("OnReceiveDrag", Drop) end,
        onClick = function(row, data)
            -- Your own row, or a bid-only listing (its price is a bid):
            -- never a price to take.
            if data.yours or not data.price or data.bidOnly then return end
            -- Taken, not typed: Post's guard still asks about it.
            Selling:SetPrice(data.price, true, false)
            Sell:FillForm()
        end,
    })
    listed:SetPoint("TOPLEFT", body, "TOPLEFT", MAIN_LEFT, -LISTED_TOP)
    listed:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -MAIN_RIGHT, Sell.FOOT_LINE + Glass.Px(page, 2))
    self.listed = listed
    local note = Glass.Text(listed.body, Z.fontTab, "muted")
    note:SetJustifyH("CENTER")
    note:Hide()
    self.listedNote = note

    self:BuildStrip(page)
    ns.AuctionReady:Build(page)
    self:DrawItem()
end

--- The row of switches shows with Tradeskills' Ready to Sell; without it,
--- everything moves up into its room.
function Sell:LayBody(withTop)
    self.top:SetShown(withTop)
    self.topLine:SetShown(withTop)
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", self.page, "TOPLEFT", 0, -(withTop and Sell.BODY_TOP or Sell.BODY_TOP_PLAIN))
    self.body:SetPoint("BOTTOMRIGHT", self.page, "BOTTOMRIGHT", 0, 0)
end

function Sell:Pick(row)
    Selling:Pick(row)
end

--- Picks the item at an ItemLocation (dropped on the tab, or from the
--- game's own window).
function Sell:PickFromGame(location)
    if type(location) ~= "table" then return end
    local bag, slot
    if type(location.GetBagAndSlot) == "function" then
        local ok, b, s = pcall(location.GetBagAndSlot, location)
        if ok then bag, slot = b, s end
    end
    local window = Window()
    if window.frame and window.frame:IsShown() and window.current ~= "sell" then window:SelectTab("sell") end
    Bags:Read()
    local row = bag and Bags:At(bag, slot)
    if row then
        Selling:Pick(row)
        self:DrawBags(false)
    end
end

--- Tradeskills' Ready to Sell stands in for In Your Bags when it is loaded.
function Sell:ShowsReady()
    local ready = ns.AuctionReady
    if not ready:Active() then return false end
    ready:Build(self.page)
    return ready.built == true
end

function Sell:Show()
    local ready = self:ShowsReady()
    self:LayBody(ready)
    self.bags:SetShown(not ready)
    if ready then
        Bags:Forget()
        ns.AuctionReady:Show()
    else
        ns.AuctionReady:Hide()
        self:DrawBags(true)
    end
    self:DrawItem()
end

function Sell:Hide()
    TipLeave()
    ns.SellGraph:HoverStop()
    ns.AuctionReady:Hide()
end

function Sell:OnLoad()
    Selling.OnChange = function(what)
        if not Window():Showing("sell") then return end
        if what == "item" then
            Sell:DrawItem()
        elseif what == "listings" then
            Sell:FillForm()
            ns.SellGraph:RefreshSoon()
        elseif what == "bags" then
            if ns.AuctionReady.shown then ns.AuctionReady.list:Refresh() else Sell:DrawBags(false) end
        else
            Sell:FillForm()
        end
    end
    local function BagsChanged()
        ns.Coalesce("auctionSell.bags", 0.2, function()
            if not Window():Showing("sell") then return end
            -- Ready to Sell needs the bags only when a row is picked.
            if ns.AuctionReady.shown then Bags:Forget() else Sell:DrawBags(true) end
        end)
    end
    ns.RegisterEvent("BAG_UPDATE_DELAYED", BagsChanged)
    ns.RegisterEvent("BAG_UPDATE", BagsChanged)
end

Window():RegisterTab("sell", {
    order = 2,
    label = L["Sell"],
    build = function(page) Sell:Build(page) end,
    show = function() Sell:Show() end,
    hide = function() Sell:Hide() end,
})
