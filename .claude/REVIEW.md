# What a review looks for in Blackthornes UI

A fresh reviewer reads this before reading a pull request's diff. The
reviewer has not seen the work, so it judges the code, not the plan behind
it. Step 5 of `.claude/skills/verify/SKILL.md` says how to start one.

Report only real problems, each with the file and line, what goes wrong for
the player, and how sure you are. Leave out style and taste. Say "nothing
found" when nothing is found.

## The most important

1. **Lost or broken saved data.** The saved data (`BlackthornesUIDB`) belongs to
   the player. A renamed
   or removed key, a value written in a new shape that old code or an old
   save can't read, a wipe, or a write under the wrong character is the
   worst bug there is. A character is its GUID, never a name; a GUID the
   client won't read means write nothing.
2. **Lua errors.** A nil read, a wrong argument count, a typo in a name, a
   client value read outside a pcall (Forever hands out secret values in
   instances that raise when touched), an event not registered through
   `ns.RegisterEvent`.
3. **A broken feature.** Follow the player's steps through the change:
   open the window, click, fire the event twice, log in with an old save,
   use a German client. A path the diff forgot is a bug.
4. **Calls between addons.** A call another Blackthornes addon makes here,
   or one made from here, that changed name or shape on one side only.
   A file shared with the sisters (CLAUDE.md lists them) changed here alone.
5. **Slow play.** Work on a timer or OnUpdate that rebuilds a whole list,
   map or set of markers when one thing moved; an event burst not
   coalesced; work for a hidden window.

## Blackthornes UI in particular

- Never Hide, Show, SetPoint or call an update function on a game frame. The game's auction house is only faded, never in a fight.
- The bar's frame name `BlackthornesUIBar`, the folder name and the eleven pictures in `Media/` stay as they are: the five addons find them by name.
- Every read of a sister goes through `Read/<Addon>.lua` inside a pcall. Gold is real: a post, buy, bid or cancel happens only from the player's click, through the one auction gate.

## Rules a diff can break

- **Player words** are plain and warm, sixth grade: no em-dashes, no hype,
  no questions to the reader. A new `L["..."]` key has a line in all six
  languages. Labels are Title Case ending in ":".
- **Privacy.** The repo is public. No person's name, no data site, no other
  addon by name except TomTom, TradeSkillMaster and Auctionator. Nothing
  from the owner's PC (saved variables, paths, keys).
- **Sounds** ask `ns.Muted()`. **Colors** come from keys in
  `UI/Theme.lua`, and every piece is drawn by `UI/Glass.lua` (buttons by
  `Glass.Button`): the smoked glass look, not the five addons' brown and
  gold.
- **Big features start switched off.** A change may not alter a player's
  settings or delete an item.
- **A bug fix has a test** that fails without the fix.

## What not to report

- Old problems the diff did not touch, unless the change makes them worse.
- Wording taste, naming taste, or a different way to do the same thing.
- Anything `check_house_rules.py` or the tests already catch and pass.
