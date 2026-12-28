#!/usr/bin/env python3
"""Refreshes the README screenshots in docs/screenshots from the real screens.

    ./gradlew testDebugUnitTest --tests '*ScreenshotTest*'
    python3 design/update_screenshots.py

The test draws every screen on the JVM (no emulator) into app/build/screenshots; this copies the
ones the README uses. Add a name to USED to publish another. Needs Pillow (pip install pillow).
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "app", "build", "screenshots")
OUT = os.path.join(ROOT, "docs", "screenshots")

USED = [
    "light_home", "light_home_2", "light_home_3", "light_add",
    "light_activity", "light_activity_search",
    "light_reports", "light_reports_2", "light_reports_3", "light_reports_4", "light_income", "light_sheet_category",
    "light_cashflow", "light_cashflow_2", "light_cashflow_3",
    "light_planned", "light_dialog_plan",
    "light_settings", "light_categories", "light_dialog_category",
    "dark_home", "dark_reports", "dark_cashflow_2", "dark_planned",
]


def trim_black_top(im):
    """A bottom sheet is drawn in a full-height window; drop the empty black area above it."""
    px = im.convert("RGB").load()
    y = 0
    while y < im.height and px[im.width // 2, y] == (0, 0, 0):
        y += 1
    return im.crop((0, y, im.width, im.height)) if 0 < y < im.height else im


def main():
    missing = [n for n in USED if not os.path.exists(os.path.join(SRC, n + ".png"))]
    if missing:
        raise SystemExit("Not rendered (run the ScreenshotTest first): " + ", ".join(missing))
    os.makedirs(OUT, exist_ok=True)
    for name in USED:
        im = Image.open(os.path.join(SRC, name + ".png")).convert("RGB")
        if "_sheet_" in name:
            im = trim_black_top(im)
        im.save(os.path.join(OUT, name + ".png"), optimize=True)
    stale = sorted(f for f in os.listdir(OUT) if f.endswith(".png") and f[:-4] not in USED)
    print("wrote %d screenshots to docs/screenshots" % len(USED))
    if stale:
        print("not used by this script (delete if the README no longer shows them): " + ", ".join(stale))


if __name__ == "__main__":
    main()
