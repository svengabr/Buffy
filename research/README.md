# Research

- `item-verification.json`: every item of `Data/Items.lua` as Wowhead's WoW Forever tooltip names it, with its
  use spells (the cache of `tools/verify_items.py`).
- `wowhead/` (local only, not in the repository): the extracts of the Wowhead Forever class guides
  ("Enchants & Consumables") and of "Consumables & Elixir Stacking" the data was built from. They are Wowhead's
  text, so they stay out of the public repository. Each spec in `Data/Specs.lua` links its guide; fetch them again
  with the WoWheadScraper (`get()` handles Wowhead's challenge).
