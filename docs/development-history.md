# Development history

Log entries from published releases, newest first.
## 2026-11-30: Published 0.2.0

- Pushed `master` and tag `v0.2.0` (commit `7c30a79`). Workflow run
  46572349577: checks and release passed. The packager uploaded
  `SkirmishLog-v0.2.0-forever.zip` to CurseForge project 1837681 as 1.60.1,
  Release ("Success!"), and created the GitHub Release with the same ZIP.
- The downloaded ZIP holds one `SkirmishLog` folder with the 13 tagged addon
  files, identical to the tag apart from line endings.

## 2026-11-30: Release preparation 0.2.0

- User asked to push a new release after reporting the new look, collapse,
  and minimap button "look good" in game. Recorded as release authorization;
  the full in-game checklists below (and the pin note) were not confirmed
  item by item.
- Version 0.2.0: minor, for the new look, minimap button, and settings menu.
  TOC version, CHANGELOG, `changelog-0.2.0.md`, `UPLOAD-GUIDE.md`, and
  `curseforge-description.md` updated (the description also had an outdated
  pin note). Screenshots in `release/screenshots/` still show the old look.
- Runtime files: only the TOC version differs from the tested build `34e3136`.
- Local: checks pass.

## 2026-11-30: Damage-meter look

- The main window and the fight window (Detail.lua) are drawn like the
  client's built-in damage meter; the old look is removed.
- New `Skin.lua` (TOC change: restart the client, `/reload` is not enough)
  holds the shared parts. Atlases, fonts, and button sizes and anchors were
  read from the client's `DamageMeterSessionWindow1` with a temporary dump
  command, since removed. Row size, icon size, and text insets are secret
  there, so they were measured from a screenshot (row 16, icon 24x16, name
  inset 3, value inset 5, right margin 11). Row spacing (2) is a guess.
- Header: zone title opens the game's dropdown menu (`MenuUtil`) of zones,
  with totals in its tooltip; C = Clear (two clicks); gear = settings menu
  (lock, alerts, sound, minimap button, close); red = collapse to the header
  (`db.window.collapsed`; the window is pinned by its top-left so the header
  stays put, and the open height is kept). The expand art
  `UI-QuestTrackerButton-Expand-All` is assumed from the collapse art's name.
- New `MinimapButton.lua` (TOC change, restart the client): left-click
  toggles the window, right-click opens settings, drag moves it
  (`db.minimap.angle`, `db.minimap.hide`); `/skirmish minimap` toggles it. Fight window: player name and record in
  the header, red = close, meter bars with spell icons.
- Class icons: the client's `classicon-*` atlas, else `CLASS_ICON_TCOORDS`,
  else a question mark.
- Saved variables from the test builds may still hold `style` and a large
  `meterDump`; the addon ignores both.
- `scripts/check.ps1` passed (luacheck on 10 files, all 6 Lua suites, TOC
  check), and `git diff --check` is clean. Committed together with the pin-note
  changes (they share files). User reported the new look, collapse, and
  minimap button "look good" in game; in-game acceptance of the full checklist
  is still pending. The release screenshots in `release/screenshots/` show the
  old look. No version change.

## 2026-11-28: Test session (pin note)

- Base commit `6615d8a`; `git status --short` clean apart from this entry.
- Moved the client junction
  `C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/SkirmishLog`
  from the old clone at `OneDrive/Documents/ChatGPT/wow-addons-ForeverHitList`
  to `<repository>/SkirmishLog` (link only, no real folder, so no backup);
  all 11 files match by SHA-256 through it. The client was closed.
- Checklist:
  - Right-click a player row: map pin set, chat box opens on General with
    `<pin> <Horde|Ally> <name> <class> (<level>).`; class and level left out when
    unknown. Players fought before this build show the side opposite yours.
  - Right-click a fight in the fight window: same note.
  - Press Enter: the pin link posts and is clickable for others.
- In-game acceptance pending.

## 2026-11-28: Published 0.1.1

- Pushed tag `v0.1.1` (commit `d1c2551`). Workflow run 46168328645: checks
  and release passed. The packager uploaded `SkirmishLog-v0.1.1-forever.zip`
  to CurseForge project 1837681 as 1.60.1, Release ("Success!"), and created
  the GitHub Release with the same ZIP.
- The downloaded ZIP holds one `SkirmishLog` folder with the 11 tagged addon
  files, identical to the tag apart from CRLF line endings.

## 2026-11-28: Release preparation 0.1.1

- User asked to push a new version. Recorded as release authorization, not
  in-game confirmation: the General chat share (and the 0.1.0 items pending
  in game) have not been confirmed in game.
- Version 0.1.1: patch, since the only player-facing change adjusts the
  existing map pin share. TOC version, CHANGELOG, `changelog-0.1.1.md`, and
  `UPLOAD-GUIDE.md` updated; the CurseForge description already describes
  General chat. Screenshots in `release/screenshots/` are new since 0.1.0.
- Runtime files: only the TOC version differs from the test build `1e5c993`.
- Local: checks pass.

## 2026-11-28: Map pins open on General chat

- User asked for the right-click pin share to go to General chat, and chose
  to keep pressing Enter to send (no automatic posts).
- Now `PutInGeneralChat` finds the General channel by name in
  `GetChannelList` (any number), picks the chat box (`ChooseBoxForSend`),
  activates it, sets `chatType` CHANNEL and `channelTarget`, updates the
  header, and fills in the pin text. `ChatFrameUtil.*` is used where the
  client has it, else the `ChatEdit_*` globals. Not in General, or the box
  cannot be switched: the plain chat box opens as before, and the chat
  message says which.
- Local: checks pass. In game, pending: the box header reads General, and
  Enter posts the pin link there.


## 2026-11-28: Published 0.1.0

- Pushed tag `v0.1.0` (commit `77c9dda`). Workflow run 46163461591: checks
  and release passed. The packager uploaded `SkirmishLog-v0.1.0-forever.zip`
  to CurseForge project 1837681 as 1.60.1, Release ("Success!"), and created
  the GitHub Release with the same ZIP.
- The downloaded ZIP holds one `SkirmishLog` folder with the 11 tagged addon
  files, identical to the tag apart from CRLF line endings.
- CurseForge moderation and the project page (description, logo,
  categories) are handled on CurseForge.

## 2026-11-28: Release preparation 0.1.0

- User asked to publish to CurseForge (project 1837681, token secret set).
  Recorded as release authorization, not in-game confirmation: the map pins,
  the SkirmishLog rename and migration, and the damage-meter items marked
  pending above have not been confirmed in game.
- Version 0.1.0 (the TOC's development version; first release). TOC notes
  updated for map pins; `## X-Curse-Project-ID: 1837681` added. CHANGELOG
  dated; `release/changelog-0.1.0.md`, `curseforge-description.md`,
  `UPLOAD-GUIDE.md`, and `project-icon.png` prepared earlier today.
- Runtime files match the in-game test link (same folder through the
  junction); this commit changes only the TOC metadata and documentation.
- Local: checks pass.

## 2026-11-28: Full rename to SkirmishLog

- User asked to rename the `ForeverHitList` folder and every other use of
  the old name. Now: folder and TOC `SkirmishLog`, saved variable
  `SkirmishLogDB`, frames `SkirmishLogFrame`, `SkirmishLogDetail`,
  `SkirmishLogZoneMenu`, and `/skirmish` as the only command (user chose to
  drop `/fhl` and `/hitlist`). Packaging, CI, checks, tests, and docs follow.
  Dated entries below keep the old name as written at the time.
- The local repository folder is still `wow-addons-ForeverHitList`; the
  GitHub repository is `skirmish-log`.
- Local: checks pass.
- In-game setup, with the client closed (user asked): removed the
  `AddOns/ForeverHitList` junction (a link, so no folder backup needed) and
  linked `AddOns/SkirmishLog` -> `<repository>/SkirmishLog`; all 11 files
  match by SHA-256 through it. Saved data: `SavedVariables/SkirmishLog.lua`
  is a copy of `ForeverHitList.lua` with `ForeverHitListDB` renamed to
  `SkirmishLogDB` on line 2, the only change. `ForeverHitList.lua` is kept,
  plus `ForeverHitList.lua.pre-skirmishlog-backup`.
- In game, pending: the AddOns list shows Skirmish Log enabled, and the
  earlier fights appear.

## 2026-11-27: Pin any fight from the player row

- User asked to allow pinning regardless of win, loss, or draw. The player
  row's right-click now pins the newest fight with that player that has a
  location (`LatestLocated`, was `LatestLoss`); the fight list already
  allowed any outcome. The chat note follows the outcome. The health and
  mana recording added earlier today was reverted at the user's request.
- Local: checks pass.

## 2026-11-27: Share a map pin where you lost

- User asked to right-click after a loss and quickly create a shareable map
  marker.
- Now each saved fight keeps `where = {map, x, y}` (`C_Map.GetBestMapForUnit`
  and `GetPlayerMapPosition` when it is saved; a loss is saved at
  `PLAYER_DEAD`, so it is the death spot). Right-click a player row: pins
  their newest loss with a location. Right-click a fight in the fight
  window's list: pins that fight (any outcome). Pinning sets the client's
  user waypoint (`C_Map.SetUserWaypoint`, super-tracked) and opens the chat
  box with the waypoint's hyperlink plus "<name> (<level> <class>) killed me
  here"; nothing is sent automatically. Without the waypoint API the
  `worldmap:` link is built by hand. Older fights and hidden positions
  report "No location was saved".
- Local: checks pass. In game, pending: position reads on Forever, the pin
  shows on map/minimap, the link opens the map for whoever clicks it, and
  the chat box opens (`ChatFrameUtil.OpenChat` or `ChatFrame_OpenChat`).

## 2026-11-27: Split damage dealt by spell when you also hit others

- In game (user): a fight showed one "Your attacks" bar (your whole damage
  did not match your damage on them).
- Now each of your casts during a fight is counted by target (`castAt`,
  `castElsewhere`, by spell ID, saved with the fight). When the totals do not
  match, your meter `DamageDone` spells minus those cast only at other
  targets (spells never cast, such as melee and procs, stay) are scaled to
  your exact total on them; `meter.done.estimated` is set and the bar tooltip
  says the split is estimated. "Your attacks" remains only if nothing is left.
- Limits: a proc or melee that only hit an NPC still counts toward the split;
  a meter spell ID that differs from the cast's ID is kept.
- Local: checks pass. `/reload` loads it. Fights saved before this have no
  cast targets and scale all your spells.

## 2026-11-27: Meter data seen in game

- In game: damage taken now works. `/fhl meter` after a fight (session 101):
  `DamageDone` has you (14) with spell 1280346 for 14 and a
  blank `unitName`; `EnemyDamageTaken` has the enemy (their full name,
  with surname) with one entry, spell 0, `unitName` your own name. So the meter
  does not name the target of your spells; the breakdown relies on your whole
  damage matching your damage on them, and one bar was correct for that
  fight. Also hitting an NPC still gives one "Your attacks" bar.
- Blank meter names are now treated as missing (a blank attacker list on the
  enemy would have counted as "not you").
- Local: checks pass. `/reload` loads it.

## 2026-11-27: Fix meter fields (no damage taken, "Spell 0")

- In game (user report): a fight saved no damage taken, and damage dealt
  showed one bar "Spell 0".
- Cause, from Details (`parser_nocleu1.lua`): `creatureName` on a meter spell
  names a pet or guardian, not the attacker; the other side of an entry is
  `combatSpellDetails.unitName`. Damage taken was filtered on `creatureName`,
  so nothing matched. `EnemyDamageTaken` spells are one entry per attacker
  (spell ID 0), not per spell.
- Now: damage taken keeps your `DamageTaken` spells whose `unitName` is that
  player. Damage dealt total is your entry (`unitName`) in their
  `EnemyDamageTaken`. The breakdown is your `DamageDone` spells whose
  `unitName` is that player; else all of them when your whole damage that
  fight is within 2% of that total; else one "Your attacks" bar. Spell ID 0
  is treated as no spell.
- `/fhl meter` now lists spells for every source with `unit` and `pet`.
- Local: checks pass. `/reload` loads it. In game, pending: whether
  `DamageDone` spells carry the target in `unitName` (decides whether the
  breakdown survives also hitting an NPC). The earlier fight keeps its
  "Spell 0" data; clear it if wanted.

## 2026-11-27: Spell icons on attack bars

- User asked for attack icons. Each bar in the fight window now starts with
  its spell icon. Meter rows save the icon from the meter's spell ID
  (`C_Spell.GetSpellTexture`, else `GetSpellTexture`) with the fight;
  estimated rows look it up by spell name; "Melee / other" and
  "Auto attack / other" use Auto Attack (6603); anything else shows a
  question mark. Fights read from the meter before this have no saved icon
  and use the name lookup.
- Local: checks pass. `/reload` loads it. In game, pending: icons render at
  the bar's left edge and names look up for enemy spells.

## 2026-11-27: Meter damage only between you and that player

- User asked to remove the fallbacks so damage to a nearby NPC is never
  counted. Removed: dealt falling back to your whole `DamageDone`, and taken
  falling back to every hit on you. Once a fight has meter data, a side with
  nothing between you and that player is empty instead of using the
  all-source estimate; if the meter stays empty for 60 s the fight is saved
  with empty meter data. Kept: when the meter does not name casters, dealt
  counts all damage that player took (other players' too, never an NPC's).
- Local: checks pass. `/reload` loads it.

## 2026-11-27: Renamed to Skirmish Log

- In game (user): damage from the client's meter works.
- User chose the name "Skirmish Log". Display rename only: TOC title, window
  title, chat prefix, docs, and a new `/skirmish` command. Kept on purpose:
  folder and TOC file `ForeverHitList`, saved variable `ForeverHitListDB`,
  `/fhl` and `/hitlist`, and the junction, so records and the test link are
  untouched. A full rename needs a saved-data migration and a new junction.
- Local: checks pass. TOC title changed: restart the client to see the new
  name in the AddOns list; `/reload` updates the window and chat.

## 2026-11-27: Damage from the client's damage meter

- In game (user report): no damage dealt or taken was recorded at all. Likely
  cause (unconfirmed): `UNIT_COMBAT` amounts are restricted during combat, and
  restricted values are skipped.
- Research: the Details build installed for Forever (interface 120105)
  switches to `core/parser_nocleu1.lua` without a combat log and reads the
  client's `C_DamageMeter`. Its saved data on this account lists sessions from
  07:15 today, one per fight, so the meter works on Forever. Details waits
  after combat until the values are no longer restricted, then reads
  sessions by ID: `GetCombatSessionFromID(id, type).combatSources` (name,
  sourceGUID, totalAmount, isLocalPlayer, classFilename) and
  `GetCombatSessionSourceFromID(id, type, guid, creatureID).combatSpells`
  (spellID, totalAmount, creatureName).
- Now: a fight remembers the newest meter session when it starts. When it is
  saved, sessions from then to the newest one (at most six) are read once a
  second after combat, for up to 60 s, and the result is saved as
  `encounter.meter`, replacing the estimate for that side. Damage dealt is
  that player's entry in `EnemyDamageTaken` (your spells only when the meter
  names the caster), else your `DamageDone`. Damage taken is your
  `DamageTaken` spells whose `creatureName` is that player, else all of it.
- `/fhl meter` lists the newest session's sources and top spells for
  `DamageDone`, `DamageTaken`, and `EnemyDamageTaken`; `/fhl status` says
  whether the meter exists.
- Local: checks pass (six suites; stubbed meter, including restricted values
  during combat). `/reload` loads it (no new files). In game, pending: whether
  enemy players appear in `EnemyDamageTaken`, what `creatureName` holds, and
  whether the session at fight start is the right one. Fights saved before
  this have no meter data.

## 2026-11-27: Fight view is the damage meter only

- User asked that clicking a fight show damage like a damage meter and
  nothing else. The main pane now shows only "Damage dealt" and "Damage taken"
  (total and DPS) with one bar per attack. Removed: the outcome and date
  heading, length and levels, the estimate notes, and the "Timeline and casts"
  view with its link. The fight list on the left still shows date, outcome,
  and length.
- Timeline events are still saved; the bars are built from them.
- Local: checks pass (six suites). `/reload` loads it. In game, pending.

## 2026-11-26: Zone menu

- The zone name is now a button that opens a menu of zones with recorded
  fights (most recent first, players and record, current zone marked), plus
  "Back to <current zone>" while viewing another. Zones with no fights,
  including the current one, are not listed. Escape closes it. The `<` `>`
  zone arrows are removed; the menu replaces them.
- Local: checks pass (six suites). In game, pending: menu opens below the zone
  name, scrolls past 12 zones, and switches the list. `/reload` loads it.

## 2026-11-26: First name and surname

- User asked to show "both names" for each player; read as the Forever
  surname. ForeverChat's notes record that display names carry a surname
  ("Hyperion Brood") that API names ("Hyperion") omit; no sibling project has
  found a unit API that returns it.
- Surname sources tried, in order: `C_TooltipInfo.GetUnit(unit).lines[1]`,
  the nameplate's name text, and the mouseover tooltip's first line (via
  `TooltipDataProcessor`, else `OnTooltipSetUnit`). Accepted only as the single
  word right after the API name. Saved as `surname`; the key stays `Name-Realm`.
  Learned surnames are added to existing records in every zone.
- `/fhl name` reports each source for the target (restricted values shown as
  `<restricted>`) to find which one works on this client.
- Local: checks pass (six suites, new `units_test.lua`). In game, pending:
  which source, if any, shows the surname; run `/fhl name` on a player.
  `/reload` loads it (no new runtime files).

## 2026-11-26: Fight window

- Clicking a player now opens a centered, movable 640x400 window instead of a
  panel beside the list: fights on the left (newest first, open one marked),
  the chosen fight's attack breakdown on the right, timeline one click away.
  Escape (`UISpecialFrames`) or `x` closes it; clicking another row switches
  player. It refreshes after new fights even with the list hidden, and closes
  when its player is cleared.
- No new files; `/reload` loads it. Local: checks pass (five suites).
  In game, pending: window opens centered above other UI, both panes scroll,
  Escape closes it.

## 2026-11-26: Damage breakdown (parse) view

- Opening a fight now shows a Details-style breakdown: damage dealt and taken
  with DPS, one class-colored bar per spell (amount, share of total), and a
  hover tooltip with hits, crits, average, and biggest. The previous view is
  one click away as "Timeline and casts".
- Without a combat log, hits carry no spell. Each hit is credited to that
  side's nearest cast from 1.0 s before to 0.2 s after it, else to
  "Melee / other" or "Auto attack / other"; the panel labels this an estimate.
  Damage beyond the saved timeline shows as its own bar so totals match.
- The per-fight timeline limit is now 150 events (was 60).
- No new files; `/reload` loads it. Local: checks pass (five suites).
  In game, pending: bars render and size correctly; whether the matching
  window suits real cast and hit timing on this client.
- No built-in `C_DamageMeter` use: unknown on Forever and not found in
  sibling projects.

## 2026-11-26: Fight list and combat data panel

- Clicking a player row opens a panel beside the window with their fights;
  clicking a fight shows totals, hit counts, biggest hits, crits, spells, and a
  timeline (up to 60 events per fight, times from `GetTime`).
- Fights now also save hit counts, biggest hit, crits, avoidances, and the
  timeline. Fights saved earlier show totals only.
- Hits reported on two unit tokens in the same frame (target and nameplate)
  now count once. Combat-log path: enemy spell names were read from the spell
  ID field; fixed (not used on Forever).
- New files `Report.lua` and `Detail.lua`: the TOC changed, so restart the
  client; `/reload` will not load them.
- Local: checks pass (five suites). In game, pending: panel opens and scrolls;
  timeline entries appear; whether the client reports `CRITICAL` flags and
  avoidance (`DODGE`, `PARRY`, `MISS`) through `UNIT_COMBAT`.

## 2026-11-26: Fix draws recorded for nearby enemies

- In game (user report): a draw was recorded with an enemy player who was only
  nearby. Cause: an enemy targeting you, or your target taking damage from
  their own monster, counted as a fight while both were in combat.
- A fight now needs an attack: their cast while targeting you; a hit on you
  while they target you and no monster targets you; your harmful spell at them;
  or your auto-attack (or a spell the client cannot classify) while they take
  damage. Harmfulness uses `C_Spell.IsSpellHarmful` or `IsHarmfulSpell`.
- Local: checks pass; the new regression scenario fails on the old code.
- The earlier bad draw stays in saved data; clear that zone to remove it.
- In game, pending: no draw when questing beside an enemy; a real gank and
  a fight you start are still recorded. Unverified: whether
  `PLAYER_ENTER_COMBAT` and `C_Spell.IsSpellHarmful` exist on this client.
  Live through the junction after `/reload`.

## 2026-11-26: Test session setup (junction)

- Base commit `ca0a816`; `git status --short` clean apart from this entry.
- The client folder had no `ForeverHitList` folder, so no backup was needed.
  Created the junction
  `C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/ForeverHitList`
  -> `<repository>/ForeverHitList`; all 9 files match by SHA-256 through it.
- The client was running when the link was made; restart it to load the addon.
- Checklist: see the first build entry below. In-game acceptance pending.

## 2026-11-26: First build

- New addon: per-zone list of enemy players fought, newest first, with level,
  class, record, W/L ratio, fight details on hover, rival warnings, zone
  browsing, and a two-click **Clear**.
- Design constraint: the Pally Seal Cooldowns log (2026-10-12) recorded that
  Forever 1.60.1 build 70338 exposes no combat log to addons. Fights are
  detected from unit scans (target, focus, mouseover, soft enemy, nameplates),
  `UNIT_COMBAT`, `UNIT_SPELLCAST_SUCCEEDED`, `UNIT_HEALTH`, and `PLAYER_DEAD`.
  Damage totals are therefore all-source during the fight. The combat log is
  used only if `CombatLogGetCurrentEventInfo` exists.
- Local: luacheck clean; store, tracker, format, and core (stubbed event flow)
  suites pass in Docker.
- In game, pending. Unverified on this client: whether `UNIT_COMBAT` fires for
  nameplate/target units, whether enemy names, levels, spell IDs, and damage
  amounts are readable or restricted during combat, whether the `softenemy`
  token exists, and the order of `PLAYER_DEAD` and `PLAYER_REGEN_ENABLED`.
- In-game checklist: `/fhl status`; get attacked and die (loss with class,
  level, spells); kill an attacker (win); escape (draw after combat ends);
  see a rival's nameplate (one warning plus sound, `NEARBY` tag); change zones
  and browse with `<` `>`; Clear once (asks), twice (clears the viewed zone only);
  `/reload` keeps records and window position.
- No version assigned, no archive, not published.
