# BuffY

<img src="https://raw.githubusercontent.com/svengabr/Buffy/main/media/logo.png" alt="BuffY logo" width="128">

BuffY is a raid consumable checklist for World of Warcraft: Forever. It reads your class and talents and shows which flasks, elixirs, food, weapon buffs and potions your spec wants, what is already up and what you still have to drink. Click an icon to use the item.

<img src="https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/01-full.jpg" alt="The full view with every row of a Demonology Warlock" width="480">

More screenshots are in the gallery on [CurseForge](https://www.curseforge.com/wow/addons/buffy).

## Reading the board

Every row is one stacking group, with the best item first and its alternatives next to it.

| Mark | Meaning |
| --- | --- |
| Green check | The buff is up. The time left stands next to it. |
| Yellow question mark | You have it in your bags but haven't used it yet. |
| Red cross | Missing: not up and not in your bags. |
| No mark | Potions, healthstones, runes and explosives: how many you carry and their shared cooldown. |

Oils, stones and poisons go straight onto the right weapon when you click them. At the auction house, Shift-click searches for the item with Auctionator.

## What it recommends

- The lists cover all 28 specs and follow the Wowhead guides for WoW Forever. BuffY tells a bear from a cat by the gear. If you play something else today, pick the spec in the options.
- Every item is checked against Forever's own data, so you won't find Zanza or other Classic leftovers.
- It knows what doesn't stack. Only one 2% crit bonus from elixirs counts, for example, and BuffY marks the part of an elixir that would add nothing.
- It looks at your group. Without a mage you get an Intellect elixir, without a priest a Spirit elixir. With both, those would be wasted, so it shows the plain 2% crit instead.

## Layouts

The full view shows every row with its name and all alternatives. The column is slim enough to sit next to your raid frames, and the bar fits above your action bars:

![The bar layout](https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/03-bar.jpg)

Size, background, border and icon size are under Options → Layout. Under Options → Rows you hide what you don't need or add rows for situational potions, explosives, Blasted Lands buffs and scrolls.

![Options, Layout tab](https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/07-options-layout.jpg)

The board opens when you enter a raid and on a ready check, and hides in combat. If you opened it yourself, it comes back after the fight.

## Raid check

This one is for raid leaders and assistants. On a ready check, a second window lists the raid: who is ready, and who lacks Fortitude, a flask, food or elixirs. Click a buff to announce in chat who is missing it, or click a player to whisper them. Nobody else needs BuffY for this.

![The raid check with 20 made-up players](https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/04-raid-20.jpg)

A red frame is a gap, a yellow one runs out soon. The numbers at the top count the players who lack that buff. What counts as a gap is up to you: flask, food and how many elixirs.

It can't show the weapon oils and stones of other players, because the game doesn't tell.

## Commands

| Command | What it does |
| --- | --- |
| `/buffy` | Show or hide the board. The minimap button and a key binding do the same. |
| `/buffy options` | Open the options |
| `/buffy reset` | Put the board back in the middle |
| `/buffy raid` | Open the raid check (or Shift-click the minimap button) |
| `/buffy raid test` | The raid check with 20 made-up players, `/buffy raid test 40` with 40 |
| `/buffy test` | See the board as another spec: pick one from the list, or type `/buffy test holy priest`, `/buffy test next`, `/buffy test off` |
| `/buffy scan` | List consumables in your bags that BuffY doesn't know |
| `/buffy debug` | Print what BuffY read: talents, spec, buffs, weapon enchants |
| `/buffy raid debug` | Print what BuffY reads about the raid and the buffs on your target |
| `/buffy shots` | Take screenshots of BuffY with made-up consumables on a plain background |

## Languages

English and German. Item names come from your game client.

## Where the lists come from

The recommendations follow the Wowhead class guides for WoW Forever ("Enchants & Consumables") and Wowhead's "Consumables & Elixir Stacking" guide. Where the guides differ between classes for no reason, BuffY evens them out: healers share one list, tanks another. The presets of the simulator [wowsims](https://github.com/wowsims/forever) fill the gaps. BuffY is the successor of ElixirBoard, written from scratch.

## Feedback

Bugs and wishes go to the [issues](https://github.com/svengabr/Buffy/issues), or send me a DM on [CurseForge](https://www.curseforge.com/members/conoar). If the board shows something wrong, please add what `/buffy debug` prints.

## About me

I'm Sven. I've been a software developer for over 20 years, and I write and maintain my World of Warcraft addons in my free time. They are free and open source, and they will stay that way.

## Support

BuffY is free and stays free. If it made your raid evening a bit easier, you can [buy me a coffee](https://buymeacoffee.com/conoar) or send something via [PayPal](https://paypal.me/svengabr).

## License

GPL-3.0-or-later · Source: https://github.com/svengabr/Buffy

## Development

```
luajit tests/run.lua                    # all tests
python tools/verify_items.py            # items and buff spells against Wowhead's Forever data
python tools/gallery.py <Screenshots>   # crops the last /buffy shots run into media/gallery
python tools/package.py 0.1.0           # dist/Buffy-0.1.0.zip, as the packager builds it
```

Design: `docs/superpowers/specs/`. Release: `docs/curseforge.md`.
