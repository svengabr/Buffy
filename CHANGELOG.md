# Changelog

## 0.1.0 (unreleased)

- First version: spec detection through the trait system (feral cat or bear by gear), rows and picks from the
  Wowhead Forever guides for all 28 specs with alternatives of the same stacking group, Forever stacking rules
  (one 2% crit bonus, class buffs, food by dish name, oil and imbue apart per hand), one-click use with oils and
  stones going straight onto the right hand, full and compact view, automatic show on raid entry and ready check,
  options window, minimap button, /buffy.
- Alternatives keep to the row's own stat (no Elixir of the Owl in an agility row), flasks only as the guide
  names them, Flask of Petrification for feral tanks, Scroll of Cat Familiar for casters and healers only.
- Three layouts: full view, column, and a bar (one icon per group side by side). Options → Layout: cards with a
  preview to pick one, size, background opacity (0–100 %), border, and per layout icon size, row names, time left.
- Fixed: switching "show on ready check" (and the other automatic toggles) off could not be undone.
- Compact view as ElixirBoard had it: status, a 32 px icon and the time left beside it in a larger font. A cog on the board opens
  the options.
- Potions, healthstones and runes, explosives and ammo show no green check while carried (green means a buff is
  up); only a red cross when none are carried.
- Shift-click an icon at the auction house: Auctionator searches for it (otherwise the item link goes into chat).
