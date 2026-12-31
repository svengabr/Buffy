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
- [ ] Enhancement shaman without an imbue: the Imbue row is red; a click casts Windfury Weapon on the main hand and
      the row turns green, with the name of the imbue in its tooltip. An oil on the same weapon lights its own row.
- [ ] Ready check: the strip shows right above the ready check window (also with EllesmereUI), its icons work, it
      goes when the check is over and on a pull. `/buffy ready` shows it without a group.
- [ ] Hunter: the Ammo row shows arrows with a bow or crossbow, bullets with a gun. The loaded ammo is green; with better
      ammo in the bags that one is yellow, a click loads it and it turns green. The count is right, nothing is used up.
- [ ] Engineer: Explosives and Repair Bot rows are there without switching anything on; both can be switched off under
      Options → Rows and stay off after a reload. Without Engineering neither shows.
- [ ] Warrior / rogue with a bow, crossbow or gun: the Ammo row is there, any loaded ammo is fine; with a thrown weapon
      it is not.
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
- [ ] In combat: C opens the board with the character window, C closes both; no "action blocked" error. The same with the
      minimap button and the own window. Folded: the handle shows, a click opens the board. After the fight the icons work.
- [ ] In combat inside a raid instance: the buffs from the pull are still shown as up.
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

## Beside the character window
- [ ] C: the board sits right of the side tabs, top level with the window, as tall as it. No Lua error (also with the
      health text on the player frame turned on).
- [ ] Every tab of the character window (reputation, skills, ...): the board stays. The right pane folded in: the board
      follows the window's edge.
- [ ] A spec with many rows (optional rows on): no scrolling, rows get lower, nothing cut off at the bottom.
- [ ] The arrow folds in two steps: one icon per row with its time (the active one, else the one to use), then the
      handle (count up/total); C again: still folded; a click on the handle opens the whole board, every row drawn.
- [ ] Options → Layout: size 70-160 % and spacing across and down 0-10 change the board at once; large sizes reach
      below the window. Text stays sharp at 130 % and more (no frame scale).
- [ ] Compact view: short row names (Stärke, 2 % Krit) in yellow/red/grey where the board said "Tasche"/"fehlt".
- [ ] Ready check and entering a raid: nothing opens by default. Once switched on, with the window closed: the board shows alone where it docks; C: it docks. Pull: it
      goes. Opened with C: it hides in combat and comes back after the fight.
- [ ] Open a second window (spellbook, bags) in and out of combat: no "action blocked" error, the board follows.
- [ ] The BuffY key binding (set it anew): opens and closes the character window like C.
- [ ] /buffy shots with the character window open: the board is in the first two pictures, everything back afterwards.

## Own window
- [ ] Options → Layout: three cards with pictures, the one in use marked. A click switches at once.
- [ ] Own window: /buffy, the minimap button and the key binding open and close it; C does not touch it. The cross closes it.
- [ ] Drag it by the header, a row name or the ground: it stays there after closing, a /reload and folding (the top
      right corner keeps its place). An icon does not move it. Locked: it does not move. /buffy reset: back to the middle.
- [ ] The arrow leaves one icon per row, the other arrow brings the rows back; the card in the options follows.
- [ ] Pull: it goes, also while it is dragged; after the fight it is back. No "action blocked" error.
- [ ] The minimap button shows only with the own window; hide it in the options; drag it around the minimap.
- [ ] Size and spacing survive a /reload.

## Edit mode
- [ ] Without the pen: drag an icon and let go (also onto another icon): nothing is used, a hint names the pen.
- [ ] "Ask before the first use" (on by default): first click asks, after Yes the next click uses; another zone or
      instance asks again. Switched off: a click uses at once.
- [ ] The pen is a framed button with a pencil, gold while editing.
- [ ] The pen: numbers on the icons, crosses, a + per row; clicks no longer use items.
- [ ] Drag an icon left or right: the gold bar shows where it lands; the order stays after a /reload and on another
      character of the same spec.
- [ ] The cross hides an icon; the last icon of a row stays (message in chat).
- [ ] +: search "Elemental" finds the Elemental Sharpening Stone (bags first). An item dropped from the bags onto the +
      goes in; shift-click on a bag item while the search box has focus too. Own items have a blue corner.
- [ ] An unknown flask or elixir added: green with its time left once it is up.
- [ ] A flask dropped onto the weapon row: message naming the right row.
- [ ] "Reset spec" and Options → General → "Reset my rows" (asks first).
- [ ] Close the character window or get pulled while dragging: no icon stuck on the cursor.

## Misc
- [ ] `/buffy scan` lists consumables in your bags that BuffY does not know.
- [ ] German client: texts in German; Options → Language switches and reloads.
