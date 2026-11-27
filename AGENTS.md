# Repository workflow

- Follow `../WOW-ADDON-PRACTICES.md` for the shared addon workflow.
- Develop features and fixes without assigning a new version.
- Follow `DEVELOPMENT.md` for local checks, in-game testing, and release gates.
- Keep the TOC version at the last established version during development and
  in-game testing. Identify test builds by Git commit and record uncommitted
  changes, if any.
- Keep source, tests, documentation, and required addon assets in Git. Exclude
  build archives, deployment backups, and local dependencies.
- Add focused regression tests for behavior changes and record verification
  results honestly. Distinguish local tests from in-game confirmation.
- In-game testing is separate from creating a release. The client loads the
  addon through a junction to the source folder. Create or change that link only
  when requested, with a backup of any real folder it replaces; do not infer
  authorization from a request to implement a feature.
- Only assign a new version, create release archives or tags, or publish after
  the user accepts in-game results and requests release preparation or publishing
  as applicable. Do not automatically publish when preparing a release.
- Pushing a `v*` tag publishes: CI creates the GitHub Release and uploads to
  CurseForge. Push a tag only when the user asks to publish that version.
- Keep changes surgical, preserve existing patterns, and do not log secrets.
