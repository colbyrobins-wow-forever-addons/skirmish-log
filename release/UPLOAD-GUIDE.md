# CurseForge upload kit

Current prepared release: **0.1.0**. Follow `../DEVELOPMENT.md` for development,
in-game acceptance, and release preparation. Public upload is a separate step.

## Automated upload

Pushing a `v<version>` tag runs `.github/workflows/ci-release.yml`, which creates
the GitHub Release and uploads the packaged ZIP (one `SkirmishLog` folder) to
CurseForge as Forever / 1.60.1, type Release, with `changelog-<version>.md` as its
changelog. CurseForge upload needs the `CF_API_TOKEN` repository secret and
`## X-Curse-Project-ID` in the TOC; without them the job warns and skips
CurseForge. The file upload fields below are for manual uploads. The project
description, logo, and other project fields are updated by hand.

## Project fields

| Field | Value |
| --- | --- |
| Game | World of Warcraft |
| CurseForge project ID | 1837681 (in the TOC as `## X-Curse-Project-ID`) |
| Name | Skirmish Log |
| Suggested slug | skirmish-log |
| Summary | Records every enemy player you fight in each zone, with your win/loss record, a damage breakdown, shareable map pins, and rival warnings. |
| Project class | Addons |
| Main category | PvP (the parent category, not Arena or Battlegrounds: fights are world PvP) |
| Additional categories | Combat (damage breakdown), Map & Minimap (map pins) |
| Logo | `project-icon.png` in this folder, 512 × 512 PNG, rendered from `../assets/skirmish-log-icon.svg` (original artwork) |
| Description | Paste `curseforge-description.md` using Markdown mode |
| Comments | Enabled for feedback |
| Experimental | Off for normal distribution |
| License | MIT License (matches `LICENSE` in the repository) |
| Source / issue URL | Source: https://github.com/colbyrobins-wow-forever-addons/skirmish-log · Issues: https://github.com/colbyrobins-wow-forever-addons/skirmish-log/issues |
| Dependencies | None |

Check that the proposed name is available before submitting.

## File upload fields

- File: `dist/SkirmishLog-0.1.0.zip` (manual uploads only; CI uploads its own).
- Display name: **Skirmish Log 0.1.0 — Forever**.
- Game version type/flavor: **Forever**.
- Supported game version: **1.60.1** (interface 16001).
- Release type: **Release**.
- Changelog: paste `changelog-0.1.0.md`.
- Dependencies / related projects: none required.

If Forever or 1.60.1 is unavailable in your upload form, stop and verify the
game/project selection or contact CurseForge support. Do not substitute Retail
or Classic Era.

## Submission steps

1. Sign into the CurseForge author dashboard and create a World of Warcraft
   addon project with the project fields above.
2. Paste `curseforge-description.md` as the description, in Markdown mode.
3. Choose the MIT License before submission.
4. Copy the project ID from the project page (About This Project) into the TOC
   as `## X-Curse-Project-ID: <id>`, and set the `CF_API_TOKEN` secret on the
   GitHub repository (token from CurseForge → API Tokens).
5. Push the `v0.1.0` tag; CI uploads the file. Or upload the ZIP by hand with
   the file fields above.
6. Submit for moderation and watch the project notifications for approval or
   requested changes.

## Optional screenshots

Capture real in-game screenshots of the window with a few players, the fight
window's damage bars, and a shared map pin in chat. Never present a mockup as
an in-game screenshot.

## Copy-ready upload assistant prompt

```text
Help me create a new CurseForge World of Warcraft addon project named Skirmish Log. Use the metadata and exact copy in release/UPLOAD-GUIDE.md and release/curseforge-description.md. Choose the MIT License. Main category PvP, additional categories Combat and Map & Minimap. Upload release/project-icon.png as the project logo. Set the source link to https://github.com/colbyrobins-wow-forever-addons/skirmish-log and the issues link to https://github.com/colbyrobins-wow-forever-addons/skirmish-log/issues. There are no required addon dependencies. Select Forever / 1.60.1 only for any file; do not claim compatibility with Retail or Classic Era. Prepare all fields for review and stop before final public submission.
```

## Optional icon prompt

```text
Create an original 1024 × 1024 square PNG project icon for a PvP fight-record addon named Skirmish Log. Show two crossed swords over an open leather-bound logbook with a small red map pin, on a deep crimson-to-black background with warm rim light. Strong silhouette, clean edges, readable at small sizes, polished fantasy UI styling. No text, no game logos, no copied spell icons, no existing project artwork. Opaque background.
```

## Announcement copy

```text
I made Skirmish Log for WoW Forever: it remembers every enemy player you fight in each zone, with your win/loss record, a damage-meter breakdown of each fight, and a warning when someone who beat you shows up again. Right-click a player to drop a shareable map pin where you fought. /skirmish opens it. Available on CurseForge: [paste your approved project link]
```

## References

- https://support.curseforge.com/support/solutions/articles/9000197241-creating-and-submitting-a-project
- https://support.curseforge.com/support/solutions/articles/9000199552-project-submission-guide-and-tips
