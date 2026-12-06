"""Crop Heika's supplied raster logo; never recreate its symbol or lettering.
Usage: python scripts/prepare-logo.py path/to/original.png
Requires Pillow. Generated PNGs are checked in; not part of the frontend build.
"""
from pathlib import Path
from shutil import copyfile
import sys
from PIL import Image

root = Path(__file__).resolve().parents[1]
source = root / "assets" / "retive-original.png"
source.parent.mkdir(parents=True, exist_ok=True)
if Path(sys.argv[1]).resolve() != source.resolve():
    copyfile(sys.argv[1], source)
image = Image.open(source).convert("RGBA")
assert image.size == (1024, 1024), "Crop coordinates require the supplied 1024px original"
background = (6, 11, 21)
# Remove only the near-uniform navy background, keeping the original art pixels.
image.putdata([
    (r, g, b, 0 if max(abs(r-background[0]), abs(g-background[1]), abs(b-background[2])) <= 12 else a)
    for r, g, b, a in image.getdata()
])
output = root / "public" / "brands"
output.mkdir(parents=True, exist_ok=True)
full = image.crop((98, 364, 925, 656))
mark = image.crop((98, 348, 423, 673))
full.save(output / "retive-full.png", optimize=True)
mark.save(output / "retive-mark.png", optimize=True)
mark.resize((48, 48), Image.Resampling.LANCZOS).save(root / "public" / "favicon.png")
assert full.getbbox() and mark.getbbox()
assert all(not a or b > r for r, g, b, a in mark.getdata()), "Symbol crop must contain blue artwork only, not white lettering"
print(f"Full lockup: {full.size}; symbol: {mark.size}; favicon: 48x48; transparent background; no redrawing.")
