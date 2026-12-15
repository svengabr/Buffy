# Changelog

## 0.2.0

- Test mode: see the board as any other class and spec would, with your own bags and buffs. `/buffy test` or the
  Test button next to the spec in the options lists all 28 specs; `/buffy test holy priest`, `/buffy test next` and
  `/buffy test off` work too. It is never saved and ends when the interface reloads.
- Holy and Discipline Priest show what their guides list, best first, without further alternatives.
- Casters and healers: Elixir of the Mongoose comes first for the 2% crit. The Spirit of Elixir of the Whale and Elixir
  of Sages adds nothing under Divine Spirit, the Intellect of Elixir of the Owl nothing under Arcane Intellect.
- Elemental Shaman has a 2% crit row, as in its guide.
- Holy and Discipline Priest and Holy Paladin no longer list Natural flasks their guides do not name.

## 0.1.1

- Elixirs, flasks, food and oils show their cooldown too, such as the 3 seconds after drinking an elixir. So far
  only potions, runes and explosives did.
- The board hides in combat even when you opened it yourself, and then comes back after the fight. Switch it off
  under Options → General ("Hide the board in combat").
- `/buffy shots`: screenshots of every layout and the options tabs with made-up consumables, in front of a
  neutral background without the rest of the interface (like CooldownY's). Combat stops it and brings the
  interface back.

## 0.1.0

First release.

- Detects your class and talent spec (a feral druid's gear tells bear from cat); pick a spec in the options if
  you play something else today.
- Rows and recommendations for all 28 specs from the Wowhead WoW Forever guides, with alternatives of the same
  stacking group. Only items that exist in Forever, checked against Forever's own data.
- Forever's stacking rules: one row per stacking group, only one 2% crit bonus from elixirs counts, Arcane
  Intellect and Prayer of Spirit fill their row, food is found by its dish name, oil and imbue apart per weapon.
- Green: the buff is up, with the time left. Yellow: in your bags. Red: missing. Potions, healthstones, runes and
  explosives show what you carry and their shared cooldown.
- One click to drink, eat or use; oils, stones and poisons go straight onto the right weapon. Right-click pins an
  icon for the small layouts. Shift-click at the auction house searches the item with Auctionator.
- Three layouts: full view, column, bar. Options → Layout: previews, size, background opacity, border, icon size,
  row names, time left.
- Opens itself on entering a raid and on a ready check, and closes on the pull if it opened itself.
- Options window, minimap button, key binding, /buffy. English and German.
