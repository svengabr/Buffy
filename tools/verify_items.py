"""Checks Data/Items.lua against Wowhead's WoW Forever data.

    python tools/verify_items.py            fetch what the cache lacks, then check
    python tools/verify_items.py --refresh  fetch every item again (after a Forever patch)
    python tools/verify_items.py --offline  check against the cache only

For every `Item(<id>, ...) -- <Name>` line: the item must exist in Forever under that name, and every
`spell = <n>` of its effects must be a spell its "Use:" line applies. Alternative IDs (`alt = { ... }`) must
exist too. Exit code 0 when all match, 1 otherwise (one line per problem).
Cache: research/item-verification.json (id -> name, use HTML). Polite: one request at a time, 0.3 s apart.
"""
import json, os, re, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS = os.path.join(ROOT, "Data", "Items.lua")
CACHE = os.path.join(ROOT, "research", "item-verification.json")
URL = "https://nether.wowhead.com/forever/tooltip/item/{}?locale=0"
LINE = re.compile(r"^Item\((\d+),(.*)\)\s*--\s*(.+?)\s*$")


def parse_items(path):
    items = []
    for line in open(path, encoding="utf-8"):
        m = LINE.match(line.strip())
        if not m:
            continue
        body = m.group(2)
        alts = re.search(r"alt = \{([^}]*)\}", body)
        items.append({
            "id": m.group(1),
            "name": m.group(3),
            "spells": [int(s) for s in re.findall(r"spell = (\d+)", body)],
            "alt": re.findall(r"\d+", alts.group(1)) if alts else [],
        })
    return items


def fetch(ids, cache):
    from curl_cffi import requests
    session = requests.Session(impersonate="chrome")
    for i in ids:
        try:
            r = session.get(URL.format(i), timeout=20)
            data = r.json() if r.status_code == 200 else {}
        except Exception as e:  # network trouble: leave it uncached, it reports as missing
            print(f"  fetch {i}: {type(e).__name__}", file=sys.stderr)
            continue
        tip = re.sub(r"\s+", " ", data.get("tooltip", ""))
        m = re.search(r"Use: (.*?)(\(\d|Max Stack|Sell Price|$)", tip)
        cache[i] = {"name": data.get("name"), "use": m.group(1).strip() if m else None}
        time.sleep(0.3)


def check(items, cache):
    problems = []
    for item in items:
        got = cache.get(item["id"])
        if not got or not got.get("name"):
            problems.append(f"{item['id']} {item['name']}: not in Forever's data")
            continue
        if got["name"] != item["name"]:
            problems.append(f"{item['id']}: named '{got['name']}' in Forever, '{item['name']}' in Data/Items.lua")
        uses = {int(s) for s in re.findall(r"spell=(\d+)", got.get("use") or "")}
        for spell in item["spells"]:
            if spell not in uses:
                problems.append(f"{item['id']} {item['name']}: buff spell {spell} not in its Use line {sorted(uses)}")
        for alt in item["alt"]:
            if not (cache.get(alt) or {}).get("name"):
                problems.append(f"{item['id']} {item['name']}: alternative ID {alt} not in Forever's data")
    return problems


def main(argv):
    cache = json.load(open(CACHE, encoding="utf-8")) if os.path.exists(CACHE) else {}
    items = parse_items(ITEMS)
    if "--offline" not in argv:
        wanted = [i["id"] for i in items] + [a for i in items for a in i["alt"]]
        todo = wanted if "--refresh" in argv else [i for i in wanted if not (cache.get(i) or {}).get("name")]
        if todo:
            fetch(todo, cache)
            with open(CACHE, "w", encoding="utf-8") as f:
                json.dump(cache, f, indent=1, ensure_ascii=False)
    problems = check(items, cache)
    for p in problems:
        print(p)
    print(f"{len(items)} items checked, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
