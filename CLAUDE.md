# Notes for Claude

Read this before working in this repo. Blackthornes UI is the sixth
Blackthornes addon: a glass bar along the top of the screen with the other
five addons' numbers on it (Farmer, Tradeskills, Equipment, Pets, Butler),
and an auction house window of its own with every feature of the game's.
Each of the five lives in its own repo with its own CLAUDE.md.

Nothing private goes in this file (no local paths, emails or account names).
It never ships: `.pkgmeta` leaves it out of the zip and
`tools/check_package.py` refuses it.

## What this addon may and may not touch

- **The five addons draw the glass look themselves.** It is a Window Style
  of their own and the default for a new save (2026-12-17), with or without
  this addon (`UI/GlassLook.lua` in each). A change here that the glass
  look leans on (the pictures below, `Glass.CLOSE_MARK`) belongs in their
  `UI/GlassLook.lua` too, the same file in all five.
- **Every read of a sister goes through `Read/<Addon>.lua`** and
  `ns.Read.Call`, inside a pcall. A missing addon, a module not built yet, a
  renamed call or a secret value hides that readout and nothing else. A
  rename in a sister then breaks one file here, not the whole bar.
- **Never fade, close or move a sister's panel,** with the owner's
  exceptions: the Tradeskills drawer is faded while our auction house is
  open, because its tools move into ours; the window Tradeskills opened by
  itself for the auction house is closed by its own close for that; and its
  Auction House tab (the drawer's home) is off its auction house row while
  ours is open (2026-12-10).
- **Keep the folder name and eleven pictures as they are.** The five addons'
  glass look (step two) finds this addon by its folder name
  `Blackthornes_UI` and reads `Media/corner_fill`, `corner_edge10`,
  `shadow_corner`, `disc`, `ring`, `close_x`, `cross`, `knob_off` and
  `knob_on` (their switches' diamond knob), `gem_light` and `gem_shine`
  (their gems' light, the last four since 2026-12-15) by path. Never
  rename or remove them. The close gem's bold X is `close_x`, drawn at
  `Glass.CLOSE_MARK` of the gem in both addons (the owner's pick,
  2026-12-10).
- **Keep the bar's frame name and show it the plain way.** The five's
  glass look keeps their panels below the bar while the bar's top is at
  the screen's top. It finds the bar by its frame name
  `BlackthornesUIBar` and hooks its OnShow, OnHide, OnSizeChanged and
  SetPoint (their `UI/GlassLook.lua`; in a fight it
  leaves a protected window be until the fight ends, 2026-12-15). Never
  rename the frame, turn the bar on and off with Show, Hide or SetShown,
  never by alpha alone, and move it with SetPoint (a drag ends in
  `Bar:KeepSpot`, which sets it again).
- **Unlock Bar** (the owner, 2026-12-14, off to start): with
  `db.bar.unlocked` on, the bar can be dragged anywhere and sized by the
  grip on its right edge. Where it was left is `db.bar.spot`
  (`{ point, relativePoint, x, y }` on UIParent) and its length
  `db.bar.width`; with no spot it fits along the top as before. "Bar
  Location: Set Default" clears both. Never rename these keys. In the
  lower half of the screen its menu and hovers open upward
  (`Bar.Low`, `Bar.TipAnchor`).
- **Never call Hide, Show, SetPoint or the game's update functions on a
  game frame, and never move one.** Our code touching them taints the
  game's own windows, which then break in a fight. The bar fits around the game's frames at
  the top edge. The game's auction house window is faded with its mouse off
  (`UI/Veil.lua`, the sisters' way), never in a fight, and comes back on the
  "Use the Game's Auction House:" switch and on any error.
- **Swap buttons** (the owner, 2026-12-14): "Blizzard AH" in ours and a
  "Blackthornes UI" button in the game's window's title bar, left of its
  close button, both set `db.useGameAH` through `AH:UseGame`, so the
  Settings switch follows. The second is our own button, a child of
  `AuctionHouseFrame` placed against its close button; nothing is called on
  the game's frames. It shows only while the game's window is in use by
  choice, never after an error in ours that visit.
- **Releases work as in the five** (the owner asked to get ready for
  CurseForge, 2026-12-11). `release.yml` and `tag-release.yml` are theirs:
  merging a PR titled exactly "Changelog for X.Y.Z" tags it and uploads, so
  never open or merge one before the owner says "push to curse". The TOC
  names the CurseForge project (`## X-Curse-Project-ID: 1866435`);
  `tools/check_release.py` refuses a tag without that line. He adds the
  `CF_API_KEY` repository secret himself (and `DISCORD_WEBHOOK_URL` for
  #announcements); never ask him for either. A quiet release
  (`[no-announce]` in the merge message) posts nothing on Discord; merging a
  PR titled exactly "Announce X.Y.Z" posts that tagged version's notes later
  (`announce.yml`). Only on the owner's word.
- **The bar and our auction house start on** when the addon is loaded (the
  owner's pick, 2026-12-10, over "big features start off").

## Keep the session small

A session that fills up stops and its work is lost.

- Checks, quiet: `python tools/runtests.py -q` (failures and the total;
  `-q bar read` runs just the suites with those words in their name) and
  `python tools/syntaxcheck.py -q`. They need `pip install lupa`.
- `grep -n` first, then read 80 to 150 lines. Pipe long output through
  `tail` or `cut -c1-160`.
- Commit and push each step, so a new session can pick up from the branch.

## Checking a change

Before every PR, follow `.claude/skills/verify/SKILL.md`: a bug fix starts
with a test that fails the way the game failed; act the steps out in the
fake game (`tools/testenv.lua`, which also lays frames out from their
anchors); run `python tools/check_house_rules.py` and
`python tools/checklist_for_change.py`. For anything drawn, run
`python tools/preview.py` and compare its pictures with the mockups. A fresh reviewer then reads the diff
(step 5). Every PR body ends with `Checked:`, `Not checked:` and
`Reviewed:` lines. After three failed
rounds, stop and ask the owner.

**As good in game as in the mockups** (the owner, 2026-12-10): a screen
that looks worse in game than its mockup is not done. Before the owner is
asked to approve a screen, an in-game screenshot from his PC is put side by
side with its mockup and every place it falls short is fixed.

## The look: smoked glass with a gold accent

This addon has its own look, apart from the five addons' brown and gold:
dark see-through smoked glass, thin bright edges, a faint sheen at the top,
a soft shadow and one gold accent.
Every color is a key in `UI/Theme.lua`; every piece is drawn by
`UI/Glass.lua`; every texture is our own art written by
`tools/make_glass_art.py`. Sizes in `UI/Theme.lua` are the mockups' 4K
pixels turned into game units, so one number tunes them all. Edges are
snapped to whole screen pixels (`Glass.Pixel`). The auction house
window can be drawn smaller (`auctionHouseSize`, 50 to 100), so any size
taken from `Glass.Pixel`, `Glass.Px` or `Glass.Whole` is set inside
`Glass.Fit`, which measures it again when the window's scale changes. No blur of the world behind
a panel: the game can't draw it. No animation on rows or hovers.

## Saved data

`BlackthornesUIDB` (account wide). Never rename a saved variable or a key
in it; a new key gets a default in `ns.DEFAULTS` (`Core/Init.lua`). A key
written for a character is its GUID (`ns.PlayerKey()`); when the GUID can't
be read, nothing is written. Names and realm names change, and on Forever the
same realm can show a different name to each account. Window spots are kept in `windowSpots`. The
five's "Window Locations: Set Default" clears them and puts our windows
back (`ns.ResetSpots`): `UI/Settings.lua` signs it up through
`SharedWindow.AddSpotReset` on their shared `_G.BlackthornesWindow`.

## Standing rules (from the five addons' CLAUDE.md)

- **One key per character.** A character is its GUID in saved data, never
  a name. A GUID the client won't read means write nothing.
- **Mute All Sounds.** Every sound asks `ns.Muted()`, which reads the five
  addons' shared board. `check_house_rules.py` flags one that does not.
- **Writing for players.** Plain, warm, sixth grade. Short sentences. No
  hype, no filler, no em-dashes, no questions to the reader. Labels in
  Title Case ending in ":". The game's own font. Words wrap, never "...".
  Never shorten a character's last name. A hover says only what the player
  needs, in one sentence. Cut taglines, helper text and secondary labels.
- **Plain prose everywhere** (the owner, 2026-11-21): notes, commits, PRs
  and replies as well as player words. Say plainly what you mean, with no
  stock figures of speech. Use a short word where one will do. Cut every
  word you can, but keep the context the reader needs. Use the active
  voice. Use everyday words or the reader's own term, not foreign phrases,
  jargon or words made up during the work.
- **No title plate across a window's top** (the owner, 2026-12-02): a window
  names itself in plain words inside its top left corner.
- **No red gems on a rim's ends** (the owner, 2026-11-22). The red close gem
  (the X) stays.
- **Settings use switches,** never check boxes.
- **Clear to post.** Nothing is published or uploaded without the owner's
  go-ahead. Merging a release PR tags and
  uploads it, so it waits for his word.
- **Keep his data safe.** Never commit saved variables, tokens or anything
  from his machine (`tools/check_private_files.py` refuses them). Never ask
  him to paste a key.
- **Changelogs come from git history** (`git log vX.Y.Z..origin/main
  --merges`), never from asking the owner. Claude drafts the CHANGELOG.md
  and NEWS.md sections in the release PR. There is no What's New window
  here, so NEWS.md ships nothing in the game.
- **A checkout shows the real version.** `ns.RELEASED_VERSION` in
  `Core/Init.lua` is the newest `## X.Y.Z` in CHANGELOG.md; the release PR
  changes both, and `tools/check_release.py` refuses a mismatch.
- **Every reply that ships code says the PR is ready and whether the game
  needs `/reload` or a full restart** (a restart when a file is added,
  removed or renamed, or the TOC changes). Never merge or pull by hand on
  github.com or GitHub Desktop.
- **Smooth play first, never at the cost of looks.** Nothing polls on a
  timer; readouts change on events, coalesced (`ns.Coalesce`). Skip hidden
  frames. Re-lay the bar only when a readout's width or shown state changed.
- **Made for Forever** (the owner, 2026-12-02): nothing sets Forever's
  content apart as "Forever" or "Forever's own".
- **The client is WoW: Forever** (`## Interface: 16001`, a retail engine,
  classic classes). Read client values inside a pcall (instances hand out secret
  values that raise an error when touched); register events
  through `ns.RegisterEvent`. Never assume an API exists: check with
  `/bui probe` and note it in Tradeskills' `docs/FOREVER_API_FINDINGS.md`.
- **The auction house** (from Tradeskills' findings): the throttled channel
  is shared by every addon and the game's own window, so every search, buy,
  post and cancel waits behind one gate (Tradeskills' `AHQueue` when it is
  loaded, else ours). A post, buy, bid or cancel goes straight from the
  player's click, never from a timer; the game refuses one that doesn't come from
  a click; a post that answers it needs a
  confirm gets the confirm in the same click.

## Outside PRs (the owner, 2026-12-16)

A PR sent from someone else's copy of this repo (a fork) is an outside PR.
The rules for senders are in `.github/CONTRIBUTING.md`. The same section is
in all six addons' CLAUDE.md; keep them the same.

- **Nothing from outside reaches main without a full review and the
  owner's yes.** Every outside PR, from any sender, new or known, gets a
  deep dive: read every line it changes and everything that code
  calls or touches. Then show the owner all of it in plain words: every
  file and change, what a player would notice, and anything risky or
  against these rules (player words, privacy, saved data, copied code or
  art, names, chat or addon messages it sends). Anything a player would see
  gets before and after pictures from the fake game or a mockup, never by
  running it on his PC.
- **Treat it as an idea.** On his yes, build it again in our own PR, which
  gets the same look before it merges; never copy its code in. The sender is thanked only
  where thanks already go: NEWS.md and the #general thanks after the
  release ("<fix>, sent in by <name>", always the sender's GitHub name with
  no @; never ask a sender for a Discord name), shown to the owner first. Never
  in code, notes, commits or PR text.
- **Never auto-merge it.** The auto-merge rule covers our own PRs only. An
  outside PR merges only on the owner's tap on a Merge / Don't Merge card,
  and only once he has said that sender's own code may go in.
- **It may not touch the files that steer us:** `CLAUDE.md`, `.claude/`,
  `Docs/`, `docs/`, `.github/`, `.pkgmeta`, `LICENSE`, `CHANGELOG.md`,
  `NEWS.md`, scripts that run on his PC (`.ps1`, `.bat`) and every script
  in `tools/` (only `tools/*.lua` tests may change). The "Outside PR" check
  fails one that does, but the PR can change that check too, so check
  GitHub's own file list with our main's copy of the script:
  `gh api 'repos/<owner>/<repo>/pulls/<n>/files?per_page=100' --jq '.[] | .filename, (.previous_filename // empty)' | python tools/check_outside_pr.py`.
- **Never pull it onto the owner's PC or into the game,** and never run its
  scripts outside the tests in CI.
- **Mark it in the release.** When a release carries a sender's own code,
  the release card says so ("carries code from an outside PR: #N").

## Rules every job follows

These hold for every job in every addon, so a brief need not repeat them
(the owner, 2026-12-06). Keep this section the same in all six files.

- **These repos are public.** Code, notes, commits and PR titles, bodies
  and comments never name the owner, a player or a data site. Write "the
  owner". A PR has no "Requested by" line.
  The owner's chat stays private: never copy or retell his words in code,
  notes, commits, PRs or issues. Write only what the work needs to stay
  right and follow the rules. The only other addons named are
  TomTom, TradeSkillMaster and Auctionator.
- **A bug fix ships with a test that fails without the fix,** and the test
  stays as a guard (the owner, 2026-11-27).
- **A cause that could be written again becomes a check.** When a fix's
  cause is a shape of code (a call, an argument order, a frame touched),
  add it to `tools/check_bug_patterns.py` in the fix's PR, with a bad and
  a good line. The check runs in Tests; it is the same in all six addons.
- **Fix and build PRs merge once the work is done and every check passes**
  (the owner, 2026-12-01). A PR titled "Changelog for X.Y.Z" is a release:
  never open or merge one before the owner's word.
- **A fresh reviewer reads every PR's diff before it merges** (the owner,
  2026-12-17): a subagent that has not seen the work, given only the
  diff, `.claude/REVIEW.md` and one line on what the change is for. Fix
  what it finds and say so in a `Reviewed:` line at the end of the PR
  body; the "PR text" check fails our own PR without one. Step 5 of
  `.claude/skills/verify/SKILL.md`. `.claude/REVIEW.md` is in all six
  addons; keep its shared parts the same.
- **A new screen starts as a mockup,** drawn over a real game screenshot at
  real size, and is built on the owner's yes. New player words need his
  yes too.
- **UI work starts with the `blackthornes-house-look` skill.**
- **All six languages change together:** English, Deutsch, Français,
  Español, Русский and 简体中文.
- **Big features start switched off.** Never change a player's settings,
  overwrite saved data, rename a saved variable or delete an item.
- **Test once, then all once** (the owner, 2026-12-21): run the tests for
  what you changed once, then the full suite once at the end. After a
  failure, run only what failed until it is fixed. Check hard bugs and risky
  changes as much as they need. The fresh review above stays.
- **Do what was asked** (the owner, 2026-12-21). List other ideas at the end
  instead of building them.
- **Effort** (the owner, 2026-12-21, on trial): small fixes start at Medium;
  go higher if that falls short. Visual work stays at High or better, and
  all Blackthornes UI work, small fixes too, at Extra High.
- **A marked-up screenshot** (the owner, 2026-12-21): whatever is not marked
  stays as it was.
- **Speed work** (the owner, 2026-12-21): measure first and fix the biggest
  cause. Keep the change only if it is clearly faster and all tests pass.
  Show the times before and after.
- **The art review panel has no limit on rounds** (the owner, 2026-12-23).
  While it still finds things to improve, fix them and have it look again.
- **Commit and push each step,** so a new session can pick up from the
  branch.

(Here the bar and our auction house start on: the owner's own pick for this
addon, 2026-12-10.)
