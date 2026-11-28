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
