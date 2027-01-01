-- Blackthornes UI -- Locale/frFR.lua
-- Français (French): the words players see, on a frFR client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The French speaks to the player as "tu" where it must, and uses the game's own French words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "frFR") then return end

-- The bar
L["%s an hour"] = "%s par heure"
L["Level %d in %s"] = "Niveau %d dans %s"
L["Level %d"] = "Niveau %d"
L["XP:"] = "XP :"
L["Rested:"] = "Reposé :"
L["Quests to Hand In:"] = "Quêtes à rendre :"
L["%dh %02dm"] = "%dh %02dmin"
L["%dm"] = "%dmin"
L["%s today"] = "%s aujourd'hui"
L["%d to craft"] = "%d à fabriquer"
L["%d sold"] = "%d vendus"
L["1 upgrade"] = "1 amélioration"
L["%d upgrades"] = "%d améliorations"
L["Pet: %s"] = "Familier : %s"
L["1 job"] = "1 tâche"
L["%d jobs"] = "%d tâches"

-- The emblem menu
L["Settings"] = "Réglages"

-- Settings
L["Show the Bar:"] = "Afficher la barre :"
L["Unlock Bar:"] = "Déverrouiller la barre :"
L["Bar Location:"] = "Position de la barre :"
L["Show on the Bar:"] = "Afficher sur la barre :"
L["Set Default"] = "Par défaut"
L["Puts the bar back where it started."] = "Remet la barre à sa place de départ."
L["Kills & Loot:"] = "Victimes et butin :"
L["Rankings:"] = "Classement :"
L["Grind to 60:"] = "Grind jusqu'au 60 :"
L["Goblin Gold:"] = "Or gobelin :"
L["Craft Queue:"] = "File de fabrication :"
L["Sales:"] = "Ventes :"
L["My Gear:"] = "Mon équipement :"
L["Pet:"] = "Familier :"
L["Butler:"] = "Butler :"
L["Use the Game's Auction House:"] = "Utiliser l'hôtel des ventes du jeu :"
L["Open on the Last Tab:"] = "Ouvrir sur le dernier onglet :"
L["Window Size:"] = "Taille de la fenêtre :"

-- The bar, unlocked
L["Click to lock it in place."] = "Clique pour la fixer en place."
L["Drag to make it longer or shorter."] = "Fais glisser pour l'allonger ou la raccourcir."

-- The auction house
L["Auction House"] = "Hôtel des ventes"
L["Buy"] = "Acheter"
L["Sell"] = "Vendre"
L["Auctions"] = "Enchères"
L["Bids"] = "Offres"
L["You have nothing up for sale."] = "Tu n'as rien en vente."
L["You have no bids."] = "Tu n'as aucune offre."
L["Scan"] = "Scanner"
L["Blizzard AH"] = "HdV Blizzard"
L["Favorites"] = "Favoris"
L["Filter"] = "Filtre"
L["Search"] = "Chercher"
L["Searching"] = "Recherche en cours"
L["Nothing found."] = "Rien trouvé."
L["Level Range:"] = "Niveaux :"
L["Reset"] = "Remettre"
L["Upgrades Only"] = "Améliorations uniquement"
L["%s:"] = "%s :"
L["Item"] = "Objet"
L["Available"] = "Disponible"
L["Price"] = "Prix"
L["Value"] = "Valeur"
L["Price Each"] = "Prix unitaire"
L["Quantity:"] = "Quantité :"
L["Total:"] = "Total :"
L["Value:"] = "Valeur :"
L["each"] = "chacun"
L["Buy Now"] = "Acheter maintenant"
L["Confirm"] = "Confirmer"
L["Yours"] = "À toi"
L["Your Bid"] = "Ton enchère"
L["Buyout"] = "Achat immédiat"
L["Bid"] = "Enchère"
L["Time Left"] = "Temps restant"
L["Bid:"] = "Enchère :"
L["In Your Bags"] = "Dans tes sacs"
L["Count"] = "Nombre"
L["Max"] = "Max"
L["Price Each:"] = "Prix unitaire :"
L["Starting Bid:"] = "Mise à prix :"
L["Duration:"] = "Durée :"
L["%dh"] = "%dh"
L["Deposit:"] = "Dépôt :"
L["Post"] = "Mettre en vente"
L["Sold"] = "Vendu"
L["Cancel"] = "Annuler"
L["Cost:"] = "Coût :"
L["Outbid"] = "Surenchéri"

-- Tradeskills' lists in our auction house
L["Want"] = "Voulu"
L["Cost"] = "Coût"

-- The price graph on the Sell tab
L["30 Day"] = "30 jours"
L["Available:"] = "Disponible :"

-- Listed Now on the Sell tab: your price where it lands
L["Your Price"] = "Ton prix"
L["%d sell before yours"] = "%d se vendent avant le tien"
L["Yours sells first"] = "Le tien se vend en premier"
L["%s of %s"] = "%s sur %s"
L["Nothing in your bags worth listing right now."] = "Rien dans tes sacs ne vaut la peine d'être mis en vente pour l'instant."
L["No scans in the last 30 days. Scan the auction house to start the line."] = "Aucun scan ces 30 derniers jours. Scanne l'hôtel des ventes pour commencer la ligne."
L["%d left for your goal."] = "Encore %d pour ton objectif."

-- Post on the Sell tab, when a listing went up
L["Listed %dx %s at %s each."] = "%dx %s mis en vente à %s l'unité."
L["Listed %s for %s."] = "%s mis en vente pour %s."

-- Post on the Sell tab, when nothing went up
L["Still listing the last one. Try again in a moment."] = "La dernière mise en vente est encore en cours. Réessaie dans un instant."
L["%s is in use right now. Put it back in your bags and try again."] = "%s est utilisé en ce moment. Remets-le dans tes sacs et réessaie."
L["the game refused the listing: %s"] = "le jeu a refusé l'annonce : %s"
L["could not tell whether that listing went up. Check your Auctions tab"] = "impossible de savoir si cette annonce est passée. Regarde ton onglet Enchères"
L["the auction house is busy, try again in a moment"] = "l'hôtel des ventes est occupé, réessaie dans un instant"
