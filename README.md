# BuffY

**Raid consumable checklist for WoW Forever.** BuffY reads your class and talent spec and shows, row by row,
the flasks, elixirs, food, weapon buffs and potions the Wowhead Forever guide for your spec recommends, with
alternatives from the same stacking group. One click uses an item.

- **Your spec, automatically.** BuffY reads your talents (a feral druid's gear tells bear from cat). Pick a spec
  in the options if you play something else today.
- **Only what exists in Forever.** Every item is checked against Forever's own data. No Zanza, no Classic leftovers.
- **Forever's stacking rules.** One row per stacking group: one flask, one elixir per stat, one Well Fed, Dragonbreath
  Chili on top, one drink, one Blasted Lands buff, oil and imbue per weapon. Only one 2% crit bonus from elixirs
  counts: BuffY marks the part of an elixir that would add nothing, and Arcane Intellect or Prayer of Spirit fill
  their row.
- **Looks at your group.** No mage around? BuffY adds an Intellect elixir. No priest? A Spirit elixir. With both, those
  elixirs would be wasted, and it shows the plain 2% crit instead.
- **Status at a glance.** Green: the buff is up, with the time left. Yellow: in your bags, not up yet. Red: missing.
  Potions, healthstones, runes and explosives show how many you carry and their shared cooldown.
- **One click.** Click an icon to drink, eat or use it. Oils, stones and poisons go straight onto the right weapon.
  Shift-click at the auction house searches the item with Auctionator.
- **Three layouts.** The full view with every row and alternative, a slim column next to your raid frames, or a
  bar above your action bars. Background opacity, border, icon size and more under Options → Layout.
- **Shows up when it matters.** On entering a raid and on a ready check, and hidden in combat. If you opened it
  yourself, it comes back after the fight.

## Commands

- `/buffy` – show or hide the board (also the minimap button and a key binding)
- `/buffy options` – options
- `/buffy reset` – put the board back in the middle
- `/buffy debug` – what BuffY read: talents, spec, buffs, weapon enchants (please add it to bug reports)
- `/buffy test` – see the board as another class: a list of every spec, or `/buffy test holy priest`, `/buffy test next`,
  `/buffy test off`
- `/buffy scan` – consumables in your bags BuffY does not know
- `/buffy shots` – screenshots of every layout and the options with made-up consumables in front of a plain
  background, for addon pages and guides (saved in the game's Screenshots folder)

## Languages

English and German. Item names come from your game client.

## Sources

The recommendations follow the Wowhead WoW Forever class guides ("Enchants & Consumables") and Wowhead's
"Consumables & Elixir Stacking" guide. Where the guides differ from class to class without a reason, BuffY evens them
out: healers share one list, tanks another. The presets of the simulator [wowsims](https://github.com/wowsims/forever)
fill gaps. Successor of ElixirBoard, written from scratch.

## Development

```
luajit tests/run.lua                    # all tests
python tools/verify_items.py            # items and buff spells against Wowhead's Forever data
python tools/package.py 0.1.0           # dist/Buffy-0.1.0.zip, as the packager builds it
```

Design: `docs/superpowers/specs/`. Release: `docs/curseforge.md`. License: GPL-3.0-or-later.
