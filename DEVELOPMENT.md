# Development and release workflow

Skirmish Log (folder and code name `SkirmishLog`) records fights with enemy players per zone. Features and fixes
are tested in game before a release version is established. The TOC stays at
the last released version (`0.1.1`, released 2026-11-28) throughout development.

## Development cycle

1. Make focused changes and add regression coverage for changed behavior.
   Client-free logic lives in `Store.lua`, `Tracker.lua`, and `Format.lua`;
   guarded API reads in `Units.lua`; the window in `UI.lua`; events in `Core.lua`.
2. Run `scripts/check.ps1` from the repository root with Docker Desktop running.
   It runs `scripts/check.sh` on Ubuntu 24.04 with the same packages as CI:
   luacheck, all Lua 5.1 suites, and the TOC file check. Also run
   `git diff --check`.
3. Commit focused changes after checks pass.
4. Link into the client only when asked, following `../WOW-ADDON-PRACTICES.md`.
   Target: `C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/SkirmishLog`.
5. Record each test session below: base commit, `git status --short`,
   checklist, and results.

## Release gate

Follow the release gate in `../WOW-ADDON-PRACTICES.md`. The upload kit is in
`release/`. CurseForge project 1837681 is set in the TOC, and the
`CF_API_TOKEN` repository secret is set on
`colbyrobins-wow-forever-addons/skirmish-log`.

Entries for released versions are in `docs/development-history.md`.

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
