#!/usr/bin/env python3
"""Estimate RGB clear-film-base values from the border of a JPEG scan.

Requires Pillow: python -m pip install Pillow
Use a rendered JPEG with the clear film edge visible on at least two sides.
"""
import argparse
from statistics import median
from PIL import Image

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", help="JPEG/TIFF/PNG rendered scan with film edge")
    parser.add_argument("--band", type=float, default=0.035,
                        help="border band as fraction of image width/height (default 0.035)")
    parser.add_argument("--exclude-corners", type=float, default=0.08,
                        help="exclude this fraction of each side near corners (default 0.08)")
    args = parser.parse_args()

    if not 0.005 <= args.band <= 0.2:
        parser.error("--band must be between 0.005 and 0.2")

    im = Image.open(args.image).convert("RGB")
    w, h = im.size
    px = im.load()
    bx = max(1, round(w * args.band))
    by = max(1, round(h * args.band))
    corner_x = round(w * args.exclude_corners)
    corner_y = round(h * args.exclude_corners)

    samples = [[], [], []]
    # Sample inner strips along all four edges, excluding corner regions.
    for y in range(by, h - by):
        if y < corner_y or y >= h - corner_y:
            continue
        for x in range(bx):
            p = px[x, y]
            for c in range(3): samples[c].append(p[c])
        for x in range(w - bx, w):
            p = px[x, y]
            for c in range(3): samples[c].append(p[c])

    for x in range(bx, w - bx):
        if x < corner_x or x >= w - corner_x:
            continue
        for y in range(by):
            p = px[x, y]
            for c in range(3): samples[c].append(p[c])
        for y in range(h - by, h):
            p = px[x, y]
            for c in range(3): samples[c].append(p[c])

    if not samples[0]:
        raise SystemExit("No border pixels sampled. Try a larger --band or smaller --exclude-corners.")

    rgb = tuple(round(median(ch)) for ch in samples)
    print(f"Film base RGB: {rgb[0]}, {rgb[1]}, {rgb[2]}")
    print("Enter these values in the Lightroom plug-in dialog.")
    print("Check the sampled border visually; the scan border must be clear film, not the holder/background.")

if __name__ == "__main__":
    main()
