# Changelog

Versions follow [semantic versioning](https://semver.org): the middle number
moves for new behaviour, the last for fixes alone. The newest version goes at
the top; a release is refused if its version has no section here.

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
