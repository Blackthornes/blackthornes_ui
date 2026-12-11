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
