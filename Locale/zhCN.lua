-- Blackthornes UI -- Locale/zhCN.lua
-- 简体中文 (Simplified Chinese): the words players see, on a zhCN client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The Chinese uses the game's own words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "zhCN") then return end

-- The bar
L["%s an hour"] = "每小时 %s"
L["Level %d in %s"] = "%2$s 后升到 %1$d 级"
L["Level %d"] = "%d 级"
L["XP:"] = "经验："
L["Rested:"] = "精力充沛："
L["Quests to Hand In:"] = "可以交的任务："
L["%dh %02dm"] = "%d小时 %02d分"
L["%dm"] = "%d分"
L["%s today"] = "今天 %s"
L["%d to craft"] = "待制作 %d 个"
L["%d sold"] = "卖出 %d 件"
L["1 upgrade"] = "1个升级"
L["%d upgrades"] = "%d个升级"
L["Pet: %s"] = "宠物：%s"
L["1 job"] = "1 项待办"
L["%d jobs"] = "%d 项待办"

-- The emblem menu
L["Settings"] = "设置"

-- Settings
L["Show the Bar:"] = "显示顶栏："
L["Unlock Bar:"] = "解锁顶栏："
L["Bar Location:"] = "顶栏位置："
L["Show on the Bar:"] = "在顶栏显示："
L["Set Default"] = "默认"
L["Puts the bar back where it started."] = "把顶栏放回原位。"
L["Kills & Loot:"] = "击杀与战利品："
L["Rankings:"] = "排行："
L["Grind to 60:"] = "练级到60："
L["Goblin Gold:"] = "地精金币："
L["Craft Queue:"] = "制造队列："
L["Sales:"] = "销售："
L["My Gear:"] = "我的装备："
L["Pet:"] = "宠物："
L["Butler:"] = "Butler："
L["Use the Game's Auction House:"] = "使用游戏自带的拍卖行："
L["Open on the Last Tab:"] = "打开时显示上次的标签页："
L["Window Size:"] = "窗口大小："

-- The bar, unlocked
L["Click to lock it in place."] = "点击将其固定在原位。"
L["Drag to make it longer or shorter."] = "拖动来调整长短。"

-- The auction house
L["Auction House"] = "拍卖行"
L["Buy"] = "购买"
L["Sell"] = "出售"
L["Auctions"] = "拍卖"
L["Bids"] = "竞标"
L["You have nothing up for sale."] = "你没有在售的物品。"
L["You have no bids."] = "你没有竞标。"
L["Scan"] = "扫描"
L["Blizzard AH"] = "暴雪拍卖行"
L["Favorites"] = "收藏"
L["Filter"] = "筛选"
L["Search"] = "搜索"
L["Searching"] = "正在搜索"
L["Nothing found."] = "没有找到。"
L["Level Range:"] = "等级范围："
L["Reset"] = "重置"
L["Upgrades Only"] = "仅显示升级"
L["%s:"] = "%s："
L["Item"] = "物品"
L["Available"] = "可购买"
L["Price"] = "价格"
L["Value"] = "价值"
L["Price Each"] = "单价"
L["Quantity:"] = "数量："
L["Total:"] = "总计："
L["Value:"] = "价值："
L["each"] = "每个"
L["Buy Now"] = "立即购买"
L["Confirm"] = "确认"
L["Yours"] = "你的"
L["Your Bid"] = "你的出价"
L["Buyout"] = "一口价"
L["Bid"] = "竞价"
L["Time Left"] = "剩余时间"
L["Bid:"] = "竞价："
L["In Your Bags"] = "在你的背包里"
L["Count"] = "数量"
L["Max"] = "最大"
L["Price Each:"] = "单价："
L["Starting Bid:"] = "起拍价："
L["Duration:"] = "时限："
L["%dh"] = "%d小时"
L["Deposit:"] = "保管费："
L["Post"] = "上架"
L["Sold"] = "已卖出"
L["Cancel"] = "取消"
L["Cost:"] = "花费："
L["Outbid"] = "被超过"

-- Tradeskills' lists in our auction house
L["Want"] = "想要"
L["Cost"] = "花费"

-- The price graph on the Sell tab
L["30 Day"] = "30 天"
L["Available:"] = "可购买："

-- Listed Now on the Sell tab: your price where it lands
L["Your Price"] = "你的价格"
L["%d sell before yours"] = "你的之前会先卖出 %d 个"
L["Yours sells first"] = "你的会最先卖出"
L["%s of %s"] = "%s / %s"
L["Nothing in your bags worth listing right now."] = "你的背包里现在没有值得上架的东西。"
L["No scans in the last 30 days. Scan the auction house to start the line."] = "最近 30 天没有扫描。扫描拍卖行开始画线。"
L["%d left for your goal."] = "你的目标还差 %d 项。"

-- Post on the Sell tab, when a listing went up
L["Listed %dx %s at %s each."] = "已上架 %dx %s，每件 %s。"
L["Listed %s for %s."] = "已上架 %s，价格 %s。"

-- Post on the Sell tab, when nothing went up
L["Still listing the last one. Try again in a moment."] = "上一件还在上架。请稍后再试。"
L["%s is in use right now. Put it back in your bags and try again."] = "%s 正在使用中。请把它放回背包后再试一次。"
L["the game refused the listing: %s"] = "游戏拒绝了这次上架：%s"
L["could not tell whether that listing went up. Check your Auctions tab"] = "看不出那件拍卖有没有上架。看看你的拍卖标签页"
L["the auction house is busy, try again in a moment"] = "拍卖行很忙，稍后再试一次"
