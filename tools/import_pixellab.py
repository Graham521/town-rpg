"""Turn a PixelLab character export into a game sprite sheet.

PixelLab exports <Name>/Idle/rotations/<direction>.png (64x64 each).
The game wants one PNG, 8 columns of 64x64 in this order:
south, south-west, west, north-west, north, north-east, east, south-east.

usage: python tools/import_pixellab.py <export folder> <out.png> [--rows N]
--rows 2 repeats the idle row as a second "step" row (paper-doll bodies need 2).
"""
import sys
from pathlib import Path
from PIL import Image

ORDER = ["south", "south-west", "west", "north-west", "north", "north-east", "east", "south-east"]
F = 64


def build(src: Path, out: Path, rows: int = 1) -> None:
    rot = src / "Idle" / "rotations"
    sheet = Image.new("RGBA", (F * 8, F * rows), (0, 0, 0, 0))
    for i, name in enumerate(ORDER):
        im = Image.open(rot / f"{name}.png").convert("RGBA")
        if im.size != (F, F):
            raise SystemExit(f"{rot / name}.png is {im.size}, expected 64x64")
        for r in range(rows):
            sheet.paste(im, (i * F, r * F))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print("wrote", out, sheet.size)


if __name__ == "__main__":
    a = sys.argv[1:]
    rows = 1
    if "--rows" in a:
        k = a.index("--rows")
        rows = int(a[k + 1])
        del a[k:k + 2]
    build(Path(a[0]), Path(a[1]), rows)
