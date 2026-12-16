"""Crops the pictures of the last /buffy shots run and saves them as media/gallery/*.jpg (README, CurseForge).

python tools/gallery.py "C:/Spiele/World of Warcraft/_forever_/Screenshots"
"""
import datetime
import pathlib
import sys

import numpy as np
from PIL import Image, ImageChops

# the order of Shots.STEPS in UI/Shots.lua
NAMES = ["01-full", "02-column", "03-bar", "04-raid-20", "05-raid-40", "06-options-general", "07-options-layout",
         "08-options-rows"]
MARGIN = 40
GAP = 4  # seconds between two pictures of the same run, at most


def taken(path):
    return datetime.datetime.strptime(path.stem, "WoWScrnShot_%m%d%y_%H%M%S")


def last_run(folder):
    shots = sorted(folder.glob("WoWScrnShot_*.jpg"), key=taken)
    run = shots[-1:]
    for shot in reversed(shots[:-1]):
        if (taken(run[0]) - taken(shot)).total_seconds() > GAP:
            break
        run.insert(0, shot)
    return run


def crop(image):
    """The background only changes from top to bottom: the widest block that differs from the left edge is BuffY
    (icons of other addons can stand next to it)."""
    edge = image.crop((0, 0, 1, image.height)).resize(image.size)
    mask = np.asarray(ImageChops.difference(image, edge).convert("L")) > 12
    columns = np.flatnonzero(mask.any(axis=0))
    left, right = max(((block[0], block[-1]) for block in np.split(columns, np.flatnonzero(np.diff(columns) > 8) + 1)),
                      key=lambda block: block[1] - block[0])
    rows = np.flatnonzero(mask[:, left:right + 1].any(axis=1))
    box = [int(v) for v in (left, rows[0], right + 1, rows[-1] + 1)]
    return image.crop((max(0, box[0] - MARGIN), max(0, box[1] - MARGIN), min(image.width, box[2] + MARGIN),
                       min(image.height, box[3] + MARGIN)))


def main():
    run = last_run(pathlib.Path(sys.argv[1]))
    if len(run) != len(NAMES):
        sys.exit(f"the last run has {len(run)} pictures, expected {len(NAMES)}")
    out = pathlib.Path(__file__).resolve().parent.parent / "media" / "gallery"
    out.mkdir(parents=True, exist_ok=True)
    for shot, name in zip(run, NAMES):
        picture = crop(Image.open(shot).convert("RGB"))
        picture.save(out / f"{name}.jpg", quality=92)
        print(shot.name, "->", name, picture.size)


main()
