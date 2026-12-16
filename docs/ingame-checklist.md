# In-game checklist (BuffY 0.1.0)

What the tests cannot see. Tick off in WoW Forever, note anything odd with the output of `/buffy debug`.

## Spec detection
- [ ] Log in with each character: the line at the top of the board names the right spec ("from your talents").
- [ ] Feral druid: in cat gear the board says Cat, in bear gear (defense or lots of stamina) Bear.
- [ ] Options → General → Spec: pick another spec, the board follows; "Automatic" goes back.
- [ ] Respec at a trainer or spend a point: the board follows without /reload.
- [ ] `/buffy test`: the list opens under the board, fits on the screen and shows class colours; a click switches
      the board, the line at the top says "test mode". `/buffy test next` goes on, `/buffy test off` goes back.
- [ ] `/buffy test holy priest`: flask, crit, healing, mana, food, drink, oil, potion and rune rows as in the guide.

## Status and stacking
- [ ] Drink Elixir of the Mongoose: Agility + 2% Crit turns green with the time left.
- [ ] Then hover Elixir of the Grizzly (Strength row): yellow mark, tooltip "Its 2% Crit part adds nothing".
- [ ] Arcane Brilliance / Prayer of Spirit on you: the Intellect / Spirit row turns green.
- [ ] As a healer or caster alone: Intellect and Spirit rows show. Invite a mage, then a priest: each row goes, and the
      2% crit row ends up with Mongoose first. They leave: the rows come back.
- [ ] Eat buff food: the Food row turns green. If it stays red, run `/buffy debug` and send the aura line of the
      food buff (name and spell ID) — it goes into Data/Items.lua.
- [ ] Potions, healthstone/runes, explosives: no mark while you carry some, a red cross when you carry none
      (green is only for a buff that is up).
- [ ] Potions and runes: the cooldown spiral runs on all icons of the row after one is used.

## Clicks
- [ ] Left-click an agility elixir: it is drunk (the bug ElixirBoard had).
- [ ] Left-click a sharpening stone / oil on the Weapon row: it goes straight onto the main hand.
- [ ] Rogue: Instant Poison on the Imbue row, Deadly Poison on the Off Hand Imbue row.
- [ ] Rogue / warlock: poison or spellstone plus an oil on the same weapon light both rows separately.
- [ ] Auction house open: shift-click an icon, Auctionator's shopping tab searches that item; the item is
      not used. Without the auction house: shift-click puts the item link into the chat line.
- [ ] Right-click an icon in the full view: green bar under it; the compact view shows that icon.

## Weapon enchant IDs (to fill `enchant = ` in Data/Items.lua)
- [ ] For each oil, stone, poison, spellstone and imbue scroll you use, `/buffy debug` shows
      `weapon <GROUP> enchant <ID>`: note item and ID.

## Combat and auto-show
- [ ] Ready check out of combat: the board opens. Pull: it closes and stays closed after the fight.
- [ ] Open by hand, then pull: it hides and comes back after the fight.
- [ ] "Hide the board in combat" off: it stays open; icons still work in combat, nothing errors.
- [ ] Drink an elixir: every carried elixir shows the 3-second cooldown.
- [ ] Enter a raid instance: the board opens once.
- [ ] Options → General: switch each automatic toggle off and check it no longer happens.

## Raid check
- [ ] `/buffy raid test` and `/buffy raid test 40`: the window opens, icons and tooltips are right, 40 fit the screen.
- [ ] In a group, out of combat: `/buffy raid` shows the real buffs of the others with the time left. **Everything rests on
      this one**: target somebody, `/buffy raid debug` must list their buffs.
- [ ] Inside a raid instance between two pulls: the same. Does it say "Buffs cannot be read"?
- [ ] A raid member eats a dish: the food column fills (if not: `/buffy raid debug` on them, note name, ID and icon).
- [ ] After a minute in the raid the tooltips name the specs (feral druids: bear or cat by the gear).
- [ ] As leader or assistant: a ready check opens the window, the answers change as they come in.
- [ ] Click a buff head: one line in the raid chat. Click a player: a whisper. Also inside the raid instance, where the game
      may lock the chat for addons: BuffY then prints the text only for you.
- [ ] Pull: the window closes.

## Layouts
- [ ] Options → Layout: the three cards show previews; a click switches the board (full, column, bar).
- [ ] Background at 0 %: only icons float; border off: no frame. Settings survive a /reload.
- [ ] Icon size, row names (full) and time left (column, bar) change only the layout in use.
- [ ] The arrow on the board switches between the full view and the last small layout.

## Misc
- [ ] Minimap button: left click board, right click options, drag around the minimap, hide via options.
- [ ] `/buffy scan` lists consumables in your bags that BuffY does not know.
- [ ] German client: texts in German; Options → Language switches and reloads.
