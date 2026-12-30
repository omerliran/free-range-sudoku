#!/usr/bin/env python3
"""Checks the App Store listing against Apple's limits. Run from anywhere: python3 Store/check.py"""
import pathlib, struct, sys

here = pathlib.Path(__file__).parent
bad = []
def need(ok, what):
    print("ok  " if ok else "FAIL", what)
    if not ok: bad.append(what)

text = lambda name: (here / "en-US" / f"{name}.txt").read_text().strip()
for name, limit in [("name", 30), ("subtitle", 30), ("promotional_text", 170), ("description", 4000)]:
    n = len(text(name)); need(0 < n <= limit, f"{name}: {n} of {limit} characters")
words = text("keywords").split(",")
n = len(text("keywords").encode()); need(n <= 100, f"keywords: {n} of 100 bytes")
need(all(len(w) > 2 and w == w.strip() for w in words) and len(set(words)) == len(words), "keywords are unique and longer than two letters")
need(not set(words) & set(text("name").lower().split()), "keywords don't repeat the name")
for url in ("support_url", "privacy_url"): need(text(url).startswith("https://"), url)

sizes = {"iphone-6.3": {(1179, 2556), (1206, 2622)}, "iphone-6.9": {(1260, 2736), (1290, 2796), (1320, 2868)},
         "ipad-13": {(2064, 2752), (2048, 2732)}}
for folder, allowed in sizes.items():
    shots = sorted((here / "screenshots" / folder).glob("*.png"))
    need(1 <= len(shots) <= 10, f"{folder}: {len(shots)} screenshots (1 to 10 allowed)")
    for s in shots:
        head = s.read_bytes()[:26]
        need(struct.unpack(">II", head[16:24]) in allowed and head[25] == 2, f"{folder}/{s.name}: accepted size, no transparency")
for name, size in [("header", (3840, 1646)), ("search", (3840, 2560))]:
    head = (here / "artwork" / f"{name}.png").read_bytes()[:26]
    need(struct.unpack(">II", head[16:24]) == size and head[25] == 2, f"artwork/{name}.png: accepted size, no transparency")
sys.exit(bool(bad))
