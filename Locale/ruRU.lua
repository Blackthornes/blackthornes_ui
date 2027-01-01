-- Blackthornes UI -- Locale/ruRU.lua
-- Русский (Russian): the words players see, on a ruRU client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The Russian speaks to the player as "ты" where it must, and uses the game's own Russian words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "ruRU") then return end

-- The bar
L["%s an hour"] = "%s в час"
L["Level %d in %s"] = "Уровень %d через %s"
L["Level %d"] = "Уровень %d"
L["XP:"] = "Опыт:"
L["Rested:"] = "Отдых:"
L["Quests to Hand In:"] = "Задания к сдаче:"
L["%dh %02dm"] = "%dч %02dм"
L["%dm"] = "%dм"
L["%s today"] = "%s сегодня"
L["%d to craft"] = "создать: %d"
L["%d sold"] = "продано: %d"
L["1 upgrade"] = "1 улучшение"
L["%d upgrades"] = "Улучшений: %d"
L["Pet: %s"] = "Питомец: %s"
L["1 job"] = "1 дело"
L["%d jobs"] = "Дел: %d"

-- The emblem menu
L["Settings"] = "Настройки"

-- Settings
L["Show the Bar:"] = "Показывать панель:"
L["Unlock Bar:"] = "Открепить панель:"
L["Bar Location:"] = "Положение панели:"
L["Show on the Bar:"] = "Показывать на панели:"
L["Set Default"] = "По умолчанию"
L["Puts the bar back where it started."] = "Возвращает панель на прежнее место."
L["Kills & Loot:"] = "Убийства и добыча:"
L["Rankings:"] = "Рейтинг:"
L["Grind to 60:"] = "Гринд до 60:"
L["Goblin Gold:"] = "Гоблинское золото:"
L["Craft Queue:"] = "Очередь создания:"
L["Sales:"] = "Продажи:"
L["My Gear:"] = "Моя экипировка:"
L["Pet:"] = "Питомец:"
L["Butler:"] = "Butler:"
L["Use the Game's Auction House:"] = "Использовать аукцион игры:"
L["Open on the Last Tab:"] = "Открывать на последней вкладке:"
L["Window Size:"] = "Размер окна:"

-- The bar, unlocked
L["Click to lock it in place."] = "Нажми, чтобы закрепить на месте."
L["Drag to make it longer or shorter."] = "Потяни, чтобы сделать её длиннее или короче."

-- The auction house
L["Auction House"] = "Аукцион"
L["Buy"] = "Покупка"
L["Sell"] = "Продажа"
L["Auctions"] = "Аукционы"
L["Bids"] = "Ставки"
L["You have nothing up for sale."] = "Ты ничего не выставил на продажу."
L["You have no bids."] = "У тебя нет ставок."
L["Scan"] = "Сканировать"
L["Blizzard AH"] = "Аукцион Blizzard"
L["Favorites"] = "Избранное"
L["Filter"] = "Фильтр"
L["Search"] = "Поиск"
L["Searching"] = "Идёт поиск"
L["Nothing found."] = "Ничего не найдено."
L["Level Range:"] = "Уровни:"
L["Reset"] = "Сбросить"
L["Upgrades Only"] = "Только улучшения"
L["%s:"] = "%s:"
L["Item"] = "Предмет"
L["Available"] = "Доступно"
L["Price"] = "Цена"
L["Value"] = "Оценка"
L["Price Each"] = "Цена за штуку"
L["Quantity:"] = "Количество:"
L["Total:"] = "Итого:"
L["Value:"] = "Оценка:"
L["each"] = "за штуку"
L["Buy Now"] = "Купить сейчас"
L["Confirm"] = "Подтвердить"
L["Yours"] = "Твоё"
L["Your Bid"] = "Твоя ставка"
L["Buyout"] = "Выкуп"
L["Bid"] = "Ставка"
L["Time Left"] = "Осталось"
L["Bid:"] = "Ставка:"
L["In Your Bags"] = "В сумках"
L["Count"] = "Количество"
L["Max"] = "Макс."
L["Price Each:"] = "Цена за штуку:"
L["Starting Bid:"] = "Начальная ставка:"
L["Duration:"] = "Срок:"
L["%dh"] = "%d ч"
L["Deposit:"] = "Залог:"
L["Post"] = "Выставить"
L["Sold"] = "Продано"
L["Cancel"] = "Отмена"
L["Cost:"] = "Стоимость:"
L["Outbid"] = "Перебита"

-- Tradeskills' lists in our auction house
L["Want"] = "Нужно"
L["Cost"] = "Стоимость"

-- The price graph on the Sell tab
L["30 Day"] = "30 дней"
L["Available:"] = "Доступно:"

-- Listed Now on the Sell tab: your price where it lands
L["Your Price"] = "Твоя цена"
L["%d sell before yours"] = "Перед твоим продадут: %d"
L["Yours sells first"] = "Твоё продадут первым"
L["%s of %s"] = "%s из %s"
L["Nothing in your bags worth listing right now."] = "Сейчас в сумках нет ничего, что стоит выставить."
L["No scans in the last 30 days. Scan the auction house to start the line."] = "За последние 30 дней сканирований нет. Просканируй аукцион, чтобы начать линию."
L["%d left for your goal."] = "Для цели осталось: %d."

-- Post on the Sell tab, when a listing went up
L["Listed %dx %s at %s each."] = "Выставлено: %dx %s по %s за штуку."
L["Listed %s for %s."] = "Выставлено: %s за %s."

-- Post on the Sell tab, when nothing went up
L["Still listing the last one. Try again in a moment."] = "Последний лот ещё выставляется. Попробуй ещё раз чуть позже."
L["%s is in use right now. Put it back in your bags and try again."] = "%s сейчас занят. Верни его в сумки и попробуй ещё раз."
L["the game refused the listing: %s"] = "игра отказала в лоте: %s"
L["could not tell whether that listing went up. Check your Auctions tab"] = "не удалось понять, выставился ли лот. Загляни на свою вкладку аукционов"
L["the auction house is busy, try again in a moment"] = "аукцион занят, попробуй ещё раз через мгновение"
