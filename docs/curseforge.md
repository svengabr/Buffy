# CurseForge release

## Steps (once)

1. **Create the project** on CurseForge (texts below). Done 2026-12-14: project ID **1875058**.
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

`media/logo.png` (512×512), drawn by `tools/make_logo.py`: a checklist card (green check, yellow mark, red cross)
with an elixir flask. Own artwork, no game assets.

## Description

`README.md` without the title and without the "Development" section. CurseForge renders Markdown.

## Gallery

`/buffy shots` (out of combat) takes most of them by itself: made-up consumables (most rows up, one in the
bags, one missing, potions on cooldown) on a neutral dark background without the rest of the interface, the
board 1.6 times larger. One picture each of full, column and bar, the raid check with 20 and with 40 made-up
players (some with flask, food and elixirs, some without), then Options → General, Layout and Rows,
two seconds apart, into the game's `Screenshots` folder. Everything comes back afterwards; combat stops it.
The tooltip picture (4) is taken by hand.

Set BuffY to English first (Options → General → Language, then `/reload`). Then `python tools/gallery.py <Screenshots folder>` crops the
pictures of the last run into `media/gallery/`. The description loads them from GitHub, so push before updating it.

The pictures:

1. Full view (featured image) – "Every row of your spec with its name and alternatives. Green: up, with the time
   left. Yellow: in your bags. Red: missing."
2. Column – "One icon per row with its time left."
3. Bar – "One icon per row side by side."
4. A tooltip with the yellow mark (e.g. Grizzly while Mongoose is up) – "Only one 2% crit bonus from elixirs counts:
   BuffY shows which part of an elixir would add nothing."
5. Options → Layout – "Three layouts, background opacity, border, icon size."
6. Options → Rows – "Extra rows: situational potions, explosives, Blasted Lands, scrolls."
7. Raid check, 20 players – "On a ready check: who has which buffs, flask, food and elixirs, and what is missing."
8. Raid check, 40 players – "A full raid side by side."

## Before each release

- `luajit tests/run.lua` and `python tools/verify_items.py` (online: catches a changed or removed Forever item)
- `docs/ingame-checklist.md` on at least one character
- `CHANGELOG.md`: a `## <version>` section
