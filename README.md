# Buffy

Raid consumable checklist for **WoW Forever**. Buffy detects your class and talent spec and shows, row by row,
the flasks, elixirs, food, weapon buffs and potions the Wowhead Forever guide for your spec recommends, with
alternatives from the same stacking group. Green: active. Yellow: in your bags. Red: missing. Click an icon to
use it.

Successor of ElixirBoard, written from scratch. License: GPL-3.0-or-later.

## Development

```
luajit tests/run.lua                 # all tests
luajit tests/run.lua test_board_rows.lua
python tools/verify_items.py         # item IDs and buff spells against Wowhead's Forever data
```

Design: `docs/superpowers/specs/2026-12-14-buffy-design.md`. Wowhead guide extracts: `research/wowhead/`.
