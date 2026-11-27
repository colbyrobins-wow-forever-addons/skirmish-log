# Forever Hit List

A small meter-style window that remembers every enemy player you fight, zone by
zone. Win or lose, the fight is saved, and the next time someone who beat you
shows up you get a warning.

## Features

- **One row per enemy player** in the current zone, newest fight on top: level,
  name, class-colored bar, your record against them (wins-losses), W/L ratio,
  and how long ago you last fought.
- **Both names**: Forever surnames are shown with the first name ("Hyperion
  Brood") wherever the client shows them on the unit's tooltip or nameplate.
  A surname seen later is added to older records. `/fhl name` with a player
  targeted shows where their name can be read.
- **Win, loss, or draw.** They die while you are alive: a win. You die: a loss.
  Combat ends with nobody dead: a draw.
- **Fight details on hover**: race and class, full record, your last five fights
  with length, damage taken and dealt, and the spells they and you cast most.
- **Click a player** to open their fight window in the middle of the screen.
  The left pane lists every saved fight, newest first; click one to open it.
  The main pane lists that fight's attacks with the damage each did, as
  class-colored bars with amount, share, and DPS for both sides. Hover a bar
  for hits, crits, average, and biggest hit. **Timeline and casts** shows every
  cast, hit, crit, dodge, parry, and miss in order. Drag the title bar to move
  the window; `x` or Escape closes it.
- **Rival warning**: when a player who has beaten you appears on a nameplate,
  your target, or under your mouse, a chat warning (and a raid-warning sound)
  tells you their record against you. It repeats at most every five minutes per
  player. A `NEARBY` tag also marks their row for a minute.
- **Saved per zone, kept until you clear it.** Click the zone name to pick
  another zone's history. The menu lists only zones with recorded fights, most
  recent first, with player count and record; **Back to** returns to the zone
  you are in. Nothing is ever deleted automatically.
- **Clear** clears the zone you are viewing: click it, then click again within
  three seconds. Shift-click twice clears every zone.
- Drag the title bar to move, drag the corner to resize, scroll to see more.

## Commands

| Command | What it does |
| --- | --- |
| `/fhl` or `/hitlist` | Show or hide the window |
| `/fhl lock`, `/fhl unlock` | Lock the window's position and size |
| `/fhl reset` | Put the window back in the middle at its default size |
| `/fhl alerts on\|off` | Turn the rival warning on or off |
| `/fhl sound on\|off` | Turn the warning sound on or off |
| `/fhl status` | Show what this client lets the addon see |
| `/fhl name` | Check where your target's full name (with surname) can be read |

## How fights are detected

The WoW Forever client does not give addons the combat log, so the addon
watches enemy players on your target, focus, mouseover, and nameplates. Being
near an enemy, or targeting each other, is not a fight. A fight starts only when
one of you attacks:

- **They attack you**: they cast a spell while targeting you, or you are hit
  while they target you and no monster is attacking you.
- **You attack them**: you cast a harmful spell at them, or you auto-attack them
  while they take damage.

Because of that:

- If a monster is attacking you, a player's plain melee hits do not start a
  fight; their first spell at you does.

- **Damage taken** counts every hit on you during the fight, including from
  monsters. **Damage dealt** counts every hit on them, including from others.
- **Spells** come from casts the client reports for that player's unit.
- **Damage by spell is an estimate**: each hit goes to that side's cast up to a
  second before it. Hits with no cast nearby show as **Melee / other** or
  **Auto attack / other**. The panel marks the breakdown as estimated.
- An enemy who dies out of sight (no nameplate or target) ends as a draw.
- Values the client keeps restricted are skipped, never guessed.

On a client that does provide the combat log, the addon uses it for exact
damage and spells between you and each enemy.

## Install

Copy the `ForeverHitList` folder into
`World of Warcraft/_forever_/Interface/AddOns/`. Records are saved in the
`ForeverHitListDB` saved variable.

## Compatibility

WoW Forever beta 1.60.1, interface 16001.
