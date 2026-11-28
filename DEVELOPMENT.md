# Development and release workflow

Skirmish Log (folder and code name `SkirmishLog`) records fights with enemy players per zone. Features and fixes
are tested in game before a release version is established. The TOC stays at
the last released version (`0.1.0`, released 2026-11-28) throughout development.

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
