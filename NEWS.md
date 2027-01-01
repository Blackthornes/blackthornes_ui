# News

What each release says in the Discord server's #general channel: a few
short bullets per version, in plain words for players, saying what they'll
notice, then one line thanking, by their Discord name, everyone whose
feedback or report led to the changes (each name once; no line when nobody
asked). Each release PR writes the new version's section here next to its
CHANGELOG.md section, and after the upload `tools/post_general.py` posts it
under a line with the addon's name and version that points players to
#announcements for the full list. No link or addon card goes with it. This
is the only report that names players. A version with no section here posts
nothing in #general.

This file does not ship in the addon. Unlike the five sister addons,
Blackthornes UI has no What's New window, so nothing here is copied into
the game.

Write a section's features first, then a "Fixes and changes:" line with the
fixes and other changes under it. Say what each feature does in a few plain
words, the way you'd tell a friend: no hype, no questions to the reader, no
exclamation marks outside the thanks line, no dashes as punctuation, no
"now you can".

## 1.10.0

- Window Size: Makes the auction house window smaller, down to half its size. It is under Auction House in Settings, and starts at 100%.

## 1.9.4

Fixes and changes:
- On the Sell tab, two copies of an item with different stats, like one "of Strength" and one "of the Monkey", each keep their own price and amount. This needs Tradeskills 1.90.3 or newer.

## 1.9.3

Fixes and changes:
- On the Snipe tab, hovering a green like "of the Monkey" shows its stats, and its row shows the full name. This needs Tradeskills 1.89.2 or newer.

## 1.9.2

Fixes and changes:
- On the Buy tab, hovering a green like "of the Monkey" shows its stats. The listings on the right show them too.
- Value on the Buy and Sell tabs uses the price of that exact green. "Of the Monkey" and "of the Bear" each have their own.
- On the Sell tab, Price Each for one of these greens starts from its own Value.

## 1.9.1

Fixes and changes:
- A sold stack on the Auctions tab shows the right Buyout. It showed a price many times too high before.

## 1.9.0

- Price in Chat: When you post on the Sell tab, chat says what went up and for how much, like "Listed 5x Copper Bar at 3s 80c each."

## 1.8.3

Fixes and changes:
- Buy no longer gets stuck on Searching.
- On Lists, a number typed in a Want box is saved when you pick another list.
- Ready to Sell keeps its heading and count when you drop an item on Sell.
- If our auction house can't open, the Tradeskills window stays open beside the game's own.

## 1.8.2

**This round of updates is all about making the Blackthornes addons faster and lighter on memory.** Here is what got better, along with a few fixes.

- Auction house: It opens with about 50% less work.
- Buy: A long search redraws with about 80% less work.
- Sell: The first visit takes about 80% less work, and a change in your bags about 90% less.
- Memory: The windows are built from about 65% fewer pieces.

Fixes and changes:
- The silver and copper boxes on the Sell tab show the whole number.
- Clicking a money box picks its number, and typing replaces it.
- Post says why in chat when nothing goes up.
- Sell keeps your item, price and amount while the auction house is busy.
- On Sell, the deposit and total no longer run into each other in Deutsch.

## 1.8.1

Fixes and changes:
- The percent of value on the Buy tab is right for gear.

## 1.8.0

- Auctions: Your auctions are on the left. Pick one to see everyone's listings on the right, with yours lit and how many sell before it. With Blackthornes Tradeskills on, it opens on the one undercut the most.
- Bids: Pick a bid to bid again or buy out beside the list.
- Lists, Snipe and Favors: They share the look of Buy and Sell, with prices in coin columns and the main buttons along the foot.
- More than you have: Total turns red and Buy Now goes grey when you don't have the gold. Bids do the same.
- Star on Buy: Click the star by an item's name to add it to Favorites or take it out.
- XP line: Hover it for your level, XP, rested XP and quests to hand in.
- Open on the Last Tab: A new switch in Settings, off to start.

Fixes and changes:
- A double-click no longer goes through Confirm when you buy, bid, cancel or delete.
- A bid of the buyout or more asks for Confirm on the button you clicked.
- After a bid, the boxes show the next bid you can make.
- A list's Delete goes back after 4 seconds, on another tab and when the auction house closes.
- Copy on a list closes on Escape, Cancel and a change of tab.
- A list opens at its first row.
- The Price heading is marked after Search All, a list's Search and a search from Tradeskills.
- "Scan complete" no longer shows on your next visit.
- The price line's 30 Day view says 30 days.
- Gold an hour and the time to your next level on the bar stay up to date.
- The bar menu's side list opens on the left when there is no room on the right.
- The gold line for an open window shows as soon as a fight ends.
- Auctions and Bids say when you have none.
- The auction house uses less memory, and long searches show faster.

## 1.7.8

Fixes and changes:
- The marks on the auction window's round buttons and the bar's lock are drawn in one style with the other Blackthornes addons, and read better over a bright world.
- The menu arrow, the search glass and the small x buttons match them.

## 1.7.7

Fixes and changes:
- With Tradeskills on, the Sell tab's Price Each skips a lone listing priced far under the rest.
- With Tradeskills on, Post on the Sell tab asks you to confirm a price far under its usual price, or under what a vendor pays.

## 1.7.6

Fixes and changes:
- A readout that waits out a fight, like My Gear or Butler, goes away at once when you switch it off during the fight.
- Butler's job count on the bar changes as soon as jobs are put away or brought back.
- The sold count on the bar clears when Tradeskills' Sales tab shows.
- On the Buy tab, the Filter menu closes when you search, so it no longer covers the prices.
- Every switch in the Filter menu ends in a colon.
- In Settings, the bar's switches sit under "Show on the Bar:", and show only for addons you have turned on.
- In Settings, "Bar Location:" has the same color as the other labels.

## 1.7.5

Fixes and changes:
- With Upgrades Only on, the Buy tab says Searching while it is still looking, not "Nothing found."
- With Upgrades Only on, an item the game can't load no longer makes the Buy list redraw over and over.

## 1.7.4

Fixes and changes:
- Words in the auction house, Settings and menus have the same soft shadow as in the other five addons.

## 1.7.3

Fixes and changes:
- Grey words and red numbers are easier to read, on the bar and in the auction house.
- Grey, blue and purple item names in the auction house lists are easier to read.
- Words on the picked row and on the row under the mouse are easier to read.

## 1.7.2

Fixes and changes:
- On the Buy tab, a material you pick starts at a quantity of 1, as the game's own window does.

## 1.7.1

Fixes and changes:
- The game's auction house no longer stays invisible after you swap to it.

## 1.7.0

- With Blackthornes Equipment loaded, the Buy tab's Filter menu has an Upgrades Only switch. It shows only gear that is an upgrade for you.

Fixes and changes:
- An item you hide with its x leaves Ready to Sell right away.
- The Blackthornes UI button on the game's auction house no longer draws a big gold box or covers the window's title.

Button fix sent in by Solvely-Colin. Thanks!

## 1.6.0

- Item rows in the auction house are shorter, so more of them fit in the window.

Fixes and changes:
- Post works again after you right-click an item in your bags to sell it.
- The silver and copper boxes on the Sell tab fit two numbers when Starting Bid shows.

## 1.5.0

- The Buy tab shows the same 7, 14 and 30 Day price line as the Sell tab. Items opened from Lists get it too.

Price line on the Buy tab, idea from asamahy. Thanks!

## 1.4.0

- Windows have a thin gold rim with cut corners over smoked glass, with new buttons, gems and switches.
- Gold today leads. A readout whose window is open gets a short gold line under it. The XP line shows the XP from quests ready to hand in.
- The price list leads, with your price shown where it lands. One strip to post. Ready to Sell is a narrow list on the left. A small price line beside the item's name shows 7, 14 and 30 days.
- Categories on the left, prices in columns, and the item's listings under it. A buy lights the rows it takes, with how many of how many on a row it takes only part of.

Fixes and changes:
- A post the game refused no longer counts in Tradeskills' Sale Total.
- The Sell tab sends no search while you can't see it.
- Window Locations: Set Default puts our auction house and Settings window back.
- The Buy pane keeps the number you typed after a buy made somewhere else.
- A Confirm on Bids or Auctions stays when the other list loads.

## 1.3.1

Fixes and changes:
- Our auction house does less work during scans and Search All.
- A shopping list no longer waits forever on an item another addon loaded.
- Butler's number on the bar waits until a fight ends to change.

## 1.3.0

- A Blizzard AH button in our auction house window takes you to the game's auction house.
- A Blackthornes UI button in the game's auction house window brings you back to ours.
- The window you pick is the one that opens next time.

## 1.2.0

- Unlock Bar lets you drag the bar anywhere, even onto a second screen, and make it longer or shorter.
- Bar Location: Set Default puts the bar back along the top.
- When the bar sits low on the screen, its menu opens upward.

## 1.1.3

Fixes and changes:
- The bar fits again when you pick a target.
- The Craft Queue number changes as soon as you queue or clear a craft.
- The Goblin Gold readout shows its card again.
- The emblem menu no longer lists an empty Crafting window under Tradeskills.
- The auction house window fits small screens at a large UI scale, and keeps its top left corner when you fold or open it.
- Rows and boxes that show up after the window opens are faded and take no clicks.
- On Buy, a search or "more rows" ask that gets no answer is asked once more, and a confirm with no answer gives Buy Now back.
- On Buy, an older answer no longer shows as your newest search.
- On Buy, a shopping list's Search All shows its results, even when it goes out early.
- You can buy at a price level that holds some of your own auctions.
- The Quantity box always shows what Buy Now uses.
- A search from your own list keeps every item on it.
- On Sell, Auctions and Bids, a search that gets no answer is asked once more.
- On Sell, Price Each starts below a price level that is only partly yours.
- After a listing goes up, the Sell form keeps its price and amount.
- Your Post counts toward Tradeskills' Potential Sale Total.
- A box you are typing in keeps what you typed.
- With the window folded, the mouse wheel lists nothing.
- A whole commodity stack shows its full buyout, a buyout of 0 shows as none, and item icons fill in once they load.

## 1.1.2

Fixes and changes:
- On Buy, a search that gets no answer is asked once more, instead of staying on "Searching".

## 1.1.1

Fixes and changes:
- On Buy, a price that changes at Confirm shows its new total, and Buy Now still works.
- On Sell, Price Each no longer starts at a bid.
- On Buy, a click on Item or Price after a list's search sorts the same items again.
- On Auctions, your other characters' auctions come last.
- On Buy, the right side starts empty when you open the auction house again.
- On Sell, a Ready to Sell row picks the right copy when you carry the same item with two different endings, like "of the Bear".
- With chat open, a Shift-click on an item no longer fills Add Item: on Lists.

## 1.1.0

- With an item picked on Sell, a turn of the mouse wheel posts it, the same as Post.

Fixes and changes:
- A turn of the mouse wheel on Sell works wherever the mouse is.

## 1.0.0

- A glass bar along the top of your screen shows your numbers from the Blackthornes addons. Click one to open its window.
- The B gem on the bar opens a menu with every Blackthornes window.
- Our own auction house opens in place of the game's, with Buy, Sell, Auctions and Bids.
- With Tradeskills on, its auction house tools move right into that window.
- Type /bui for Settings. Each number on the bar has its own switch.
