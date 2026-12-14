# CurseForge release

## Steps (once)

1. **Create the project** on CurseForge (texts below). Note the project ID it shows.
2. Add the ID to `Buffy.toc` under `## Author: Conoar`: `## X-Curse-Project-ID: <id>`
3. **GitHub repository** `svengabr/Buffy`, push `main`. Secret `CF_API_KEY` (CurseForge → My API Tokens), as for
   Guildy. Optionally `## X-Website: https://github.com/svengabr/Buffy` in `Buffy.toc`.
4. **Release:** the section `## <version>` in `CHANGELOG.md` must exist, then tag and push:
   `git tag v0.1.0 && git push origin v0.1.0`. `.github/workflows/release.yml` runs the tests and the BigWigs
   packager (`.pkgmeta`), uploads to CurseForge and makes the GitHub release with that changelog section.

Without the workflow: `python tools/package.py 0.1.0` builds `dist/Buffy-0.1.0.zip` the same way, to upload by
hand (CurseForge → Files → Upload, game version WoW Forever, release type Release, changelog from `CHANGELOG.md`).

## Project name

BuffY – Raid Consumables

(In game the title is `BuffY`; folder, `.toc`, SavedVariables and repository stay `Buffy`, the slug `buffy`, like CooldownY/Cooldowny.)

## Summary (one line, English)

Raid consumable checklist for WoW Forever: detects your spec and shows the right flasks, elixirs, food, oils and potions, what is up, what you carry and what won't stack. One click to use.

## Class

Addons

## Main category

Buffs & Debuffs

## Additional categories

- Bags & Inventory
- Combat

## Logo

Still to make: 400×400 or larger, square. Idea: the potion icon BuffY uses (`INV_Potion_97`) on a dark ground with a
small green check, like the ElixirBoard art but our own. (ElixirBoard's images are not ours: do not use them.)

## Description

`README.md` without the title and without the "Development" section. CurseForge renders Markdown.

## Gallery

In-game screenshots, taken on your own character (raid buffs up, so the board is mostly green):

1. Full view (featured image) – "Every row of your spec with its name and alternatives. Green: up, with the time
   left. Yellow: in your bags. Red: missing."
2. Column next to the raid frames – "One icon per row with its time left."
3. Bar above the action bars – "One icon per row side by side."
4. A tooltip with the yellow mark (e.g. Grizzly while Mongoose is up) – "Only one 2% crit bonus from elixirs counts:
   BuffY shows which part of an elixir would add nothing."
5. Options → Layout – "Three layouts, background opacity, border, icon size."
6. Options → Rows – "Extra rows: situational potions, explosives, Blasted Lands, scrolls."

## Before each release

- `luajit tests/run.lua` and `python tools/verify_items.py` (online: catches a changed or removed Forever item)
- `docs/ingame-checklist.md` on at least one character
- `CHANGELOG.md`: a `## <version>` section
