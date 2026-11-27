# Forever Hit List

A small meter-style window that remembers every enemy player you fight, zone by
zone. Win or lose, the fight is saved, and the next time someone who beat you
shows up you get a warning.

## Features

- **One row per enemy player** in the current zone, newest fight on top: level,
  name, class-colored bar, your record against them (wins-losses), W/L ratio,
  and how long ago you last fought.
- **Win, loss, or draw.** They die while you are alive: a win. You die: a loss.
  Combat ends with nobody dead: a draw.
- **Fight details on hover**: race and class, full record, your last five fights
  with length, damage taken and dealt, and the spells they and you cast most.
- **Click a player** to open a panel with every saved fight against them.
  **Click a fight** for a meter-style damage breakdown: damage dealt and taken
  with DPS, and a class-colored bar per spell with its amount and share. Hover
  a bar for hits, crits, average, and biggest hit. **Timeline and casts** shows
  totals, each side's spells, and every cast, hit, crit, dodge, parry, and miss
  in order. `<` goes back to the list; clicking the player again closes the panel.
- **Rival warning**: when a player who has beaten you appears on a nameplate,
  your target, or under your mouse, a chat warning (and a raid-warning sound)
  tells you their record against you. It repeats at most every five minutes per
  player. A `NEARBY` tag also marks their row for a minute.
- **Saved per zone, kept until you clear it.** Use `<` and `>` to look at other
  zones. Nothing is ever deleted automatically.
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
