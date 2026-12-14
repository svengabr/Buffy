# Tools

`verify_items.py` checks every item in `Data/Items.lua` against Wowhead's WoW Forever data
(`nether.wowhead.com/forever/tooltip/item/<id>`): the name must match the `-- Name` comment, each `spell = n`
must be a spell of the item's Use line, and `alt` IDs must exist. Run it before every release and after a
Forever patch (`--refresh`). Needs `pip install curl_cffi`. The cache is `research/item-verification.json`.
