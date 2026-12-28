# Change checklist

Things to make sure of, each with what sets it off. Before a PR, run
`python tools/checklist_for_change.py` and it prints only the items this
change touches. Make sure of each one, or say in the PR why it does not
apply.

When something slips through anyway (a fix that passed the tests but not the
game, a reviewer's catch), add an item here in the same PR as the fix, if the
miss can be spotted from a diff. Take an item out when the code it guards is
gone. Keep each item short.

Fields: `Files` is matched against each changed path, `Lines` against each
added or removed line (both are regular expressions; either one matching is
enough). `Check` is what to make sure of. `Why` is the miss behind it.

## A game frame
Lines: (AuctionHouseFrame|BuffFrame|DebuffFrame|MinimapCluster|PlayerFrame|TargetFrame|UIWidget\w+)\s*[:.]\s*(Hide|Show|SetPoint|ClearAllPoints|SetParent|SetScale|SetSize)
Check: Nothing hides, shows, moves or resizes a game frame. To put one out of
  sight, UI/Veil.lua fades it and turns its mouse off, never in a fight.
Why: Hide and Show on a game frame run its code as this addon and taint it
  (the sisters' "never hide Blizzard frames" rule).

## Ours on a game frame
Lines: (CreateFrame\(\s*"\w+",\s*nil,\s*|Glass\.\w+\(\s*|SetParent\(\s*)(game|AuctionHouseFrame)\b|GameButton
Check: A piece of ours made a child of a game frame takes its pixel sizes
  and word widths each time it is shown, never only once when made, and a
  test shrinks the game frame to a thousandth and grows it back.
Why: Another addon shrinks the game's auction house to a dot to keep it out
  of sight. Our button made in it then drew a gold edge over the screen and
  reached across the window's title (2026-12-17).

## A frame out of sight
Files: ^UI/Veil\.lua$
Lines: EnableMouse|SetMouseClickEnabled|SetMouseMotionEnabled|EnableMouseWheel|Veil:Cover
Check: A frame faded under ours takes no click, no mouse-over and no turn of
  the wheel, and gets all three back as they were. The wheel is its own
  switch. Rows and boxes the game or Tradeskills makes after the fade
  (answers, a new view, a redraw) are covered too (`AuctionHouse:CoverSoon`).
Why: The faded game window kept its lists' wheel, so a turn over our Sell
  tab scrolled a list no one could see and the wheel listed nothing. Then
  rows built after the fade took clicks under ours (2026-12-14).

## Reading a sister addon
Files: ^Read/
Lines: _G\.Blackthornes(Farmer|TS|Equipment|Pets|Butler)\b
Check: Every read of a sister goes through its Read/<Addon>.lua file and
  ns.Read.Call, inside a pcall. With the addon missing, its module not built,
  a call renamed or a value secret, the readout hides and nothing errors.
  A test covers each.
Why: A sister's rename must break one file here, not the whole bar.

## Dragging or placing a window
Lines: StartMoving|StopMovingOrSizing|ClearAllPoints|KeepSpot|OnDragStart|OnDragStop
Check: Nothing places the window while it is dragged, a spot is saved only
  on the drop, and it stays on screen. The fake game cannot show a drag, so
  the PR says "Not checked: dragging in game".
Why: The sisters' one window snapped back under the cursor mid-drag.

## A saved key
Files: ^Core/Init\.lua$
Lines: BlackthornesUIDB|DEFAULTS|db\.\w+\s*=
Check: No saved key is renamed or dropped; a new one has a default in
  ns.DEFAULTS. A key written for a character uses its GUID, and nothing is
  written when the GUID can't be read.
Why: Players keep their saves across updates.

## Player words
Lines: L\[|L\.Format\(
Check: New words are ones the owner said yes to, in all six languages, plain
  and warm, no em-dashes, no questions, no "...", labels in Title Case
  ending in ":".
Why: Standing rules for every Blackthornes addon.

## The glass look
Files: ^UI/(Theme|Glass)\.lua$|^tools/make_glass_art\.py$
Check: Colors come from Theme keys, edges are snapped to whole screen
  pixels, and the look still matches mockups 10, 11, 12 and 20 in
  `python tools/preview.py`. The PR says "Not checked: in game" until the
  owner's screenshot is compared.
Why: The owner's rule: in game it must look as good as the mockups.

## The auction house
Files: ^(Logic|UI)/(Auction|AH|Gate|Veil)
Check: Buying, bidding, posting and cancelling go straight from the
  player's click, through the shared gate, never from a timer. The game's
  own window comes back on the switch and on any error.
Why: A send from a timer is refused by the game, and a stuck window leaves
  the player unable to use the auction house.

## An answer the game can send again
Lines: RegisterEvent\("(COMMODITY_|ITEM_SEARCH_|AUCTION_HOUSE_|OWNED_AUCTIONS|BIDS_|BID_)
Check: An answer that can come twice, or after the click it answers, is
  handled each time it comes. A test fires it a second time.
Why: A commodity's second price was dropped: the old total stayed on
  Confirm, and after the click Buy Now stayed grey.

## A list's order
Lines: table\.sort
Check: A mark only some rows carry (sold, another character's, a price) is
  compared as false or a set value, never as nil against false. A test
  sorts a few rows of each kind together.
Why: Another character's auctions have no sold mark, and with a few of
  them they landed among the player's own.

## Looking at an item
Lines: GetItemInfo|GetItemIcon|GetItemCount|GetItemQualityColor|GetItemInfoInstant|GET_ITEM_INFO_RECEIVED
Check: Items are read through ns.ItemInfo and ns.ItemIcon (Core/Init.lua),
  never the old globals: Forever has only C_Item's. A list that can draw an
  item before the game has loaded it calls ns.WaitForItem, and its
  ns.OnItemLoaded redraw puts the name in once it comes. The fake game has
  no GetItemInfo global either. Code of its own that asks again on
  GET_ITEM_INFO_RECEIVED stops on `success == false` and after a few tries,
  as ns.WaitForItem does.
Why: Our auction house asked the GetItemInfo global, which Forever lacks, so
  the Lists tab showed item numbers in place of names. Buy's Upgrades Only
  asked again for an item the game never loaded, and drew the list five
  times a second (2026-12-19).

## The TOC, or a file added, removed or renamed
Files: \.toc$
Check: The reply says the game needs a full restart, not /reload. A new
  file is listed in the TOC in the right load order.
Why: A /reload does not pick up new files.

## A release version
Lines: RELEASED_VERSION|^## \d+\.\d+\.\d+
Check: ns.RELEASED_VERSION in Core/Init.lua matches the newest version in
  CHANGELOG.md (`python tools/check_release.py`).
Why: A checkout must show the real version number.

## A release PR
Lines: X-Curse-Project-ID|Changelog for
Check: No PR is titled "Changelog for X.Y.Z", and none is merged, before
  the owner says "push to curse". The TOC keeps
  `## X-Curse-Project-ID: 1866435`.
Why: Merging a PR with that title tags it and uploads to CurseForge.

## A search of ours that never answers
Lines: SearchForItemKeys|SendBrowseQuery|SearchForFavorites|SendSearchQuery|RequestMore|QueryOwnedAuctions|QueryBids|StartCommoditiesPurchase|CLAIM_WAIT|ANSWER_WAIT|BUY_WAIT
Check: An ask of ours that the game drops, or that nothing answers, is
  asked once more (`AskAgain` in each file), never twice, and a second loss
  settles so no screen stays on "Searching" or a dead button.
  `tools/test_ah_lost_guard.lua` reads the code for it: a new kind of ask
  goes on its list. A list search Tradeskills sends for the player is taken
  as ours for a little over its `ShoppingLists.SEARCH_WAIT`
  (`AuctionSearch.LIST_CLAIM_WAIT`): change both together. In tests, step
  time in small pieces (`RunTimers(0.5)` in a loop): one big jump lets the
  gate give up on an ask before its turn comes.
Why: A lost search left the Buy tab on "Searching" until the player
  searched again (2026-12-13). The same miss was then found in the Sell
  listings, Auctions, Bids, Buy Now's quote and more results (2026-12-14).
  A redraw after a lost ask for more asked again through the list's end,
  every few seconds; `AuctionSearch:More` now refuses while `moreLost`
  (2026-12-19).

## A box the player types in
Files: ^UI/Auction
Lines: SetText|SetCopper|HasFocus|ClearFocus
Check: A redraw never writes over a box the player is typing in, and a box
  that keeps the keyboard still shows the value Post or Buy Now will use.
  A test types, redraws, then clicks.
Why: A redraw wrote over a typed Quantity, Want or Price Each, or a kept
  box showed one number while the button used another (2026-12-14).

## A stack picked from the bags
Files: ^Logic/(SellBags|AuctionSelling)
Lines: isLocked|locked|Find\(
Check: A stack the game's own Sell slot holds is locked, and still lists
  from our Post. Only a stack on the cursor, or one the game is listing
  itself, is truly in use. A test right-clicks the item, then posts.
Why: A right-click in the bags locked the stack in the game's hidden Sell
  slot, and our Post skipped it and did nothing (2026-12-17).

## Room in a money box
Files: ^UI/(Glass|MoneyInput|AuctionSell|AuctionBuyPane)
Lines: CURSOR|MONEY_BOX|SetTextInsets|inputPad|pad|Lay\(
Check: Every money box keeps room for three gold numbers or two silver or
  copper numbers, and for the typing cursor, in all six languages, after its
  inset. Measure numbers at 0.65 of the font size, as the game draws them.
  tools/test_ah_money_room.lua measures it.
Why: The game cuts text that runs past a box's inset; the preview does not,
  so a narrowed silver box showed "7" for 17 only in game (2026-12-17), and
  "4" for 24 after a fix that left no room for the cursor (2026-12-25).

## A button that can do nothing
Files: ^Logic/Auction
Lines: return false
Check: A click on a lit Post, Buy Now or Cancel that sends nothing says why
  in chat, or draws the button grey.
Why: Post did nothing, with no words, when the stack was in use, the game
  refused the listing or a listing was lost (2026-12-25).

## A price for one or for all
Lines: buyoutAmount|bidAmount|minBid|unitPrice|numOwnerItems|containsOwnerItem
Check: 0 copper means none. A bid-only listing's bid is never a price to
  post or buy at. A commodity's own buyout comes as the price of one while it
  is up and as the price of the whole stack once it sold. A
  commodity price level can hold some of the player's units and some of a
  rival's: count only the rival's part as buyable, and mark the player's
  part.
Why: Bid-only bids became Price Each, shared levels were skipped, and the
  player's own commodity buyouts showed as the price of one (2026-12-14).
  Sold stacks then showed many times too much (2026-12-28).

## The auction house closing
Lines: AUCTION_HOUSE_CLOSED|OnAuctionHouseClosed|AuctionHouseClosed
Check: Only `Logic/AuctionHouse.lua` hears AUCTION_HOUSE_CLOSED. Everything
  else lets go through `ns.OnAuctionHouseClosed(fn)`, which runs for every
  way ours closes. `tools/test_ah_closeways.lua` guards it.
Why: Closing ours by its own close left searches, picks and Confirm
  buttons from the last visit (2026-12-14).

## An event anyone can cause
Lines: RegisterEvent\("(AUCTION_HOUSE_AUCTION_CREATED|COMMODITY_PURCHASE_|AUCTION_HOUSE_PURCHASE_COMPLETED|BID_ADDED|AUCTION_CANCELED|AUCTION_HOUSE_SHOW_ERROR|OWNED_AUCTIONS_UPDATED|BIDS_UPDATED)
Check: These come for a listing, buy, bid or cancel made anywhere: ours,
  Tradeskills', another addon's or the game's own window. Take one as ours
  only when we sent it, and forget what we sent when the game refuses it,
  its wait runs out or the auction house closes. One not ours leaves a
  typed number be, and a list coming in touches only its own tab's
  Confirm.
Why: A refused Post was counted when the next auction went up, a buy made
  elsewhere wiped the number typed on Buy, and the player's auctions
  coming in dropped a Confirm on Bids (2026-12-15).

## Work for a tab out of sight
Files: ^Logic/Auction
Lines: Gate\(\):Request|AskListings|Reload\(|:Query\(
Check: A tab out of sight (another tab, folded, or the game's window in
  use) sends nothing over the shared channel; it asks when it shows again
  (`AuctionWindow:OnShown`, or `IsShowing` and a stale mark).
Why: The Sell tab searched for its item after every listing, even with
  the game's window in use (2026-12-15).

## A switch and its label
Lines: Glass\.Switch\(|kit:Switch\(
Check: The label ends in a colon in every language (`L.Format("%s:", words)`
  for a name the game gives without one). The row shows only while the
  switch can do something, and what the player picked stays in the save
  while it is out of sight.
Why: The Filter menu's switches had no colon beside "Level Range:", and
  Settings offered a switch for each readout of an addon that wasn't
  loaded (2026-12-21).

## A hook on a sister's call
Lines: TS:After\(|TS:AfterArgs\(|hooksecurefunc
Check: A hook taken from an event that fires more than once (ADDON_LOADED)
  hands over the same function each time, or is taken once. A click in a
  sister with no game event (a job put away, a craft queued) reaches its
  readout through such a hook.
Why: The craft queue's hook added a new function for every addon loaded,
  so one change asked for its redraw dozens of times, and Butler's job
  count kept a character's jobs after they were put away (2026-12-21).

## A Confirm on the same button
Lines: \barmed\b|L\["Confirm"\]
Check: A button that turns into Confirm after the first click ignores a
  second click that comes as part of a double-click (`ns.HoldConfirm`,
  `ns.ConfirmHeld`) and is grey until then (`SetWaiting`). The button that
  was clicked is the one that reads Confirm. It lets go when its tab or the
  auction house closes. A test clicks twice at once, then again later.
Why: The Sell form's Confirm sat under the mouse where Post was, so a
  double-click on Post listed a price far under value without the ask
  (a reviewer's catch, 2026-12-21). Buy, Bids, Auctions and Lists had the
  same gap, and a list's Delete stayed on Confirm until the next visit
  (2026-12-22).

## A number that moves with the clock
Files: ^Read/
Lines: Readouts\.Register
Check: A readout whose number changes with time alone (gold an hour, the
  time to the next level) is marked `clock`, and is read again when the
  player moves. Nothing runs on a timer while the player stands still.
Why: Both stood still on the bar until the next loot, an hour out of date
  (2026-12-22).

## A random suffix in an auction key
Lines: SetItemKey|itemKey\.itemID|browseResult|minPrice|GetPrice\(|:Price\(|SetItemByID
Check: "of the Monkey" is part of the key (`itemSuffix`), so a price asked by
  item ID alone is every suffix's together: ask by the suffix too. A key's
  own card (`SetItemKey`) leaves the random stats out: show the card of
  `C_AuctionHouse.GetItemKeySampleLink(itemKey)`, as the game does. A Snipe
  find names its suffix (`find.suffix`): its card is Tradeskills'
  `Snipe.LinkOf(find)`.
Why: Every suffix showed one mixed value, and our auction house's hovers had
  no stats (2026-12-28).
