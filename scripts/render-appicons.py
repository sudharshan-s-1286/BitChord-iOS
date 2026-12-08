#!/usr/bin/env python3
"""Render the legacy `.appiconset` PNGs from the Icon Composer `.icon` sources.

Xcode 26 reads `*.icon` bundles, but Xcode 16 and iOS 16 need a classic asset-catalog
app icon. This script reproduces the artwork in the `.icon` bundles (background gradient plus
the three wave paths) as flat PNGs, so the legacy icon is the same design the modern one is,
not a placeholder.

    python3 scripts/render-appicons.py

Each `.icon/icon.json` supplies the light-appearance background gradient and the per-wave fill.
Rendering is supersampled and then downscaled, so edges stay clean at 60 px.

Requires Pillow (`pip install Pillow`).
"""
from __future__ import annotations

import json
import re
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "App" / "BitChord"
CATALOG = APP / "Assets.xcassets"

# Every legacy slot the catalog asks for. `TARGETED_DEVICE_FAMILY = "1,2"`, so both families are
# needed; the entries below reference one file per pixel size.
SLOTS = [
    # idiom, size points, scale
    ("iphone", "20x20", "2x"),
    ("iphone", "20x20", "3x"),
    ("iphone", "29x29", "2x"),
    ("iphone", "29x29", "3x"),
    ("iphone", "40x40", "2x"),
    ("iphone", "40x40", "3x"),
    ("iphone", "60x60", "2x"),
    ("iphone", "60x60", "3x"),
    ("ipad", "20x20", "1x"),
    ("ipad", "20x20", "2x"),
    ("ipad", "29x29", "1x"),
    ("ipad", "29x29", "2x"),
    ("ipad", "40x40", "1x"),
    ("ipad", "40x40", "2x"),
    ("ipad", "76x76", "1x"),
    ("ipad", "76x76", "2x"),
    ("ipad", "83.5x83.5", "2x"),
    ("ios-marketing", "1024x1024", "1x"),
]

SUPERSAMPLE = 4


def parse_path(d: str) -> list[list[tuple[float, float]]]:
    """Flatten an SVG path made of M/C/Z commands into closed polygons."""
    tokens = re.findall(r"[MCZ]|-?\d+(?:\.\d+)?", d)
    polygons: list[list[tuple[float, float]]] = []
    current: list[tuple[float, float]] = []
    point = (0.0, 0.0)
    index = 0

    def read_pair() -> tuple[float, float]:
        nonlocal index
        x, y = float(tokens[index]), float(tokens[index + 1])
        index += 2
        return x, y

    while index < len(tokens):
        command = tokens[index]
        index += 1
        if command == "M":
            if current:
                polygons.append(current)
            point = read_pair()
            current = [point]
        elif command == "C":
            control1 = read_pair()
            control2 = read_pair()
            end = read_pair()
            steps = 96
            start = point
            for step in range(1, steps + 1):
                t = step / steps
                u = 1 - t
                x = (
                    u * u * u * start[0]
                    + 3 * u * u * t * control1[0]
                    + 3 * u * t * t * control2[0]
                    + t * t * t * end[0]
                )
                y = (
                    u * u * u * start[1]
                    + 3 * u * u * t * control1[1]
                    + 3 * u * t * t * control2[1]
                    + t * t * t * end[1]
                )
                current.append((x, y))
            point = end
        elif command == "Z":
            if current:
                polygons.append(current)
            current = []
    if current:
        polygons.append(current)
    return polygons


def colour(value: str) -> tuple[float, float, float, float]:
    """`srgb:r,g,b,a` with 0-1 components to a 0-255 RGBA tuple."""
    numbers = [float(part) for part in value.split(":", 1)[1].split(",")]
    if len(numbers) == 3:
        numbers.append(1.0)
    return tuple(round(n * 255) for n in numbers)  # type: ignore[return-value]


def gradient(size: int, start: tuple[int, ...], stop: tuple[int, ...]) -> Image.Image:
    """A vertical linear gradient, opaque, in sRGB."""
    column = Image.new("RGBA", (1, size))
    for y in range(size):
        t = y / max(size - 1, 1)
        column.putpixel(
            (0, y),
            tuple(round(start[i] + (stop[i] - start[i]) * t) for i in range(3)) + (255,),
        )
    return column.resize((size, size), Image.Resampling.NEAREST)


def wave_color(spec: dict) -> tuple[tuple[int, ...], tuple[int, ...]] | None:
    """The light-appearance fill of a wave layer: (solid, None) or (start, stop) gradient."""
    value = spec["value"]
    if "solid" in value:
        solid = colour(value["solid"])
        return solid, None
    stops = [colour(stop) for stop in value["linear-gradient"]]
    return stops[0], stops[1]


def render(icon_dir: Path, pixels: int) -> Image.Image:
    spec = json.loads((icon_dir / "icon.json").read_text())
    background = spec["fill-specializations"][0]["value"]
    stops = [colour(stop) for stop in background["linear-gradient"]]

    big = pixels * SUPERSAMPLE
    canvas = gradient(big, stops[0], stops[1])

    assets = icon_dir / "Assets"
    for group in spec["groups"]:
        for layer in group["layers"]:
            # We render the light appearance; a layer hidden in light (or shown only in dark,
            # tinted, or clear) does not belong in the legacy icon.
            hidden = {
                entry["appearance"]
                for entry in layer.get("hidden-specializations", [])
                if entry.get("value") is True
            }
            if "light" in hidden:
                continue
            image_name = layer["image-name"]
            if image_name.lower().endswith(".png"):
                glow = Image.open(assets / image_name).convert("RGBA").resize(
                    (big, big), Image.Resampling.LANCZOS
                )
                canvas.alpha_composite(glow)
                continue
            polygons = parse_path((assets / image_name).read_text(encoding="utf-8"))
            fills = layer["fill-specializations"][0]
            first, second = wave_color(fills)
            if second is None:
                fill = Image.new("RGBA", (big, big), first)
            else:
                fill = gradient(big, first, second)
            mask = Image.new("L", (big, big), 0)
            draw = ImageDraw.Draw(mask)
            for polygon in polygons:
                draw.polygon([(x * SUPERSAMPLE, y * SUPERSAMPLE) for x, y in polygon], fill=255)
            canvas.paste(fill, (0, 0), mask)

    return canvas.resize((pixels, pixels), Image.Resampling.LANCZOS)


def contents(name: str, sizes: set[int]) -> str:
    images = []
    for idiom, size, scale in SLOTS:
        points = float(size.split("x")[0])
        pixels = round(points * int(scale[0]))
        if pixels not in sizes:
            continue
        images.append(
            {
                "filename": f"{name}-{pixels}.png",
                "idiom": idiom,
                "scale": scale,
                "size": size,
            }
        )
    return json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n"


def write_set(icon_name: str, asset_name: str) -> None:
    icon_dir = APP / f"{icon_name}.icon"
    target = CATALOG / f"{asset_name}.appiconset"
    target.mkdir(parents=True, exist_ok=True)

    pixels = {round(float(size.split("x")[0]) * int(scale[0])) for _, size, scale in SLOTS}
    for value in sorted(pixels):
        # iOS icons are opaque: the app's corners are masked by the system, and an alpha
        # channel in any slot draws an actool warning.
        image = render(icon_dir, value).convert("RGB")
        image.save(target / f"{asset_name}-{value}.png")
    (target / "Contents.json").write_text(contents(asset_name, pixels))
    print(f"{asset_name}.appiconset: {len(pixels)} PNGs from {icon_name}.icon")


def main() -> None:
    for icon_name, asset_name in [
        ("AppIcon", "AppIcon"),
        ("AppIconGlassDark", "AppIconGlassDark"),
        ("AppIconGlassClear", "AppIconGlassClear"),
        ("AppIconGlassClearDark", "AppIconGlassClearDark"),
        ("AppIconMonochrome", "AppIconMonochrome"),
    ]:
        write_set(icon_name, asset_name)


if __name__ == "__main__":
    main()
