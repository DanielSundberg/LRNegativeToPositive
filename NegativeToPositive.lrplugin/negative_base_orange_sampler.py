#!/usr/bin/env python3
"""Estimate film-base RGB from bright, relatively unsaturated orange pixels."""
import sys
from PIL import Image


def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: negative_base_orange_sampler.py IMAGE RESULT")
    image_path, result_path = sys.argv[1:]
    image = Image.open(image_path).convert("RGB")
    # Sampling a bounded preview keeps the per-pixel scan quick for large inputs.
    resampling = getattr(Image, "Resampling", Image)
    image.thumbnail((700, 700), resampling.LANCZOS)
    hsv = image.convert("HSV")
    candidates = []
    for (red, green, blue), (hue, saturation, value) in zip(image.getdata(), hsv.getdata()):
        # Pillow hue is 0..255 for 0..360 degrees. Keep orange hues, exclude
        # near-gray pixels whose hue is unstable, and ignore darker scene areas.
        if 7 <= hue <= 36 and 30 <= saturation <= 230 and value >= 90:
            score = value - 0.25 * saturation
            candidates.append((score, red, green, blue))

    if not candidates:
        raise SystemExit("No bright orange pixels were found; use the eyedropper instead.")

    candidates.sort(key=lambda item: item[0], reverse=True)
    # Average the highest-scoring 1% to reduce noise from individual pixels.
    count = max(1, round(len(candidates) * 0.01))
    selected = candidates[:count]
    values = [max(1, min(254, round(sum(pixel[channel] for pixel in selected) / count)))
              for channel in range(1, 4)]
    with open(result_path, "w", encoding="ascii") as output:
        output.write("%d,%d,%d" % tuple(values))


if __name__ == "__main__":
    main()
