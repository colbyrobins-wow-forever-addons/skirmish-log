# 0.1.0

First release of **Skirmish Log**.

- A small meter-style window lists every enemy player you fight in the
  current zone, newest first: level, name and surname, class color, your
  record against them (wins-losses), W/L ratio, and how long ago you fought.
- Each fight is saved as a win, loss, or draw, with its length, damage, and
  the spells both of you cast. Hover a player for their recent fights.
- Click a player to open the fight window: every saved fight on the left, and
  the chosen fight's damage on the right, like a damage meter, with one bar
  per attack, its spell icon, and DPS for damage dealt and taken.
- Damage comes from the client's own damage meter a second or two after
  combat. When you also hit something else, the split between your spells is
  estimated (the bar's tooltip says so); your total on them is exact.
- **Right-click a player** to set a map pin where you last fought them, with
  the pin's link ready in your chat box to share. Right-click a fight in the
  fight window to pin that one.
- Warns in chat, with a sound, when a player who has beaten you shows up.
- Records are kept per zone until you **Clear** them. Click the zone name to
  view another zone's history.

The client gives addons no combat log, so fights are detected from your
target, focus, mouseover, and nameplates; an enemy who dies out of sight
ends as a draw.

Targets Forever beta 1.60.1, interface 16001. 6 Lua test suites pass locally.
