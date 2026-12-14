-- Potential Sale Total drops when the player posts with our own Post
-- button (or the wheel's PostTurn). Tradeskills' counter "does not change
-- as you post items": a listing's worth moves from the list into
-- SaleTotal.listed, but only Tradeskills' own Posting calls
-- SaleTotal:NoteListed. Ours posts straight through C_AuctionHouse, so the
-- item leaves the list and its worth is just gone from the number.
--
-- Steps (Tradeskills, Sale Total on): Ready to Sell has 20 Copper Bar
-- (76s) and a Bronze Tube (2g 10s): 2g 86s. Click the Copper Bar row, click
-- Post. It goes up. Expected: 2g 86s. Got: 2g 10s.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local fake = dofile(lfs_cwd .. "/tools/fake_ah.lua")
local tsfake = dofile(lfs_cwd .. "/tools/fake_ts_ah.lua")
local suite = env.NewSuite("sell_saletotal")

local ns = env.Load(nil, { before = function()
    fake.Install(env)
    local ts = tsfake.New()
    ts.L.Format = function(key, ...) return string.format(key, ...) end
    -- Tradeskills' Sale Total, as UI/SaleTotal.lua works it out.
    ts.SaleTotal = {
        listed = 0, listings = 0,
        IsOn = function() return true end,
        Left = function(lines)
            local total, count = 0, 0
            for _, line in ipairs(lines) do
                if not line.held and not line.noted then
                    count = count + 1
                    total = total + (line.postTotal or 0)
                end
            end
            return total, count
        end,
        Confirming = function() return false end,
    }
    function ts.SaleTotal:NoteListed(itemID, quantity, unitPrice)
        self.listed = self.listed + quantity * unitPrice
        self.listings = self.listings + 1
    end
    _G.BlackthornesTS = ts
end })
local Window, Sell, Ready, Selling = ns.AuctionWindow, ns.AuctionSell, ns.AuctionReady, ns.AuctionSelling
local function Text(fs) return env.Plain(fs._text) end
local function Click(button, mouse) button:GetScript("OnClick")(button, mouse or "LeftButton") end

fake.Bag(0, 1, 2840, 20)
fake.Bag(0, 2, 2852, 1)
local copper = { itemID = 2840, label = "Copper Bar", count = 20, postQuantity = 20, unitPrice = 380, postTotal = 7600 }
local tube = { itemID = 2852, label = "Bronze Tube", count = 1, postQuantity = 1, unitPrice = 21000, postTotal = 21000 }
tsfake.SetLines({ copper, tube })

fake.Open()
Window:SelectTab("sell")
env.RunTimers(2.5)
local worth = Window.frame.worth
suite.check("the worth reads 2g 86s", worth:IsShown() and Text(worth.coins) == "2g 86s", Text(worth.coins))

Click(Ready.list.rows[1])
env.RunTimers(2.5)
suite.check("Copper Bar picked, 20 at 3s 80c", Selling.item and Selling.item.itemID == 2840
    and Selling.quantity == 20 and Selling.price == 380)
Click(Sell.postButton)
suite.check("our Post listed it", fake.Count("PostCommodity") == 1)

-- It went up: the bags and Tradeskills' list move on.
fake.bags[0][1] = nil
env.Fire("AUCTION_HOUSE_AUCTION_CREATED", 5)
tsfake.SetLines({ tube })
env.RunTimers(1)
Window:UpdateWorth()
suite.check("Potential Sale Total holds still after a listing from our Post", Text(worth.coins) == "2g 86s",
    Text(worth.coins) .. " (Tradeskills' listed: " .. _G.BlackthornesTS.SaleTotal.listed .. ")")

suite.done()
