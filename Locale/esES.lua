-- Blackthornes UI -- Locale/esES.lua
-- Español (Spanish): the words players see, on a esES client.
--
-- Each line is the English key (exactly as the code writes it) and its
-- translation. A key with no line here shows in English. The Spanish speaks to the player as "tú" where it must, and uses the game's own Spanish words.
-- A line may name its values by place ("%2$s ... %1$s") where its word
-- order needs it; L.Format puts them in order. tools/check_locale.py lists
-- keys with no line here and lines no longer used.

local _, ns = ...
local L = ns.L

local ok, locale = pcall(function() return GetLocale() end)
if not (ok and locale == "esES") then return end

-- The bar
L["%s an hour"] = "%s por hora"
L["Level %d in %s"] = "Nivel %d en %s"
L["Level %d"] = "Nivel %d"
L["XP:"] = "PX:"
L["Rested:"] = "Descansado:"
L["Quests to Hand In:"] = "Misiones por entregar:"
L["%dh %02dm"] = "%dh %02dm"
L["%dm"] = "%dm"
L["%s today"] = "%s hoy"
L["%d to craft"] = "%d por fabricar"
L["%d sold"] = "%d vendidos"
L["1 upgrade"] = "1 mejora"
L["%d upgrades"] = "%d mejoras"
L["Pet: %s"] = "Mascota: %s"
L["1 job"] = "1 tarea"
L["%d jobs"] = "%d tareas"

-- The emblem menu
L["Settings"] = "Ajustes"

-- Settings
L["Show the Bar:"] = "Mostrar la barra:"
L["Unlock Bar:"] = "Desbloquear la barra:"
L["Bar Location:"] = "Posición de la barra:"
L["Show on the Bar:"] = "Mostrar en la barra:"
L["Set Default"] = "Por defecto"
L["Puts the bar back where it started."] = "Devuelve la barra a su sitio inicial."
L["Kills & Loot:"] = "Muertes y botín:"
L["Rankings:"] = "Clasificación:"
L["Grind to 60:"] = "Grindeo hasta 60:"
L["Goblin Gold:"] = "Oro goblin:"
L["Craft Queue:"] = "Cola de fabricación:"
L["Sales:"] = "Ventas:"
L["My Gear:"] = "Mi equipo:"
L["Pet:"] = "Mascota:"
L["Butler:"] = "Butler:"
L["Use the Game's Auction House:"] = "Usar la casa de subastas del juego:"
L["Open on the Last Tab:"] = "Abrir en la última pestaña:"
L["Window Size:"] = "Tamaño de la ventana:"

-- The bar, unlocked
L["Click to lock it in place."] = "Haz clic para fijarla en su sitio."
L["Drag to make it longer or shorter."] = "Arrastra para alargarla o acortarla."

-- The auction house
L["Auction House"] = "Casa de subastas"
L["Buy"] = "Comprar"
L["Sell"] = "Vender"
L["Auctions"] = "Subastas"
L["Bids"] = "Pujas"
L["You have nothing up for sale."] = "No tienes nada a la venta."
L["You have no bids."] = "No tienes pujas."
L["Scan"] = "Escanear"
L["Blizzard AH"] = "Subasta de Blizzard"
L["Favorites"] = "Favoritos"
L["Filter"] = "Filtro"
L["Search"] = "Buscar"
L["Searching"] = "Buscando"
L["Nothing found."] = "No se encontró nada."
L["Level Range:"] = "Niveles:"
L["Reset"] = "Restablecer"
L["Upgrades Only"] = "Solo mejoras"
L["%s:"] = "%s:"
L["Item"] = "Objeto"
L["Available"] = "Disponible"
L["Price"] = "Precio"
L["Value"] = "Valor"
L["Price Each"] = "Precio por unidad"
L["Quantity:"] = "Cantidad:"
L["Total:"] = "Total:"
L["Value:"] = "Valor:"
L["each"] = "cada uno"
L["Buy Now"] = "Comprar ya"
L["Confirm"] = "Confirmar"
L["Yours"] = "Tuyo"
L["Your Bid"] = "Tu puja"
L["Buyout"] = "Precio de compra"
L["Bid"] = "Puja"
L["Time Left"] = "Tiempo restante"
L["Bid:"] = "Puja:"
L["In Your Bags"] = "En tus bolsas"
L["Count"] = "Cantidad"
L["Max"] = "Máx."
L["Price Each:"] = "Precio por unidad:"
L["Starting Bid:"] = "Puja inicial:"
L["Duration:"] = "Duración:"
L["%dh"] = "%dh"
L["Deposit:"] = "Depósito:"
L["Post"] = "Poner en venta"
L["Sold"] = "Vendido"
L["Cancel"] = "Cancelar"
L["Cost:"] = "Coste:"
L["Outbid"] = "Superada"

-- Tradeskills' lists in our auction house
L["Want"] = "Quiero"
L["Cost"] = "Coste"

-- The price graph on the Sell tab
L["30 Day"] = "30 días"
L["Available:"] = "Disponible:"

-- Listed Now on the Sell tab: your price where it lands
L["Your Price"] = "Tu precio"
L["%d sell before yours"] = "%d se venden antes que el tuyo"
L["Yours sells first"] = "El tuyo se vende primero"
L["%s of %s"] = "%s de %s"
L["Nothing in your bags worth listing right now."] = "Nada en tus bolsas vale la pena poner a la venta ahora."
L["No scans in the last 30 days. Scan the auction house to start the line."] = "No hay escaneos en los últimos 30 días. Escanea la casa de subastas para empezar la línea."
L["%d left for your goal."] = "Faltan %d para tu objetivo."

-- Post on the Sell tab, when a listing went up
L["Listed %dx %s at %s each."] = "Has puesto en subasta %dx %s a %s cada uno."
L["Listed %s for %s."] = "Has puesto en subasta %s por %s."

-- Post on the Sell tab, when nothing went up
L["Still listing the last one. Try again in a moment."] = "Aún se está publicando la última. Inténtalo de nuevo en un momento."
L["%s is in use right now. Put it back in your bags and try again."] = "%s está en uso ahora mismo. Vuelve a ponerlo en tus bolsas e inténtalo de nuevo."
L["the game refused the listing: %s"] = "el juego rechazó la subasta: %s"
L["could not tell whether that listing went up. Check your Auctions tab"] = "no se pudo saber si esa subasta se publicó. Mira tu pestaña Subastas"
L["the auction house is busy, try again in a moment"] = "la casa de subastas está ocupada, prueba de nuevo en un momento"
