"""The art script writes the textures the addon loads, as the game reads them.

    python tools/test_make_glass_art.py
"""

import os
import re
import struct
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import make_glass_art  # noqa: E402

failures = []


def check(label, ok):
    if not ok:
        failures.append(label)


art = make_glass_art.make_all()
for name, (width, height, pixels) in art.items():
    data = make_glass_art.tga_bytes(width, height, pixels)
    header = data[:18]
    check(name + ": true colour TGA", header[2] == 2)
    w, h = struct.unpack("<HH", header[12:16])
    check(name + ": its size", (w, h) == (width, height))
    check(name + ": 32 bits", header[16] == 32)
    check(name + ": top row first, 8 alpha bits", header[17] == 0x28)
    check(name + ": a power of two", w & (w - 1) == 0 and h & (h - 1) == 0)
    check(name + ": whole", len(data) == 18 + w * h * 4)

corner = art["corner_fill"][2]
check("the corner is solid inside", corner[31][31][3] == 255)
check("the corner is clear at its outer point", corner[0][0][3] == 0)
shadow = art["shadow_corner"][2]
check("the shadow fades to nothing outside", shadow[0][0][3] == 0)
check("the shadow is dark inside", shadow[63][63][3] > 240)

# The close gem's X is bold: drawn at CLOSE_MARK of the gem, its solid part
# reaches across more than 40% of the gem and its strokes are thick.
x = art["close_x"][2]
solid = [(c, r) for r in range(64) for c in range(64) if x[r][c][3] >= 128]
across = (max(c for c, _ in solid) - min(c for c, _ in solid) + 1) / 64 * make_glass_art.CLOSE_MARK
check("the close X spans more than 40% of the gem", across > 0.40)
middle = sum(1 for c in range(64) if x[32][c][3] >= 128) / 64 * make_glass_art.CLOSE_MARK
check("the close X is thick where its arms cross", middle > 0.12)
check("the close X stays inside its art", all(x[0][c][3] == 0 and x[63][c][3] == 0 for c in range(64)))

# Every texture the Lua names is one the script writes.
names = set()
for folder in ("UI", "Logic", "Read", "Core"):
    path = os.path.join(ROOT, folder)
    if not os.path.isdir(path):
        continue
    for file in os.listdir(path):
        if file.endswith(".lua"):
            text = open(os.path.join(path, file), encoding="utf-8").read()
            names.update(re.findall(r'(?:MEDIA \.\. |Glass\.Art\([^,]+, )"(\w+)"', text))
for name in sorted(names):
    check("Media/%s.tga is written by the script" % name, name in art)
    check("Media/%s.tga is in the repo" % name, os.path.isfile(os.path.join(ROOT, "Media", name + ".tga")))

if failures:
    for label in failures:
        print("FAIL: " + label)
    sys.exit(1)
print("art: %d textures checked" % len(art))
