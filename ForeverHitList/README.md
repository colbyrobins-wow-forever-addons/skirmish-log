# Skirmish Log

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
  The main pane shows only that fight's damage, like a damage meter: damage
  dealt and taken with DPS, and one class-colored bar per attack with its
  spell icon, amount, and share. Hover a bar for hits, crits, average, and biggest hit.
  Under the bars, **Health and power** shows their health and mana (or
  rage, energy...) and yours at the start and end of the fight, such as
  `1520 / 1520  >  340 / 1520`. A `?` is a value the client kept
  restricted at that moment.
  Drag the title bar to move
  the window; `x` or Escape closes it.
- **Share where you lost**: each fight saves where it happened (where you
  died, for a loss). **Right-click a player** to set a map pin where they
  last beat you: it shows on your map and minimap, and your chat box opens
  with the pin's link and a note ("Stabby Brood (31 Rogue) killed me here").
  Pick a channel and press Enter to share it, or Escape to keep it to
  yourself. In the fight window, right-click any fight to pin that one.
  Fights saved before this feature, or where the client hides your position
  (such as instances), have no location.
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
| `/fhl`, `/skirmish`, or `/hitlist` | Show or hide the window |
| `/fhl lock`, `/fhl unlock` | Lock the window's position and size |
| `/fhl reset` | Put the window back in the middle at its default size |
| `/fhl alerts on\|off` | Turn the rival warning on or off |
| `/fhl sound on\|off` | Turn the warning sound on or off |
| `/fhl status` | Show what this client lets the addon see |
| `/fhl name` | Check where your target's full name (with surname) can be read |
| `/fhl meter` | Show what the client's damage meter recorded for the last fight |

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

- **Damage comes from the client's own damage meter** (the one Details uses
  on Forever) when it has the fight. It can be read only after combat, so the
  bars fill in a second or two after the fight ends. **Damage dealt** is the
  damage that player took from you, exact. The meter does not say which
  target each of your spells hit, so if you also hit something else, the
  split between spells is estimated: spells you cast only at other targets
  are left out and the rest are scaled to your exact total (hover a bar to
  see this). **Damage taken**
  is their hits on you. Damage to or from anyone else, such as a nearby NPC, is left out; if
  the meter has nothing between you and them, that side stays empty.
- Fights with no meter data (saved before it was used, or on a client without
  it) show the hits the addon saw itself:
  **damage taken** counts every hit on you, including from monsters, and
  **damage dealt** every hit on them, including from others.
- **Spells** come from casts the client reports for that player's unit.
- In that fallback, **damage by spell is an estimate**: each hit goes to that side's cast up to a
  second before it. Hits with no cast nearby show as **Melee / other** or
  **Auto attack / other**.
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
