# BuffY

<img src="https://raw.githubusercontent.com/svengabr/Buffy/main/media/logo.png" alt="BuffY logo" width="128">

BuffY is a raid consumable checklist for World of Warcraft: Forever. It reads your class and talents and shows which flasks, elixirs, food, weapon buffs and potions your spec wants, what is already up and what you still have to drink. It sits right beside your character window and opens with it, or lives in a window of its own. Click an icon to use the item.

<img src="https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/01-board.jpg" alt="The board of a Bear Druid beside the character window" width="360">

More screenshots are in the gallery on [CurseForge](https://www.curseforge.com/wow/addons/buffy-raid-consumables).

## Reading the board

Every row is one stacking group, with the best item first and its alternatives next to it. The rows come in sections: flasks and elixirs, food and drink, weapon, situational, stock. The strip at the top has one stroke per row in its colour, and the count says how many rows are up.

| Mark | Meaning |
| --- | --- |
| Green check | The buff is up. The time left stands on the right, orange once it is under ten minutes. |
| Yellow question mark | You have it in your bags but haven't used it yet. |
| Red cross | Missing: not up and not in your bags. |
| No mark | Potions, healthstones, runes and explosives: how many you carry and their shared cooldown. |

Oils, stones and poisons go straight onto the right weapon when you click them. So that a stray click uses nothing, the first click in each instance or zone asks first; after a yes the icons work as usual. You can switch that off under Options → General. Hunters, warriors and rogues see their arrows or bullets, whichever fit the weapon: the loaded ones are green, and a click loads others from the bags. At the auction house, Shift-click searches for the item with Auctionator.

## On a ready check

A strip above the ready check window shows your own consumables and weapon buffs, poisons and shaman imbues included: green is up, pulsing orange runs out soon, yellow is in your bags, red is missing. Click an icon to use it. Try it with `/buffy ready`, or switch it off under Options → General.

## What it recommends

- The lists cover all 28 specs and follow the Wowhead guides for WoW Forever. BuffY tells a bear from a cat by the gear. If you play something else today, pick the spec in the options.
- Every item is checked against Forever's own data, so you won't find Zanza or other Classic leftovers.
- It knows what doesn't stack. Only one 2% crit bonus from elixirs counts, for example, and BuffY marks the part of an elixir that would add nothing.
- It looks at your group. Without a mage you get an Intellect elixir, without a priest a Spirit elixir. With both, those would be wasted, so it shows the plain 2% crit instead.

## Beside the character window

The board opens and closes with your character window (C), on every tab. It fills the window's height and never scrolls: with many rows they get a little lower, and if they still don't fit, the board reaches below the window. Size and spacing (across and down) are under Options → Layout.

The arrow folds it in two steps: first to one icon per row with its time left or a short name of the row, then to a slim handle. It stays that way until you open it again.

With `/buffy` (and on a ready check or on entering a raid, if you switch that on in the options), the board shows on its own in the same place, without the character window (the game doesn't let addons open it). Press C and it docks. If it showed by itself, it goes away on the pull; otherwise it hides on the pull and comes back after the fight. The BuffY key binding opens the real character window, like C.

Under Options → Rows you hide whole rows or add rows for situational potions, explosives, Blasted Lands buffs and scrolls. Engineers have the explosives and a repair bot row from the start.

## In combat

On the pull the board makes room. Open it again during the fight with your character window, the minimap button or `/buffy`, and you see what is up, how many you carry and the cooldowns. It is to look at only then: the game doesn't let addons open buttons that use items in combat. Where the game hides your buffs in a fight, BuffY shows those from the pull with their time left.

## Or in a window of its own

Under Options → Layout you choose where the board lives; each layout has a preview:

- **Character window:** beside it, as described above.
- **Own window:** opens with `/buffy`, the minimap button or the key binding, whether or not the character window is open. Drag it by its header, or lock it in place.
- **Own window, slim:** the same with one icon per row, small enough to sit next to your raid frames. The arrow on the board switches between the two.

The own window hides on the pull and comes back after the fight. `/buffy reset` puts it back in the middle.

![The layouts to choose from](https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/07-options-layout.jpg)

## Your own rows

Click the pen to edit. Outside edit mode, dragging an icon does nothing, so you can't drink a flask by accident.

- Drag an icon left or right. The left one is your first choice.
- The cross hides an icon from its row.
- The + adds a consumable BuffY doesn't list: search it by name, drop it from your bags onto the +, or shift-click it while the search box has focus. Your own items have a blue corner.

The changes hold for this spec on all your characters. "Reset spec" in edit mode undoes them, Options → General → "Reset my rows" undoes them for every spec.

![Edit mode](https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/02-edit.jpg)

## Raid check

This one is for raid leaders and assistants. On a ready check, a second window lists the raid: who is ready, and who lacks Fortitude, a flask, food or elixirs. Click a buff to announce in chat who is missing it, or click a player to whisper them. Nobody else needs BuffY for this.

![The raid check with 20 made-up players](https://raw.githubusercontent.com/svengabr/Buffy/main/media/gallery/04-raid-20.jpg)

A red frame is a gap, a yellow one runs out soon. The numbers at the top count the players who lack that buff. What counts as a gap is up to you: flask, food and how many elixirs.

It can't show the weapon oils and stones of other players, because the game doesn't tell.

## Commands

| Command | What it does |
| --- | --- |
| `/buffy` | Show or hide the board. The key binding opens the character window with it, or the own window. |
| `/buffy reset` | Put the own window back in the middle |
| `/buffy options` | Open the options |
| `/buffy raid` | Open the raid check |
| `/buffy raid test` | The raid check with 20 made-up players, `/buffy raid test 40` with 40 |
| `/buffy test` | See the board as another spec: pick one from the list, or type `/buffy test holy priest`, `/buffy test next`, `/buffy test off` |
| `/buffy scan` | List consumables in your bags that BuffY doesn't know |
| `/buffy ready` | Show your consumables as on a ready check |
| `/buffy ready test` | The same with made-up buffs: some up, some running out, some missing |
| `/buffy debug` | Print what BuffY read: talents, spec, buffs, weapon enchants |
| `/buffy raid debug` | Print what BuffY reads about the raid and the buffs on your target |
| `/buffy shots` | Take screenshots of BuffY with made-up consumables on a plain background |

## Languages

English, German, French, Spanish, Italian, Portuguese (Brazil), Russian, Korean and Chinese (simplified and
traditional). Item names come from your game client.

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
