# Changelog

## Unreleased

- The map pin note shared with a right-click is now a warning for others
  nearby: "Alliance ganking here" (or "Horde ganking here" if you are
  Alliance).

## 0.1.1 - 2026-11-28

- Sharing a map pin (right-click) now opens the chat box on General chat,
  ready to post with Enter. If you are not in General, it opens on your
  last channel as before.

## 0.1.0 - 2026-11-28

- First version: a meter-style window listing enemy players you fight in each
  zone, newest first, with level, class, wins-losses, and W/L ratio.
- Records each fight as a win, loss, or draw, with length, damage taken and
  dealt, and spells cast by both sides. Hover a row for details.
- Click a player to open a fight window: their fights on the left, and the
  chosen fight's damage meter on the right (damage per attack with spell
  icons, and DPS, dealt
  and taken), read from the client's own damage meter after the fight.
- Shows players' first name and surname together where the client provides
  the surname.
- Saves where each fight happened. Right-click a player to set a map pin
  where you last fought them (win, loss, or draw), with its link ready in
  the chat box to share; right-click a fight in the fight window to pin that one.
- Warns in chat, with a sound, when a player who has beaten you is near.
- Keeps records per zone until you clear them with the **Clear** button.
  Click the zone name to view any zone with recorded fights.
