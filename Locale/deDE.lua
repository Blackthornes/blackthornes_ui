-- Blackthornes UI -- Locale/deDE.lua
-- Deutsch (German): the words players see, on a deDE client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The German speaks to the player as "du", the way the game's own German does.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "deDE") then return end

-- The bar
L["%s an hour"] = "%s pro Stunde"
L["Level %d in %s"] = "Stufe %d in %s"
L["Level %d"] = "Stufe %d"
L["XP:"] = "EP:"
L["Rested:"] = "Ausgeruht:"
L["Quests to Hand In:"] = "Quests zum Abgeben:"
L["%dh %02dm"] = "%dStd %02dMin"
L["%dm"] = "%dMin"
L["%s today"] = "%s heute"
L["%d to craft"] = "%d herzustellen"
L["%d sold"] = "%d verkauft"
L["1 upgrade"] = "1 Verbesserung"
L["%d upgrades"] = "%d Verbesserungen"
L["Pet: %s"] = "Begleiter: %s"
L["1 job"] = "1 Aufgabe"
L["%d jobs"] = "%d Aufgaben"

-- The emblem menu
L["Settings"] = "Einstellungen"

-- Settings
L["Show the Bar:"] = "Leiste zeigen:"
L["Unlock Bar:"] = "Leiste entsperren:"
L["Bar Location:"] = "Position der Leiste:"
L["Show on the Bar:"] = "Auf der Leiste zeigen:"
L["Set Default"] = "Standard"
L["Puts the bar back where it started."] = "Setzt die Leiste an ihren Anfangsplatz."
L["Kills & Loot:"] = "Kills & Beute:"
L["Rankings:"] = "Ranglisten:"
L["Grind to 60:"] = "Grinden bis 60:"
L["Goblin Gold:"] = "Goblin-Gold:"
L["Craft Queue:"] = "Herstellungsliste:"
L["Sales:"] = "Verkäufe:"
L["My Gear:"] = "Meine Ausrüstung:"
L["Pet:"] = "Begleiter:"
L["Butler:"] = "Butler:"
L["Use the Game's Auction House:"] = "Auktionshaus des Spiels nutzen:"
L["Open on the Last Tab:"] = "Im letzten Reiter öffnen:"
L["Window Size:"] = "Fenstergröße:"

-- The bar, unlocked
L["Click to lock it in place."] = "Klicke, um sie festzusetzen."
L["Drag to make it longer or shorter."] = "Zieh, um sie länger oder kürzer zu machen."

-- The auction house
L["Auction House"] = "Auktionshaus"
L["Buy"] = "Kaufen"
L["Sell"] = "Verkaufen"
L["Auctions"] = "Auktionen"
L["Bids"] = "Gebote"
L["You have nothing up for sale."] = "Du hast nichts zum Verkauf eingestellt."
L["You have no bids."] = "Du hast keine Gebote."
L["Scan"] = "Scannen"
L["Blizzard AH"] = "Blizzard-AH"
L["Favorites"] = "Favoriten"
L["Filter"] = "Filter"
L["Search"] = "Suchen"
L["Searching"] = "Suche läuft"
L["Nothing found."] = "Nichts gefunden."
L["Level Range:"] = "Stufenbereich:"
L["Reset"] = "Zurücksetzen"
L["Upgrades Only"] = "Nur Verbesserungen"
L["%s:"] = "%s:"
L["Item"] = "Gegenstand"
L["Available"] = "Verfügbar"
L["Price"] = "Preis"
L["Value"] = "Wert"
L["Price Each"] = "Preis pro Stück"
L["Quantity:"] = "Menge:"
L["Total:"] = "Gesamt:"
L["Value:"] = "Wert:"
L["each"] = "pro Stück"
L["Buy Now"] = "Sofort kaufen"
L["Confirm"] = "Bestätigen"
L["Yours"] = "Deins"
L["Your Bid"] = "Dein Gebot"
L["Buyout"] = "Sofortkauf"
L["Bid"] = "Gebot"
L["Time Left"] = "Restzeit"
L["Bid:"] = "Gebot:"
L["In Your Bags"] = "In deinen Taschen"
L["Count"] = "Anzahl"
L["Max"] = "Max"
L["Price Each:"] = "Preis pro Stück:"
L["Starting Bid:"] = "Startgebot:"
L["Duration:"] = "Dauer:"
L["%dh"] = "%d Std."
L["Deposit:"] = "Anzahlung:"
L["Post"] = "Einstellen"
L["Sold"] = "Verkauft"
L["Cancel"] = "Abbrechen"
L["Cost:"] = "Kosten:"
L["Outbid"] = "Überboten"

-- Tradeskills' lists in our auction house
L["Want"] = "Gewünscht"
L["Cost"] = "Kosten"

-- The price graph on the Sell tab
L["30 Day"] = "30 Tage"
L["Available:"] = "Verfügbar:"

-- Listed Now on the Sell tab: your price where it lands
L["Your Price"] = "Dein Preis"
L["%d sell before yours"] = "%d werden vor deinem verkauft"
L["Yours sells first"] = "Deins wird zuerst verkauft"
L["%s of %s"] = "%s von %s"
L["Nothing in your bags worth listing right now."] = "Nichts in deinen Taschen lohnt sich gerade einzustellen."
L["No scans in the last 30 days. Scan the auction house to start the line."] = "Keine Scans in den letzten 30 Tagen. Scanne das Auktionshaus, um die Linie zu beginnen."
L["%d left for your goal."] = "Noch %d für dein Ziel."

-- Post on the Sell tab, when a listing went up
L["Listed %dx %s at %s each."] = "%dx %s für je %s eingestellt."
L["Listed %s for %s."] = "%s für %s eingestellt."

-- Post on the Sell tab, when nothing went up
L["Still listing the last one. Try again in a moment."] = "Dein letztes Angebot geht noch raus. Versuch es gleich noch mal."
L["%s is in use right now. Put it back in your bags and try again."] = "%s ist gerade in Benutzung. Leg es zurück in deine Taschen und versuch es noch mal."
L["the game refused the listing: %s"] = "das Spiel hat das Angebot abgelehnt: %s"
L["could not tell whether that listing went up. Check your Auctions tab"] = "es ließ sich nicht feststellen, ob das Angebot eingestellt wurde. Sieh in deinem Reiter Auktionen nach"
L["the auction house is busy, try again in a moment"] = "das Auktionshaus ist beschäftigt, versuch es gleich noch einmal"
