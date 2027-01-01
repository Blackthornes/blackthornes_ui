# Changelog

Versions follow [semantic versioning](https://semver.org): the middle number
moves for new behaviour, the last for fixes alone. The newest version goes at
the top; a release is refused if its version has no section here.

## 1.10.0

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Window Size:** Makes the auction house window smaller, down to half its size. It is under Auction House in Settings, and starts at 100%.

## 1.9.4

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** On the Sell tab, two copies of an item with different stats, like one "of Strength" and one "of the Monkey", each keep their own price and amount. This needs Tradeskills 1.90.3 or newer.

## 1.9.3

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** On the Snipe tab, hovering a green like "of the Monkey" shows its stats, and its row shows the full name. This needs Tradeskills 1.89.2 or newer.

## 1.9.2

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** On the Buy tab, hovering a green like "of the Monkey" shows its stats. The listings on the right show them too.
- **Fix.** Value on the Buy and Sell tabs uses the price of that exact green. "Of the Monkey" and "of the Bear" each have their own.
- **Fix.** On the Sell tab, Price Each for one of these greens starts from its own Value.

## 1.9.1

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** A sold stack on the Auctions tab shows the right Buyout. It showed a price many times too high before.

## 1.9.0

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Price in Chat:** When you post on the Sell tab, chat says what went up and for how much, like "Listed 5x Copper Bar at 3s 80c each."

## 1.8.3

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** Buy no longer gets stuck on Searching.
- **Fix.** On Lists, a number typed in a Want box is saved when you pick another list.
- **Fix.** Ready to Sell keeps its heading and count when you drop an item on Sell.
- **Fix.** If our auction house can't open, the Tradeskills window stays open beside the game's own.

## 1.8.2

**This round of updates is all about making the Blackthornes addons faster and lighter on memory.** Here is what got better, along with a few fixes.

For WoW: Forever (interface 16001). Restart the game fully after updating.

- **Auction house:** It opens with about 50% less work.
- **Buy:** A long search redraws with about 80% less work.
- **Sell:** The first visit takes about 80% less work, and a change in your bags about 90% less.
- **Memory:** The windows are built from about 65% fewer pieces.
- **Fix.** The silver and copper boxes on the Sell tab show the whole number.
- **Fix.** Clicking a money box picks its number, and typing replaces it.
- **Fix.** Post says why in chat when nothing goes up.
- **Fix.** Sell keeps your item, price and amount while the auction house is busy.
- **Fix.** On Sell, the deposit and total no longer run into each other in Deutsch.

## 1.8.1

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** The percent of value on the Buy tab is right for gear.

## 1.8.0

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Auctions:** Your auctions are on the left. Pick one to see everyone's listings on the right, with yours lit and how many sell before it. With Blackthornes Tradeskills on, it opens on the one undercut the most.
- **Bids:** Pick a bid to bid again or buy out beside the list.
- **Lists, Snipe and Favors:** They share the look of Buy and Sell, with prices in coin columns and the main buttons along the foot.
- **More than you have:** Total turns red and Buy Now goes grey when you don't have the gold. Bids do the same.
- **Star on Buy:** Click the star by an item's name to add it to Favorites or take it out.
- **XP line:** Hover it for your level, XP, rested XP and quests to hand in.
- **Open on the Last Tab:** A new switch in Settings, off to start.
- **Fix.** A double-click no longer goes through Confirm when you buy, bid, cancel or delete.
- **Fix.** A bid of the buyout or more asks for Confirm on the button you clicked.
- **Fix.** After a bid, the boxes show the next bid you can make.
- **Fix.** A list's Delete goes back after 4 seconds, on another tab and when the auction house closes.
- **Fix.** Copy on a list closes on Escape, Cancel and a change of tab.
- **Fix.** A list opens at its first row.
- **Fix.** The Price heading is marked after Search All, a list's Search and a search from Tradeskills.
- **Fix.** "Scan complete" no longer shows on your next visit.
- **Fix.** The price line's 30 Day view says 30 days.
- **Fix.** Gold an hour and the time to your next level on the bar stay up to date.
- **Fix.** The bar menu's side list opens on the left when there is no room on the right.
- **Fix.** The gold line for an open window shows as soon as a fight ends.
- **Fix.** Auctions and Bids say when you have none.
- **Fix.** The auction house uses less memory, and long searches show faster.

## 1.7.8

For WoW: Forever (interface 16001). Restart the game fully after updating.

- **Look.** The marks on the auction window's round buttons and the bar's lock are drawn in one style with the other Blackthornes addons, and read better over a bright world.
- **Look.** The menu arrow, the search glass and the small x buttons match them.

## 1.7.7

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** With Tradeskills on, the Sell tab's Price Each skips a lone listing priced far under the rest.
- **Fix.** With Tradeskills on, Post on the Sell tab asks you to confirm a price far under its usual price, or under what a vendor pays.

## 1.7.6

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** A readout that waits out a fight, like My Gear or Butler, goes away at once when you switch it off during the fight.
- **Fix.** Butler's job count on the bar changes as soon as jobs are put away or brought back.
- **Fix.** The sold count on the bar clears when Tradeskills' Sales tab shows.
- **Fix.** On the Buy tab, the Filter menu closes when you search, so it no longer covers the prices.
- **Fix.** Every switch in the Filter menu ends in a colon.
- **Fix.** In Settings, the bar's switches sit under "Show on the Bar:", and show only for addons you have turned on.
- **Fix.** In Settings, "Bar Location:" has the same color as the other labels.

## 1.7.5

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** With Upgrades Only on, the Buy tab says Searching while it is still looking, not "Nothing found."
- **Fix.** With Upgrades Only on, an item the game can't load no longer makes the Buy list redraw over and over.

## 1.7.4

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** Words in the auction house, Settings and menus have the same soft shadow as in the other five addons.

## 1.7.3

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** Grey words and red numbers are easier to read, on the bar and in the auction house.
- **Fix.** Grey, blue and purple item names in the auction house lists are easier to read.
- **Fix.** Words on the picked row and on the row under the mouse are easier to read.

## 1.7.2

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** On the Buy tab, a material you pick starts at a quantity of 1, as the game's own window does.

## 1.7.1

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** The game's auction house no longer stays invisible after you swap to it.

## 1.7.0

For WoW: Forever (interface 16001). A full restart is needed after updating.

- **Upgrades Only:** With Blackthornes Equipment loaded, the Buy tab's Filter menu has an Upgrades Only switch. Turn it on to see only gear that is an upgrade for you.
- **Fix.** An item you hide with its x leaves Ready to Sell right away.
- **Fix.** The Blackthornes UI button on the game's auction house no longer draws a big gold box or covers the window's title.

## 1.6.0

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Smaller rows:** Item rows in the auction house are shorter, so more of them fit in the window.
- **Fix.** Post works again after you right-click an item in your bags to sell it.
- **Fix.** The silver and copper boxes on the Sell tab fit two numbers when Starting Bid shows.

## 1.5.0

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Buy tab:** The 7, 14 and 30 Day price line from the Sell tab shows under the picked item. Items opened from Lists get it too.

## 1.4.0

For WoW: Forever (interface 16001). A full restart is needed after updating.

- **New look:** Windows have a thin gold rim with cut corners over smoked glass, with new buttons, gems and switches.
- **The bar:** Gold today leads. A readout whose window is open gets a short gold line under it. The XP line shows the XP from quests ready to hand in.
- **Sell tab:** The price list leads, with your price shown where it lands. One strip to post. Ready to Sell is a narrow list on the left. A small price line beside the item's name shows 7, 14 and 30 days.
- **Buy tab:** Categories on the left, prices in columns, and the item's listings under it. A buy lights the rows it takes, with how many of how many on a row it takes only part of.
- **Fix.** A post the game refused no longer counts in Tradeskills' Sale Total.
- **Fix.** The Sell tab sends no search while you can't see it.
- **Fix.** Window Locations: Set Default puts our auction house and Settings window back.
- **Fix.** The Buy pane keeps the number you typed after a buy made somewhere else.
- **Fix.** A Confirm on Bids or Auctions stays when the other list loads.

## 1.3.1

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** Our auction house does less work during scans and Search All.
- **Fix.** A shopping list no longer waits forever on an item another addon loaded.
- **Fix.** Butler's number on the bar waits until a fight ends to change.

## 1.3.0

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Blizzard AH:** a new button in the top row of our auction house window. Click it to use the game's auction house in its place.
- **Blackthornes UI:** a new button in the game's auction house window, left of its close button. Click it to go back to ours.
- **Your pick is kept:** both buttons work like "Use the Game's Auction House:" on the Settings page, and the switch follows them.

## 1.2.0

For WoW: Forever (interface 16001). Restart the game after updating; `/reload` is not enough this time.

- **Unlock Bar:** a new switch on the Settings page, off to start. While it is on, drag the bar anywhere, even onto a second screen, and drag the grip on its right edge to make it longer or shorter. Click the lock on the bar, or turn the switch off, to lock it in place.
- **Bar Location:** Set Default puts the bar back along the top of the screen.
- **Bar menus open upward:** when the bar sits in the lower half of the screen, its menu and hovers open upward.

## 1.1.3

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** The bar fits again when you pick a target.
- **Fix.** The Craft Queue number changes as soon as you queue or clear a craft.
- **Fix.** The Goblin Gold readout shows its card again.
- **Fix.** The emblem menu no longer lists an empty Crafting window under Tradeskills.
- **Fix.** The auction house window fits small screens at a large UI scale, and keeps its top left corner when you fold or open it.
- **Fix.** Rows and boxes that show up after the window opens are faded and take no clicks.
- **Fix.** On Buy, a search or "more rows" ask that gets no answer is asked once more, and a confirm with no answer gives Buy Now back.
- **Fix.** On Buy, an older answer no longer shows as your newest search.
- **Fix.** On Buy, a shopping list's Search All shows its results, even when it goes out early.
- **Fix.** You can buy at a price level that holds some of your own auctions.
- **Fix.** The Quantity box always shows what Buy Now uses.
- **Fix.** A search from your own list keeps every item on it.
- **Fix.** On Sell, Auctions and Bids, a search that gets no answer is asked once more.
- **Fix.** On Sell, Price Each starts below a price level that is only partly yours.
- **Fix.** After a listing goes up, the Sell form keeps its price and amount.
- **Fix.** Your Post counts toward Tradeskills' Potential Sale Total.
- **Fix.** A box you are typing in keeps what you typed.
- **Fix.** With the window folded, the mouse wheel lists nothing.
- **Fix.** A whole commodity stack shows its full buyout, a buyout of 0 shows as none, and item icons fill in once they load.

## 1.1.2

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** On Buy, a search that gets no answer is asked once more, instead of staying on "Searching".

## 1.1.1

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Fix.** On Buy, a price that changes at Confirm shows its new total, and Buy Now still works.
- **Fix.** On Sell, Price Each no longer starts at a bid.
- **Fix.** On Buy, a click on Item or Price after a list's search sorts the same items again.
- **Fix.** On Auctions, your other characters' auctions come last.
- **Fix.** On Buy, the right side starts empty when you open the auction house again.
- **Fix.** On Sell, a Ready to Sell row picks the right copy when you carry the same item with two different endings, like "of the Bear".
- **Fix.** With chat open, a Shift-click on an item no longer fills Add Item: on Lists.

## 1.1.0

For WoW: Forever (interface 16001). `/reload` is enough after updating.

- **Post with the wheel:** with Tradeskills' Mouse Wheel on and an item picked on the Sell tab, a turn of the wheel posts it, the same as Post. With nothing picked, the wheel lists the next stack, as before.
- **Fix.** A turn of the mouse wheel on the Sell tab works wherever the mouse is.

## 1.0.0

The first release. For WoW: Forever (interface 16001). Restart the game after you install it.

Blackthornes UI adds a panel across the top of your screen with information from your other Blackthornes addons. It also has an auction house built to work with Blackthornes Tradeskills. It does everything the game's auction house does, plus the Tradeskills features.

- **One menu:** click the B gem at the left end of the bar for a menu of every Blackthornes addon you have. Hover an addon to see its windows, and click one to open it. Right-click an addon to open its settings.
- **Auction house:** a new look for the game's auction house, made to work with Blackthornes Tradeskills. It works fine on its own and does more with Tradeskills. You can switch back to the game's auction house any time in Settings.
- **With Tradeskills:** its auction house tools move into this window. Scan the auction house, and a Value column compares each price with what the item is worth. Lists brings in your shopping lists: make a Craft Queue and its materials show on the Lists tab, then search for each one or use Search All, and it fills in the exact amount your queue needs. Snipe hunts for deals. Sell shows what each item is worth, with Price History one click away.
- **A matching look:** Blackthornes UI also gives your other Blackthornes addons the same look.
- **Settings:** click the B gem and pick Settings, or find Blackthornes UI in any Blackthornes addon's Settings window.
- **Languages:** English, Deutsch, Français, Español, Русский and 简体中文.

This addon is just getting started and will grow over time. The panel and the auction house are only the beginning. Help shape what comes next on the Blackthornes Discord. Your feedback is always welcome.
