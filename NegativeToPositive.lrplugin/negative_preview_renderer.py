#!/usr/bin/env python3
"""Render the plugin's per-channel negative conversion into a preview JPEG."""
import sys
from PIL import Image, ImageEnhance, ImageFilter, ImageOps


def channel_lut(base):
    base = max(1, min(254, int(base + 0.5)))
    return [round(255 * (base - value) / base) if value < base else 0
            for value in range(256)]


def exposure_lut(stops):
    gain = 2 ** stops
    def convert(value):
        srgb = value / 255.0
        linear = srgb / 12.92 if srgb <= 0.04045 else ((srgb + 0.055) / 1.055) ** 2.4
        linear = min(1.0, linear * gain)
        srgb_out = 12.92 * linear if linear <= 0.0031308 else 1.055 * (linear ** (1 / 2.4)) - 0.055
        return max(0, min(255, round(srgb_out * 255)))
    return [convert(value) for value in range(256)]


def temperature_luts(amount):
    # Approximate a warm/cool white-balance shift on the rendered preview.
    warmth = amount / 100.0
    red_gain = 2 ** (warmth / 4)
    blue_gain = 2 ** (-warmth / 4)
    def channel_lut(gain):
        def convert(value):
            srgb = value / 255.0
            linear = srgb / 12.92 if srgb <= 0.04045 else ((srgb + 0.055) / 1.055) ** 2.4
            linear = min(1.0, linear * gain)
            srgb_out = 12.92 * linear if linear <= 0.0031308 else 1.055 * (linear ** (1 / 2.4)) - 0.055
            return max(0, min(255, round(srgb_out * 255)))
        return [convert(value) for value in range(256)]
    return channel_lut(red_gain), channel_lut(1.0), channel_lut(blue_gain)


def tone_endpoint_lut(whites, blacks):
    def convert(value):
        normalized = value / 255.0
        highlight_weight = normalized * normalized
        shadow_weight = (1.0 - normalized) ** 2
        adjusted = value + whites * 0.64 * highlight_weight + blacks * 0.64 * shadow_weight
        return max(0, min(255, round(adjusted)))
    return [convert(value) for value in range(256)]


FILM_STYLES = {
    "Neutral": (0, 0, 0, 0),
    "NaturalPortrait": (-16, -20, 8, 0),
    "WarmConsumer": (-8, 20, 24, 0),
    "VividColor": (25, 48, 0, 0),
    "FadedVintage": (-36, -32, 18, 2),
    "ClassicBW": (18, -100, 0, 0),
    "Sepia": (8, -100, 0, 0),
    "CrossProcess": (-16, -12, 14, 1),
    "Kodachrome": (18, 18, 8, 0),
    "Polaroid": (-24, -24, 10, 2),
    "BlueGreenGlow": (28, -8, -10, 0),
}


def apply_film_style(image, style, strength):
    contrast, saturation, warmth, fade = FILM_STYLES[style]
    amount = max(0.0, min(100.0, strength)) / 100.0
    if warmth:
        image = Image.merge("RGB", tuple(
            channel.point(lut) for channel, lut in zip(image.split(), temperature_luts(warmth * amount))
        ))
    if contrast:
        image = ImageEnhance.Contrast(image).enhance(1.0 + contrast * amount / 100.0)
    if style == "ClassicBW":
        image = ImageEnhance.Color(image).enhance(0.0)
    elif saturation:
        image = ImageEnhance.Color(image).enhance(max(0.0, 1.0 + saturation * amount / 100.0))
    channel_shifts = {
        "CrossProcess": ((8, 14), (3, 8), (-7, -12)),
        "Kodachrome": ((-3, 8), (1, 5), (5, -4)),
        "Polaroid": ((4, 8), (-1, 5), (8, -3)),
        "BlueGreenGlow": ((-8, -4), (9, 8), (14, 4)),
    }
    if style in channel_shifts:
        def channel_lut(shadow_shift, highlight_shift):
            values = []
            for value in range(256):
                normalized = value / 255.0
                shadow_weight = (1.0 - normalized) ** 2
                highlight_weight = normalized ** 2
                shifted = value + amount * (shadow_shift * shadow_weight + highlight_shift * highlight_weight)
                values.append(max(0, min(255, round(shifted))))
            return values

        image = Image.merge("RGB", tuple(
            channel.point(channel_lut(shadow, highlight))
            for channel, (shadow, highlight) in zip(image.split(), channel_shifts[style])
        ))
    if style == "Sepia":
        monochrome = ImageOps.grayscale(image)
        sepia = ImageOps.colorize(monochrome, black=(40, 23, 8), white=(255, 239, 207))
        image = Image.blend(monochrome.convert("RGB"), sepia, amount)
    if style == "BlueGreenGlow":
        radius = max(2, min(image.size) * 0.012)
        blurred = image.filter(ImageFilter.GaussianBlur(radius=radius))
        luminance = ImageOps.grayscale(image)
        highlight_mask = luminance.point(lambda value: max(0, min(160, (value - 150) * 2)))
        bloom = Image.composite(blurred, image, highlight_mask)
        image = Image.blend(image, bloom, 0.28 * amount)
    if fade:
        lift = 12 * fade * amount
        image = image.point([max(0, min(255, round(value * (1 - 0.025 * fade * amount) + lift)))
                             for value in range(256)] * 3)
    return image


def main():
    if len(sys.argv) != 12:
        raise SystemExit("Usage: negative_preview_renderer.py INPUT OUTPUT RED GREEN BLUE EXPOSURE TEMPERATURE WHITES BLACKS STYLE STRENGTH")
    input_path, output_path = sys.argv[1:3]
    bases = [int(value) for value in sys.argv[3:6]]
    exposure = float(sys.argv[6])
    temperature = float(sys.argv[7])
    whites, blacks = float(sys.argv[8]), float(sys.argv[9])
    style, style_strength = sys.argv[10], float(sys.argv[11])
    if style not in FILM_STYLES:
        raise SystemExit("Unknown film style")
    if not 0 <= style_strength <= 100:
        raise SystemExit("Style strength must be between 0 and 100")
    if any(value < 1 or value > 254 for value in bases):
        raise SystemExit("RGB values must be between 1 and 254")
    if not -5 <= exposure <= 5:
        raise SystemExit("Exposure must be between -5 and +5 stops")
    if not -100 <= temperature <= 100:
        raise SystemExit("Temperature adjustment must be between -100 and +100")
    if not -100 <= whites <= 100 or not -100 <= blacks <= 100:
        raise SystemExit("Whites and Blacks must be between -100 and +100")

    image = Image.open(input_path).convert("RGB")
    image = image.point(exposure_lut(exposure) * 3)
    channels = image.split()
    converted = Image.merge("RGB", tuple(
        channel.point(channel_lut(base)) for channel, base in zip(channels, bases)
    ))
    converted = Image.merge("RGB", tuple(
        channel.point(lut) for channel, lut in zip(converted.split(), temperature_luts(temperature))
    ))
    endpoint_lut = tone_endpoint_lut(whites, blacks)
    converted = converted.point(endpoint_lut * 3)
    converted = apply_film_style(converted, style, style_strength)
    converted.save(output_path, "JPEG", quality=95)


if __name__ == "__main__":
    main()
