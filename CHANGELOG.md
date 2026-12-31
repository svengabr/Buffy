# Changelog

## 0.10.0

- **Ammo.** Hunters, warriors and rogues now have an Ammo row, on by default: arrows with a bow or crossbow, bullets with a gun, from epic
  to common, with how many you carry. Green is loaded, yellow is better ammo waiting in your bags, and a click loads it.
  Lesser ammo shows once you carry it. The strip on a ready check warns too, when your good ammo is not loaded or you
  have none. Warriors and rogues only pull with it, so for them any loaded ammo is fine. Hide the row under Options → Rows.
- **For engineers:** the Explosives row (sapper charge, dynamite, bombs) is now on by default, and a new row reminds you
  to bring a repair bot. The EZ-Thro versions made for everybody else show only once you carry them. Switch both rows
  off under Options → Rows.

## 0.9.0

- **Your consumables on a ready check.** A strip above the ready check window shows one line of icons, one per row of your
  board: green is up (with the time left), orange and pulsing runs out soon, yellow is still in your bags, red is missing. Click an icon to use
  it. It goes when the check is over or a fight starts. `/buffy ready` shows it at any time,
  `/buffy ready test` with made-up buffs in every state; switch it off under
  Options → General. Rows you hide under Options → Rows are left out here too.
- **Weapon imbues for Enhancement Shamans:** Windfury, Flametongue, Rockbiter and Frostbrand Weapon have a row of their
  own next to the oil, on the board and on the strip. It is red while no imbue is up, and a click casts it.

## 0.8.0

- **BuffY speaks seven more languages:** French, Spanish, Italian, Brazilian Portuguese, Korean, and simplified and
  traditional Chinese. It follows your game client; Latin American clients get the Spanish texts. You can also pick one
  under Options → General → Language. These translations are machine-made, so please report on GitHub what reads wrong.
- With Russian, Korean or Chinese picked on a client in another script, the board uses the game's font for that script.
- The tooltip of the Natural flasks said "2%%" instead of "2%" in English and German.

## 0.7.0

- **BuffY speaks Russian.** It is chosen by itself on a Russian client, or pick Русский under Options → General →
  Language. Thanks to KiraPixel for the translation.
- The options window switches its language at once. Until now it mixed both languages until a `/reload`. A `/reload` is
  still needed for a few other texts, such as the key binding. Also by KiraPixel.
- The narrow board shows only the number of active consumables in its header, without the word next to it. In some
  languages the count ran out of the left edge. Also by KiraPixel.

## 0.6.2

- **The board opens in combat too**, with the character window, the minimap button, `/buffy` or the key binding. It is to
  look at only then: the game lets no addon open buttons that use items in a fight. After the fight the usual board takes
  over. Where the game hides your buffs in combat, it shows those from the pull with their time left.

## 0.6.1

- The pictures on the layout cards no longer cut off long row names, and a missing item has a red frame there, not a red
  icon.

## 0.6.0

- **The board can be a window of its own again.** Options → Layout has a card with a picture for each layout: beside the
  character window (as before), an own window, or an own window with one icon per row. The own window opens with
  `/buffy`, the minimap button or the key binding, and you drag it wherever you like. It has the new look, edit mode
  included. You can lock it, and `/buffy reset` puts it back in the middle.
- The minimap button is back for the own window. You can hide it under Options → Layout.
- Size and spacing moved to Options → Layout.
- The size of the board was forgotten with every login and `/reload`. It stays now.
- A ready check no longer opens the board by itself either. Switch it on under Options → General if you want it. The
  raid check for leaders and assistants still opens on a ready check.

## 0.5.1

- The board no longer shows by itself when you enter a raid. Switch it on again under Options → General if you want it.
  A ready check still shows it.
- A ready check during a fight no longer opens the board after the fight, long after the check was over.

## 0.5.0

- Dragging an icon without edit mode no longer uses the item. Until now letting go of a drag counted as a click and
  drank the flask. Sorting still needs the pen; a hint says so.
- The edit button is a real button with a pencil.
- The board is a little larger, and Options → General has sliders for its size and for the spacing across (between
  the icons) and down (between the rows). The size changes the icons and the fonts themselves, so the text stays
  sharp. When the board no longer fits the character window's height, it reaches below it; it still never scrolls.
- Folding takes two steps: the first click on the arrow leaves one icon per row (like the old column) with its time
  left, or a short name of the row (Strength, 2% crit) in the colour of its state; the second folds the board into
  the handle.
- BuffY asks before the first use in each instance or zone. Until you say yes, a click only asks; after that the icons
  work as usual until you leave the instance or zone. Switch it off under Options → General.

## 0.4.0

- **The board lives beside the character window.** It opens and closes with it (C), right of its side tabs, and is as
  tall as the window. It never scrolls: with more rows the rows get lower. The arrow folds it into a slim handle.
- New look: sections for flasks and elixirs, food and drink, weapon, situational and stock; a strip with one stroke per
  row; the time left on the right, orange under ten minutes; "in bags" and "missing" in words.
- **Edit mode** (the pen): drag icons left or right to set your own order, hide icons, and add consumables BuffY
  doesn't list, by name, from your bags or by shift-click. It holds per spec for all your characters.
- Entering a raid, a ready check and `/buffy` show the board on its own in the same place; the
  game doesn't let addons open the character window. The BuffY key binding now opens the character window like C, so
  set it again if you had one.
- The free-floating board is gone, and with it the column and bar layouts, moving, size, background, border, icon size,
  `/buffy reset` and the minimap button. Options and raid check: `/buffy options`, `/buffy raid`, or the cog on the board.
- Elemental Sharpening Stone was missing. It now shows as an alternative wherever stones do, on the off hand too.
- **Raid check.** Raid leaders and assistants see on a ready check who has which buffs and what is missing: one row per
  player with their answer, class buffs, flask, food, drink and elixirs. It needs nobody else to have BuffY.
- What counts as a gap is up to you: flask, food and the number of elixirs (menu "Asked for" in the window).
- Click a buff to say in the raid chat who lacks it and who can cast it, click a player to whisper what is missing.
- Open it any time with `/buffy raid`. `/buffy raid test` shows it with made-up
  players.
- `/buffy shots` also takes pictures of the raid check with a made-up raid of 20 and of 40: some with a flask, some without.
- Changing the language no longer causes an error. The game does not let addons reload the interface, so BuffY asks you to
  type `/reload`.

## 0.3.1

- BuffY no longer works in the background while the board is closed. Until now every change of your buffs, bags,
  cooldowns or gear recalculated the hidden board, in combat too.
- The board is up to date the moment it opens, not a fraction of a second later.

## 0.3.0

- BuffY sees who is in your group. Without a mage, casters, healers, hunters and Enhancement get an Intellect row;
  without a priest, a Spirit row. The 2% crit row then starts with Elixir of the Owl, or with Elixir of the Whale or
  Sages. With a mage and a priest both rows are gone and Elixir of the Mongoose comes first. Crit elixirs also show in
  the row of their Spirit or Intellect.
- All healers share one complete list, whatever their guides leave out: flasks, crit elixirs, health, alcohol, oils,
  potions, runes and healthstone.
- All tanks share one complete list, too. Only what the class itself needs differs: rage or mana, weapon, Holy Power.
- Every spec has a health row (Elixir of the Phalanx, Elixir of Greater Fortitude) and a health regeneration row
  (Troll's Blood Elixir), whether or not its guide names them. So far healing priests, Holy
  Paladin, Elemental and Balance had no health row, and most specs, tanks included, no health regeneration. Rows you do
  not want can be switched off under Options → Rows.
- Items that cannot be had in Forever yet (Major Troll's Blood Elixir, Mageblood Elixir, Brilliant Mana Oil, Brilliant
  Wizard Oil: all from Zul'Gurub and the Zandalar Tribe) are hidden until you carry one.
- Frost Mage: Scroll of Imbue Greater Frost in place of Greater Flame.
- Scroll of Greater Cryoblast only shows for mages; nobody else can use it.
- Elixir of Cunning counts as an Intellect elixir, too: it gives 25 of each.
- Checked against the presets of the simulator wowsims: rogues get sharpening stones and weightstones next to their
  poisons; cats Elixir of Minor Force, Greater Arcane Elixir and Elixir of Fire Power (for Dragonbreath Chili); cats, Arms
  and Fury Flask of Natural Aggression; Protection Warriors and bears Major Frenzy Potion; healers Soaring Pamplona.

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
