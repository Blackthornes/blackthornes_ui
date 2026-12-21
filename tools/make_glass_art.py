"""Write the addon's own art: the textures the glass look is drawn with.

    python tools/make_glass_art.py          writes every file into Media/

Every texture is made here in code, never copied, and nearly all are white
with a soft alpha edge, so the addon tints them with a Theme color. Files are
uncompressed 32-bit TGA with the first row at the top, which the game reads,
in power-of-two sizes. No outside library is needed: each pixel is sampled
16 times for smooth edges.

What each one is for (see UI/Glass.lua):

- corner_fill: a quarter disc, the rounded corner of a panel's body.
- corner_edge10, corner_edge7: the 1-pixel edge round a corner, for corners
  of 10 and 7 screen pixels (at 4K).
- shadow_corner: the corner of a blurred box, reaching two blur widths out
  from the box edge and two in. Parts of it make the soft shadow under a
  panel and the glow round a gold button, at any blur size.
- bump_v, bump: a soft bump across a strip and a round one, for the glow
  under a thin gold line and its ends.
- disc, ring, gem_shade, gem_shine, gem_light: round gems (close, fold) and
  the switch knob; gem_shine is the light inside a gem's top, gem_light the
  light in its body, over a disc in the rim's color.
- close_x: the bold X on the close gem and on the small buttons that take a
  row away.
- cross: the old, thinner X. Nothing here draws it now, but the five
  addons' glass look reads it by path, so it stays.
- emblem_fill, emblem_ring, emblem_glow: the Blackthornes diamond.
- magnifier, star, star_fill, arrow_up, arrow_right: small marks for the
  search box, Favorites, sorting and the menu.
- lock_open: the old open padlock. Nothing here draws it now unless the
  client lacks mark_lock_open (not restarted since that art came), so it
  stays as it was.
- mark_fold, mark_lock_open: the gem marks (2026-12-21), each over the
  whole gem: the fold gem's bar and the bar's lock gem's open padlock,
  drawn from the same numbers as the five addons' tools/make_gem_marks.py.
- cut_fill, shadow_cut: the new look's cut corners (2026-12-15), a window's
  corner and the soft shadow that follows it.
- grain: a faint speckle that tiles over the glass.
- knob_off, knob_on: the switch's diamond knob, grey and gold.
"""

import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "Media")

SAMPLES = 4  # per side, so 16 samples a pixel

# The close gem's X is drawn this much of the gem's width (UI/Glass.lua and
# the five addons' UI/GlassLook.lua use the same number).
CLOSE_MARK = 0.66


# The gem marks: a grid of 24 squares across the gem, one stroke three
# squares wide (the close X's weight) with round ends. The five addons'
# tools/make_gem_marks.py draws the same marks from these numbers, so the
# gems match everywhere; change both together.
GEM_GRID = 24.0
GEM_HALF = 1.5
# The shackle's legs stand this far either side of the middle: wide enough
# that the hole under a shut shackle stays clear down to a gem 14 pixels
# across.
GEM_LEG = 3.25


def gem_capsule(u, v, ax, ay, bx, by, half=GEM_HALF):
    """Within `half` of the segment a-b: a stroke with round ends."""
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0.0 if length == 0 else max(0.0, min(1.0, ((u - ax) * dx + (v - ay) * dy) / length))
    return math.hypot(u - (ax + t * dx), v - (ay + t * dy)) <= half


def gem_rounded(u, v, x0, y0, x1, y1, r):
    """Inside a box with its corners rounded by r."""
    if not (x0 <= u <= x1 and y0 <= v <= y1):
        return False
    qu = min(max(u, x0 + r), x1 - r)
    qv = min(max(v, y0 + r), y1 - r)
    return math.hypot(u - qu, v - qv) <= r


def mark_fold(u, v):
    """The fold gem's bar, about as wide as the lock's body."""
    return gem_capsule(u, v, 6.75, 12, 17.25, 12)


def mark_lock(shut):
    """One body for both, with a small keyhole cut clear. The shackle is an
    arch on two legs: down into the body when shut; lifted when open, its
    top as far in from the gem's edge as the other marks', its right leg
    ending in a round end three squares over the body."""
    top = 9.0 if shut else 6.5
    left, right = 12 - GEM_LEG, 12 + GEM_LEG

    def cover(u, v):
        if gem_rounded(u, v, 6.5, 12.5, 17.5, 19.75, 1.75):
            if math.hypot(u - 12, v - 15.5) <= 1.15 or gem_rounded(u, v, 11.45, 15.5, 12.55, 17.8, 0.3):
                return False
            return True
        if v <= top and abs(math.hypot(u - 12, v - top) - GEM_LEG) <= GEM_HALF:
            return True
        if abs(u - left) <= GEM_HALF and top <= v <= 13.5:
            return True
        if shut:
            return abs(u - right) <= GEM_HALF and top <= v <= 13.5
        return (abs(u - right) <= GEM_HALF and top <= v <= 8.0) or math.hypot(u - right, v - 8.0) <= GEM_HALF
    return cover


def gem_mark(cover, size=64):
    """A mark over the whole gem, `size` pixels across."""
    scale = GEM_GRID / size
    return render(size, size, lambda x, y: 1.0 if cover(x * scale, y * scale) else 0.0)


def tga_bytes(width, height, pixels):
    """An uncompressed 32-bit TGA, top row first. pixels: rows of (r, g, b, a)."""
    header = bytes([
        0, 0, 2,              # no id, no colour map, true colour
        0, 0, 0, 0, 0,        # colour map spec (unused)
        0, 0, 0, 0,           # x and y origin
        width & 255, width >> 8,
        height & 255, height >> 8,
        32,                   # bits per pixel
        0x28,                 # 8 alpha bits, first row at the top
    ])
    body = bytearray()
    for row in pixels:
        for r, g, b, a in row:
            body += bytes([b, g, r, a])
    return header + bytes(body)


def render(width, height, coverage, color=None):
    """Sample coverage(x, y) -> 0..1 over each pixel (x, y in pixel units).
    color(x, y) -> (r, g, b) 0..1, white when None."""
    rows = []
    for py in range(height):
        row = []
        for px in range(width):
            total = 0.0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    x = px + (sx + 0.5) / SAMPLES
                    y = py + (sy + 0.5) / SAMPLES
                    total += coverage(x, y)
            alpha = max(0.0, min(1.0, total / (SAMPLES * SAMPLES)))
            if color:
                r, g, b = color(px + 0.5, py + 0.5)
            else:
                r = g = b = 1.0
            row.append((round(r * 255), round(g * 255), round(b * 255), round(alpha * 255)))
        rows.append(row)
    return rows


def phi(t):
    """The normal curve's running total: how much of a blurred edge has come."""
    return 0.5 * (1 + math.erf(t / math.sqrt(2)))


# Shadow pieces run from two blur widths outside the box edge (alpha near 0)
# to two inside (near 1).
REACH = 2.0


def shadow_g(u):
    """u from 0 (far outside) to 1 (well inside the box)."""
    return phi(-REACH + u * 2 * REACH)


def stroke_segment(x, y, ax, ay, bx, by, half):
    """1 when (x, y) is within `half` of the segment a-b."""
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0 if length == 0 else max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / length))
    cx, cy = ax + t * dx, ay + t * dy
    return 1.0 if (x - cx) ** 2 + (y - cy) ** 2 <= half * half else 0.0


def inside_polygon(x, y, points):
    inside = False
    j = len(points) - 1
    for i in range(len(points)):
        xi, yi = points[i]
        xj, yj = points[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside


def star_points(cx, cy, outer, inner):
    points = []
    for i in range(10):
        angle = -math.pi / 2 + i * math.pi / 5
        radius = outer if i % 2 == 0 else inner
        points.append((cx + radius * math.cos(angle), cy + radius * math.sin(angle)))
    return points


def make_all():
    art = {}

    # A quarter disc: the corner of the texture's bottom right is the
    # circle's middle, so it draws as a top-left corner.
    def corner_fill(x, y):
        return 1.0 if (32 - x) ** 2 + (32 - y) ** 2 <= 32 * 32 else 0.0
    art["corner_fill"] = (32, 32, render(32, 32, corner_fill))

    # One screen pixel wide when the corner draws `px` pixels across.
    def corner_edge(px):
        width = 32.0 / px

        def cover(x, y):
            d = math.hypot(32 - x, 32 - y)
            return 1.0 if 32 - width <= d <= 32 else 0.0
        return cover
    art["corner_edge10"] = (32, 32, render(32, 32, corner_edge(10)))
    art["corner_edge7"] = (32, 32, render(32, 32, corner_edge(7)))

    # Blurred box pieces. The corner's outside is its top left.
    art["shadow_corner"] = (64, 64, render(
        64, 64, lambda x, y: shadow_g(x / 64) * shadow_g(y / 64)))

    # A soft bump across a strip, and a round one, for glows under thin
    # gold lines (a picked tab, the XP line) and their ends.
    def bump(u):
        return math.exp(-((u - 0.5) * 2 * REACH) ** 2 / 2)
    art["bump_v"] = (8, 64, render(8, 64, lambda x, y: bump(y / 64)))
    art["bump"] = (64, 64, render(64, 64, lambda x, y: bump(x / 64) * bump(y / 64)))

    # Round gems, 64 across. The ring is one screen pixel at 40 pixels.
    art["disc"] = (64, 64, render(64, 64, lambda x, y: 1.0 if math.hypot(x - 32, y - 32) <= 32 else 0.0))
    ring_width = 64 / 40.0
    art["ring"] = (64, 64, render(
        64, 64, lambda x, y: 1.0 if 32 - ring_width <= math.hypot(x - 32, y - 32) <= 32 else 0.0))

    # A disc lit from its upper left, white to half grey, tinted in code.
    def shade(x, y):
        d = math.hypot(x - 0.40 * 64, y - 0.35 * 64) / (0.75 * 64)
        v = 1.0 - 0.5 * min(1.0, d)
        return (v, v, v)
    # The light inside a gem's top: the disc less the disc two pixels lower
    # (at 40 across), as the mockups' inset light.
    drop = 2 * 64 / 40.0
    art["gem_shine"] = (64, 64, render(64, 64, lambda x, y: 1.0 if math.hypot(x - 32, y - 32) <= 32
        and math.hypot(x - 32, y - 32 - drop) > 32 else 0.0))

    # The light in a gem's body, laid over the disc in its rim color: full a
    # little above the middle and gone by 70% of the way to the far corner,
    # as the mockups' round gems (a radial at 50% 35%).
    light_x, light_y = 32.0, 0.35 * 64
    light_reach = 0.7 * math.hypot(32.0, 64 - light_y)
    art["gem_light"] = (64, 64, render(64, 64, lambda x, y: (
        1.0 - min(1.0, math.hypot(x - light_x, y - light_y) / light_reach))
        if math.hypot(x - 32, y - 32) <= 32 else 0.0))

    art["gem_shade"] = (64, 64, render(
        64, 64, lambda x, y: 1.0 if math.hypot(x - 32, y - 32) <= 32 else 0.0, shade))

    art["cross"] = (32, 32, render(32, 32, lambda x, y: max(
        stroke_segment(x, y, 9, 9, 23, 23, 1.6), stroke_segment(x, y, 23, 9, 9, 23, 1.6))))

    # The close gem's X, drawn at CLOSE_MARK of the gem's width: its arms
    # reach 23% of the gem out from the middle (so it spans 46%) and are 12%
    # of the gem thick, with round ends.
    arm = 0.23 / CLOSE_MARK * 64
    half = 0.06 / CLOSE_MARK * 64
    art["close_x"] = (64, 64, render(64, 64, lambda x, y: max(
        stroke_segment(x, y, 32 - arm, 32 - arm, 32 + arm, 32 + arm, half),
        stroke_segment(x, y, 32 + arm, 32 - arm, 32 - arm, 32 + arm, half))))

    # The emblem: a diamond in a 64 square that stands for the bar's 56
    # pixel cell. Its half width is 21 pixels, its ring 2 pixels.
    scale = 64 / 56.0
    half = 21 * scale
    ring = 2 * scale

    def diamond(x, y):
        return abs(x - 32) + abs(y - 32)
    art["emblem_fill"] = (64, 64, render(64, 64, lambda x, y: 1.0 if diamond(x, y) <= half else 0.0))
    art["emblem_ring"] = (64, 64, render(
        64, 64, lambda x, y: 1.0 if half - ring * 1.414 <= diamond(x, y) <= half else 0.0))
    # Its glow is a shadow outside the diamond only, as a page draws one:
    # a 12 pixel blur, measured square to the diamond's edges.
    glow_sigma = 6 * scale

    def emblem_glow(x, y):
        d = diamond(x, y)
        if d <= half:
            return 0.0
        return phi((half - d) / math.sqrt(2) / glow_sigma) * 0.9
    art["emblem_glow"] = (64, 64, render(64, 64, emblem_glow))

    # The emblem's letter: a bold B, 13 pixels tall in the 56 pixel cell,
    # as the mockup's bold 19 pixel letter. Tinted gold in code.
    def bold_b(x, y):
        h = 13 * scale
        top, bottom = 32 - h / 2, 32 + h / 2
        mid = top + h * 0.47
        half = 1.45 * scale
        left = 32 - 4.4 * scale
        hit = stroke_segment(x, y, left, top, left, bottom, half)
        for a, b, reach in ((top, mid, 3.6 * scale), (mid, bottom, 4.2 * scale)):
            radius = (b - a) / 2.0
            cx, cy = left + reach, (a + b) / 2.0
            hit = max(hit, stroke_segment(x, y, left, a, cx, a, half))
            hit = max(hit, stroke_segment(x, y, left, b, cx, b, half))
            for i in range(16):
                a1 = -math.pi / 2 + i * math.pi / 16
                a2 = a1 + math.pi / 16
                hit = max(hit, stroke_segment(
                    x, y, cx + radius * math.cos(a1), cy + radius * math.sin(a1),
                    cx + radius * math.cos(a2), cy + radius * math.sin(a2), half))
        return hit
    art["emblem_b"] = (64, 64, render(64, 64, bold_b))

    # Coins for money in words, as the mockups draw them: a disc lit from
    # its upper left, 72% of the line's height, in the middle of the square
    # the game gives an inline picture.
    def coin(hi, mid, lo):
        size, d = 32, 32 * 0.72
        r = d / 2.0
        cx = cy = size / 2.0
        lx, ly = cx - r + 0.35 * d, cy - r + 0.35 * d
        reach = math.hypot(0.65 * d, 0.65 * d)

        def cover(x, y):
            return 1.0 if math.hypot(x - cx, y - cy) <= r else 0.0

        def color(x, y):
            t = min(1.0, math.hypot(x - lx, y - ly) / reach)
            if t <= 0.6:
                a, b, u = hi, mid, t / 0.6
            else:
                a, b, u = mid, lo, (t - 0.6) / 0.4
            return tuple((a[i] + (b[i] - a[i]) * u) / 255.0 for i in range(3))
        return (size, size, render(size, size, cover, color))
    art["coin_gold"] = coin((255, 244, 184), (224, 173, 34), (138, 101, 8))
    art["coin_silver"] = coin((255, 255, 255), (195, 199, 204), (109, 114, 119))
    art["coin_copper"] = coin((255, 214, 171), (207, 112, 52), (122, 58, 18))

    # The addon list's icon: the diamond, dark inside, gold ring, gold B.
    def b_mark(x, y):
        hit = stroke_segment(x, y, 27, 21, 27, 43, 1.9)
        for top, bottom in ((21, 32), (32, 43)):
            mid = (top + bottom) / 2.0
            radius = (bottom - top) / 2.0
            hit = max(hit, stroke_segment(x, y, 27, top, 33, top, 1.9))
            hit = max(hit, stroke_segment(x, y, 27, bottom, 33, bottom, 1.9))
            for i in range(12):
                a1 = -math.pi / 2 + i * math.pi / 12
                a2 = a1 + math.pi / 12
                hit = max(hit, stroke_segment(
                    x, y, 33 + radius * math.cos(a1), mid + radius * math.sin(a1),
                    33 + radius * math.cos(a2), mid + radius * math.sin(a2), 1.9))
        return hit

    def icon_cover(x, y):
        return 1.0 if diamond(x, y) <= 30 else 0.0

    def icon_color(x, y):
        gold = (1.0, 0.886, 0.627)
        if b_mark(x, y) or 27 <= diamond(x, y) <= 30:
            return gold
        return (0.07, 0.08, 0.10)
    art["emblem"] = (64, 64, render(64, 64, icon_cover, icon_color))

    # A magnifying glass: a ring and a short handle down to the right, both
    # at the gem marks' stroke, 3 squares of 24 (4 pixels of 32).
    def magnifier(x, y):
        d = math.hypot(x - 13, y - 13)
        ring_hit = 1.0 if 6 <= d <= 10 else 0.0
        return max(ring_hit, stroke_segment(x, y, 20, 20, 26.5, 26.5, 2))
    art["magnifier"] = (32, 32, render(32, 32, magnifier))

    points = star_points(16, 17, 14, 5.8)

    def star_outline(x, y):
        hit = 0.0
        for i in range(len(points)):
            a, b = points[i], points[(i + 1) % len(points)]
            hit = max(hit, stroke_segment(x, y, a[0], a[1], b[0], b[1], 1.3))
        return hit
    art["star"] = (32, 32, render(32, 32, star_outline))
    art["star_fill"] = (32, 32, render(32, 32, lambda x, y: 1.0 if inside_polygon(x, y, points) else 0.0))

    up = [(8, 3), (14, 13), (2, 13)]
    art["arrow_up"] = (16, 16, render(16, 16, lambda x, y: 1.0 if inside_polygon(x, y, up) else 0.0))

    # The mark on a menu row that opens another list: the five addons' right
    # chevron (ChevronRight in their tools/make_gem_marks.py), larger in its
    # square: the menu's square is smaller than a drop-down's, and this way
    # the two marks are about as big and as thick on the screen.
    def chevron_right(x, y):
        u, v = 12 + (x - 16) * 0.6, 12 + (y - 16) * 0.6
        return max(stroke_segment(u, v, 9, 6, 15, 12, 1.5), stroke_segment(u, v, 15, 12, 9, 18, 1.5))
    art["arrow_right"] = (32, 32, render(32, 32, chevron_right))

    # An open padlock: a body with a keyhole, its shackle lifted and swung
    # to the left.
    def lock_open(x, y):
        # the body, its corners rounded
        bx0, bx1, by0, by1, rc = 6.0, 26.0, 15.0, 30.0, 2.5
        qx = min(max(x, bx0 + rc), bx1 - rc)
        qy = min(max(y, by0 + rc), by1 - rc)
        if bx0 <= x <= bx1 and by0 <= y <= by1 and math.hypot(x - qx, y - qy) <= rc:
            # the keyhole
            if math.hypot(x - 16, y - 20.5) <= 2.2 or (15.0 <= x <= 17.0 and 20.5 <= y <= 25.5):
                return 0.0
            return 1.0
        # the shackle: an arch, its right leg down into the body, its left
        # leg short, out to the side
        half, cx, cy, r = 1.6, 10.0, 9.0, 5.5
        if y <= cy and abs(math.hypot(x - cx, y - cy) - r) <= half:
            return 1.0
        if stroke_segment(x, y, cx - r, cy, cx - r, 11.5, half):
            return 1.0
        if stroke_segment(x, y, cx + r, cy, cx + r, 15.5, half):
            return 1.0
        return 0.0
    art["lock_open"] = (32, 32, render(32, 32, lock_open))

    # The gem marks (2026-12-21): new files, so a client or a sister that
    # reads lock_open still finds the old padlock there.
    art["mark_fold"] = (64, 64, gem_mark(mark_fold))
    art["mark_lock_open"] = (64, 64, gem_mark(mark_lock(False)))

    # Full at the left, gone at the right, in a straight line: the bar's
    # fading end, tinted top to bottom in code.
    art["fade_right"] = (64, 4, render(64, 4, lambda x, y: 1.0 - x / 64.0))

    # The new look (2026-12-15). A cut corner: the square with its top left
    # half cut off on the slant, drawn as a window's top left corner and
    # flipped for the rest (the B emblem's slant).
    art["cut_fill"] = (32, 32, render(32, 32, lambda x, y: 1.0 if x + y >= 32 else 0.0))

    # The soft shadow round a cut corner: a blurred box whose corner is cut
    # CUT_SHADOW blur widths in along each side, laid out as shadow_corner
    # (the box edge at the middle, two blur widths out and two in).
    art["shadow_cut"] = (64, 64, shadow_cut_corner())

    # A faint grain that tiles, so flat glass doesn't read as flat paint:
    # specks of light and dark at a few percent, kept apart from the frame
    # so it is drawn one texel to a screen pixel, never stretched.
    art["grain"] = (128, 128, grain(128))

    # The XP line's quests ready to hand in: thin stripes leaning right, a
    # light one three pixels wide in every eight across them (the mockup's
    # 135 degree stripes), drawn one texel to a screen pixel. Eleven to the
    # tile, so the tile meets itself without a seam.
    period = 128.0 / 11

    def stripes(x, y):
        return 1.0 if (x + y) % period >= period * 5 / 8 else 0.0
    art["stripes"] = (128, 128, render(128, 128, stripes))

    # The switch's knob: the B emblem's diamond, lit from the top, in a thin
    # dark edge with a soft shadow under it. Off it is warm grey, on gold.
    art["knob_off"] = (64, 64, knob((0xC9, 0xC3, 0xB8), (0x8A, 0x85, 0x7C), (0x4E, 0x4A, 0x44)))
    art["knob_on"] = (64, 64, knob((0xFF, 0xF3, 0xCC), (0xE6, 0xBC, 0x5C), (0x8C, 0x6A, 0x2A)))

    return art


# The shadow's cut, in blur widths along each side (the mockups' shadow: a
# 40 pixel cut under a 26 pixel blur).
CUT_SHADOW = 40 / 26.0


def shadow_cut_corner():
    """The corner of a blurred box cut on the slant. Each pixel adds up the
    blur over the box: a grid of points weighted by the normal curve."""
    size, per = 64, 16.0  # 16 pixels to a blur width
    steps = [(-4 + i * 0.25) for i in range(33)]
    weights = [math.exp(-s * s / 2) for s in steps]
    total = sum(weights) ** 2
    cut = CUT_SHADOW
    rows = []
    for py in range(size):
        row = []
        for px in range(size):
            # The point in blur widths from the box corner (plus is inside).
            x = (px + 0.5) / per - REACH
            y = (py + 0.5) / per - REACH
            hit = 0.0
            for i, sx in enumerate(steps):
                bx = x + sx
                if bx < 0:
                    continue
                for j, sy in enumerate(steps):
                    by = y + sy
                    if by >= 0 and bx + by >= cut:
                        hit += weights[i] * weights[j]
            row.append((255, 255, 255, round(min(1.0, hit / total) * 255)))
        rows.append(row)
    return rows


def grain(size):
    """Specks of white and black, a few percent strong, from a fixed seed so
    the file only changes when the look does."""
    import random
    rand = random.Random(1215)
    rows = []
    for _ in range(size):
        row = []
        for _ in range(size):
            v = rand.random()
            if v < 0.5:
                row.append((255, 255, 255, round(rand.random() * 0.018 * 255)))
            else:
                row.append((0, 0, 0, round(rand.random() * 0.03 * 255)))
        rows.append(row)
    return rows


def knob(top, mid, bottom):
    """A diamond 31 pixels from tip to tip in a 40 pixel square (the 22
    pixel square of the mockups, turned), light at the top tip, dark at the
    bottom, in a 2 pixel dark edge, over a soft shadow 3 pixels down."""
    size = 64
    k = size / 40.0
    half = 22 * math.sqrt(2) / 2 * k          # middle to a tip
    edge = 2 * math.sqrt(2) * k               # the dark edge, tip to tip
    c = size / 2.0

    def dist(x, y, dy=0.0):
        return abs(x - c) + abs(y - c - dy)

    def cover(x, y):
        inside = dist(x, y) <= half + edge
        if inside:
            return 1.0
        # the shadow under it, soft
        d = dist(x, y, 3 * k) - (half + edge)
        return max(0.0, 0.6 * (1 - d / (4 * k))) if d < 4 * k else 0.0

    def color(x, y):
        d = dist(x, y)
        if d > half + edge:
            return (0.0, 0.0, 0.0)
        if d > half:
            return (0.0, 0.0, 0.0)
        t = max(0.0, min(1.0, (y - (c - half)) / (2 * half)))
        if t <= 0.45:
            a, b, u = top, mid, t / 0.45
        else:
            a, b, u = mid, bottom, (t - 0.45) / 0.55
        return tuple((a[i] + (b[i] - a[i]) * u) / 255.0 for i in range(3))

    rows = render(size, size, cover, color)
    # The dark edge is 60% black, not solid, as the mockups draw it.
    for y, row in enumerate(rows):
        for x, (r, g, b, a) in enumerate(row):
            d = dist(x + 0.5, y + 0.5)
            if half < d <= half + edge:
                row[x] = (0, 0, 0, round(a * 0.6))
    return rows


def main(argv):
    os.makedirs(MEDIA, exist_ok=True)
    art = make_all()
    for name, (width, height, pixels) in sorted(art.items()):
        with open(os.path.join(MEDIA, name + ".tga"), "wb") as handle:
            handle.write(tga_bytes(width, height, pixels))
    print("wrote %d textures to Media/" % len(art))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
