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

(In game the title is `BuffY`; folder, `.toc`, SavedVariables and repository stay `Buffy`, the CurseForge slug is `buffy-raid-consumables`.)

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

`README.md` without the title, the logo, the line about the gallery and the "Development" section. CurseForge renders
Markdown.

## Gallery

`/buffy shots` (out of combat) takes most of them by itself: made-up consumables (most rows up, one in the
bags, one missing, potions on cooldown) on a neutral dark background without the rest of the interface, the
board 1.6 times larger, on its own (the character window stays hidden with the rest of the interface). One picture
of the board and one in edit mode, the raid check with 20 and with 40 made-up players (some with flask, food and
elixirs, some without), then Options → General, Layout and Rows,
two seconds apart, into the game's `Screenshots` folder. Everything comes back afterwards; combat stops it.

Set BuffY to English first (Options → General → Language, then `/reload`). Then `python tools/gallery.py <Screenshots folder>` crops the
pictures of the last run into `media/gallery/`. The description loads them from GitHub, so push before updating it.

Title and description of each picture (256 characters at most):

1. **The board** (`01-board.jpg`): Beside your character window or in a window of its own: every row of your spec, best item first, alternatives next to it. Green check: up, with the time left. Yellow question mark: in your bags, not used yet. Red cross: missing.
2. **Edit mode** (`02-edit.jpg`): Drag icons left or right to set your own order, hide what you don't use, and add consumables BuffY doesn't list. Holds per spec for all your characters.
4. **Raid check, 20 players** (`04-raid-20.jpg`): For raid leaders and assistants: on a ready check you see who is ready and who lacks class buffs, a flask, food or elixirs. Red frames are gaps, yellow ones run out soon. The players here are made up.
5. **Raid check, 40 players** (`05-raid-40.jpg`): A full raid side by side. Click a buff to announce in chat who is missing it, or click a player to whisper them.
6. **Options: General** (`06-options-general.jpg`): Pick your spec and language, choose whether the board shows up on its own (entering a raid, a ready check), and reset your own rows.
7. **Options: Layout** (`07-options-layout.jpg`): The board beside your character window, in a window of its own, or slim with one icon per row. Size and spacing for all of them.
8. **Options: Rows** (`08-options-rows.jpg`): Hide rows you don't need, or add extra ones for situational potions, explosives, Blasted Lands buffs and scrolls.

## Before each release

- `luajit tests/run.lua` and `python tools/verify_items.py` (online: catches a changed or removed Forever item)
- `docs/ingame-checklist.md` on at least one character
- `CHANGELOG.md`: a `## <version>` section
