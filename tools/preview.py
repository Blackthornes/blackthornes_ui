"""Draw the addon's screens as the fake game lays them out, at 4K, to put
beside the mockups.

    python tools/preview.py                 every scene into .preview/
    python tools/preview.py bar ah-buy      only these scenes
    python tools/preview.py --mockups DIR   also write side-by-side pictures
                                            with the mockups in DIR

The addon is loaded in the fake game (tools/testenv.lua) and each scene in
tools/preview_scenes.lua opens a screen with made-up numbers. Every visible
texture and font string is then drawn in the game's order (strata, frame
level, draw layer), with the textures from Media/. Words are drawn in
Carlito, which stands in for the game's font, and are measured the same way
while the frames are laid out, so text that grows pushes things along as it
would in game.

This is not the game: it cannot show the game's own font or its texture
filtering. It shows layout, sizes, colors, edges and shadows closely enough
to catch most misses before the owner's screenshot.
"""

import math
import os
import re
import sys

import numpy as np
from lupa import lua51 as luamod
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, ".preview")

FONT_FILES = [
    "/usr/share/fonts/truetype/crosextra/Carlito-Regular.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
]
# Chinese words: the first of these found.
CJK_FONTS = [
    "/usr/share/fonts/truetype/wqy/wqy-microhei.ttc",
    "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
]

STRATA = ["BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN",
          "FULLSCREEN_DIALOG", "TOOLTIP"]
LAYERS = ["BACKGROUND", "BORDER", "ARTWORK", "OVERLAY", "HIGHLIGHT"]

COIN_COLORS = {
    "Gold": ((255, 244, 184), (224, 173, 34), (138, 101, 8)),
    "Silver": ((255, 255, 255), (195, 199, 204), (109, 114, 119)),
    "Copper": ((255, 214, 171), (207, 112, 52), (122, 58, 18)),
}

_fonts = {}


def font(px):
    px = max(6, int(round(px)))
    if px not in _fonts:
        for path in FONT_FILES:
            if os.path.isfile(path):
                _fonts[px] = ImageFont.truetype(path, px)
                break
    return _fonts[px]


_cjk = {}


def cjk_font(px):
    px = max(6, int(round(px)))
    if px not in _cjk:
        path = next((p for p in CJK_FONTS if os.path.isfile(p)), None)
        _cjk[px] = ImageFont.truetype(path, px) if path else font(px)
    return _cjk[px]


TOKEN = re.compile(r"\|c([0-9a-fA-F]{8})|\|r|\|T([^|]*)\|t|\|\||([^|]+|\|)")


def parse(text, base):
    """Pieces of a game string: (kind, value, color)."""
    pieces = []
    color = base
    for m in TOKEN.finditer(text or ""):
        if m.group(1):
            hexa = m.group(1)
            color = (int(hexa[2:4], 16), int(hexa[4:6], 16), int(hexa[6:8], 16), base[3])
        elif m.group(0) == "|r":
            color = base
        elif m.group(2) is not None:
            pieces.append(("icon", m.group(2), color))
        else:
            pieces.append(("text", m.group(0) if m.group(3) is None else m.group(3), color))
    return pieces


def is_cjk(ch):
    return ord(ch) >= 0x2E80


def ours(value):
    """An inline picture from our own Media folder: drawn as it is."""
    return "Blackthornes_UI" in str(value)


# Pixels per unit, set when the preview starts: an inline picture's own
# size and offset are in units.
K = 1.0


def icon_spec(value, px):
    """One of our inline pictures: its side and its offset right, in
    pixels. A height of 0 means as tall as the line."""
    bits = str(value).split(":")
    def num(i):
        try:
            return float(bits[i]) if len(bits) > i and bits[i] else 0.0
        except ValueError:
            return 0.0
    side = num(1) * K if num(1) > 0 else px
    return side, num(3) * K


def piece_width(kind, value, px):
    if kind == "icon":
        if ours(value):
            side, shift = icon_spec(value, px)
            return side + shift
        return px * 0.72 + px * 0.27
    width = 0.0
    for ch in value:
        f = cjk_font(px) if is_cjk(ch) else font(px)
        width += f.getlength(ch)
    return width


def wrap_pieces(pieces, px, width):
    """Pieces cut into lines no wider than `width`, a word at a time, as the
    game wraps a font string that has a width. One line when it fits."""
    words = []          # each word: a list of pieces, then the space after it
    word = []
    for kind, value, color in pieces:
        if kind != "text":
            word.append((kind, value, color))
            continue
        for i, part in enumerate(re.split(r"( )", value)):
            if part == " ":
                words.append((word, True))
                word = []
            elif part:
                word.append(("text", part, color))
    if word:
        words.append((word, False))
    space = piece_width("text", " ", px)
    lines, line, used = [], [], 0.0
    for word, _ in words:
        w = sum(piece_width(k, v, px) for k, v, _ in word)
        if line and used + space + w > width + 0.5:
            lines.append(line)
            line, used = list(word), w
        else:
            if line:
                line.append(("text", " ", word[0][2] if word else (255, 255, 255, 1)))
                used += space
            line.extend(word)
            used += w
    if line:
        lines.append(line)
    return lines or [pieces]


class Preview:
    def __init__(self):
        self.lua = luamod.LuaRuntime(unpack_returned_tuples=True)
        root = ROOT.replace("\\", "/")
        self.lua.execute("lfs_cwd = [[%s]]" % root)
        self.env = self.lua.execute("return dofile(lfs_cwd .. '/tools/testenv.lua')")
        self.k = self.env.PHYSICAL_H / self.env.SCREEN_H   # pixels per unit
        global K
        K = self.k
        # The UI scale this screen size means (768 units tall at scale 1),
        # so Glass.Pixel is one pixel of the picture and tiled art (grain,
        # stripes) lands one texel to a pixel, as in game.
        self.env.defaultUiScale = 768 / self.env.SCREEN_H
        k = self.k

        def measure(text, size):
            px = (size or 12) * k
            total = 0.0
            for kind, value, _ in parse(text if isinstance(text, str) else str(text), (255, 255, 255, 1)):
                total += piece_width(kind, value, px)
            return total / k

        self.env.TextWidth = measure
        # The auction house scenes live in their own file, added to the rest.
        self.scenes = self.lua.execute(
            "local scenes = dofile(lfs_cwd .. '/tools/preview_scenes.lua') "
            "local extra = io.open(lfs_cwd .. '/tools/preview_scenes_ah.lua') "
            "if extra then extra:close() "
            "for k, v in pairs(dofile(lfs_cwd .. '/tools/preview_scenes_ah.lua')) do scenes[k] = v end end "
            "return scenes")
        self.textures = {}

    # ------------------------------------------------------------------ draw

    def texture(self, path):
        name = str(path).replace("\\", "/").split("/")[-1]
        if name not in self.textures:
            file = os.path.join(ROOT, "Media", name + ".tga")
            self.textures[name] = Image.open(file).convert("RGBA") if os.path.isfile(file) else None
        return self.textures[name]

    def collect(self):
        """Every visible region, with what it needs to be drawn, in order."""
        items = []
        objects = self.env.objects
        order = 0
        for i in range(1, len(objects) + 1):
            o = objects[i]
            if o is None or o._kind not in ("Texture", "FontString", "EditBox", "Line"):
                continue
            if not o.IsVisible(o):
                continue
            if o._kind == "Line":
                ends = self.line_ends(o)
                if ends is None or o._color is None:
                    continue
                alpha = o.GetEffectiveAlpha(o)
                parent = o._parent
                strata = parent.GetFrameStrata(parent)
                order += 1
                items.append({
                    "o": o, "ends": ends, "alpha": alpha, "clip": None,
                    "key": (STRATA.index(strata) if strata in STRATA else 2, parent._level or 0,
                            LAYERS.index(o._layer) if o._layer in LAYERS else 2, o._sublevel or 0, i),
                })
                continue
            if o._kind == "EditBox" and not o._text:
                continue
            parent = o if o._kind == "EditBox" else o._parent
            if parent is None:
                continue
            rect = self.env.Rect(o)
            if rect is None:
                continue
            left, bottom, width, height = rect
            if width is None or height is None or width <= 0 or height <= 0:
                if o._kind != "FontString":
                    continue
            alpha = o.GetEffectiveAlpha(o)
            if alpha <= 0:
                continue
            strata = parent.GetFrameStrata(parent)
            clip = None
            p = parent
            while p is not None:
                if p._clips:
                    r = self.env.Rect(p)
                    if r:
                        clip = r if clip is None else intersect(clip, r)
                p = p._parent
            order += 1
            items.append({
                "o": o, "rect": (left, bottom, width or 0, height or 0), "alpha": alpha,
                "key": (STRATA.index(strata) if strata in STRATA else 2, parent._level or 0,
                        (9 if o._kind == "EditBox" else (LAYERS.index(o._layer) if o._layer in LAYERS else 2)),
                        o._sublevel or 0, i),
                "clip": clip,
            })
        items.sort(key=lambda item: item["key"])
        return items

    POINTS = {"TOPLEFT": (0, 1), "TOP": (0.5, 1), "TOPRIGHT": (1, 1), "LEFT": (0, 0.5),
              "CENTER": (0.5, 0.5), "RIGHT": (1, 0.5), "BOTTOMLEFT": (0, 0), "BOTTOM": (0.5, 0),
              "BOTTOMRIGHT": (1, 0)}

    def line_ends(self, o):
        """A line's two ends in screen pixels, or None."""
        ends = []
        for spec in (o._lineStart, o._lineEnd):
            if spec is None:
                return None
            point, rel, x, y = spec[1], spec[2], spec[3] or 0, spec[4] or 0
            rel = rel if rel is not None else o._parent
            rect = self.env.Rect(rel)
            if rect is None or rect[0] is None:
                return None
            left, bottom, width, height = rect
            fx, fy = self.POINTS.get(point, (0, 0))
            ux, uy = left + width * fx + x, bottom + height * fy + y
            ends.append((ux * self.k, (self.env.SCREEN_H - uy) * self.k))
        return ends

    def draw_line(self, canvas, item):
        """A line as the client draws one: a rectangle along it, its
        thickness across, in its color (added to what is under it when its
        blend mode is ADD)."""
        o = item["o"]
        (ax, ay), (bx, by) = item["ends"]
        half = (o._thickness or 1) * self.k / 2
        x0, x1 = int(math.floor(min(ax, bx) - half - 1)), int(math.ceil(max(ax, bx) + half + 1))
        y0, y1 = int(math.floor(min(ay, by) - half - 1)), int(math.ceil(max(ay, by) + half + 1))
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, canvas.shape[1]), min(y1, canvas.shape[0])
        if x1 <= x0 or y1 <= y0:
            return
        length = math.hypot(bx - ax, by - ay)
        if length < 1e-6:
            return
        dx, dy = (bx - ax) / length, (by - ay) / length
        ys, xs = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        px, py = xs + 0.5 - ax, ys + 0.5 - ay
        u = px * dx + py * dy
        v = np.abs(-px * dy + py * dx)
        cover = (np.clip(half - v + 0.5, 0, 1) * np.clip(u + 0.5, 0, 1)
                 * np.clip(length - u + 0.5, 0, 1))
        c = o._color
        a = cover * c[4] * item["alpha"]
        dst = canvas[y0:y1, x0:x1]
        color = np.array([c[1], c[2], c[3]], dtype=np.float32)
        if o._blend == "ADD":
            dst[..., :3] = np.clip(dst[..., :3] + color * a[..., None], 0, 1)
        else:
            dst[..., :3] = color * a[..., None] + dst[..., :3] * (1 - a[..., None])

    def px_rect(self, rect):
        k, H = self.k, self.env.SCREEN_H
        left, bottom, width, height = rect
        x0 = left * k
        y0 = (H - (bottom + height)) * k
        return x0, y0, x0 + width * k, y0 + height * k

    def draw(self, canvas, items):
        for item in items:
            o = item["o"]
            if o._kind == "Line":
                self.draw_line(canvas, item)
                continue
            box = self.px_rect(item["rect"])
            if o._kind == "Texture":
                self.draw_texture(canvas, o, box, item["alpha"], item["clip"])
            elif o._kind == "EditBox":
                ins = o._insets
                k = self.k
                if ins:
                    box = (box[0] + ins[1] * k, box[1], box[2] - ins[2] * k, box[3])
                o._justifyH = o._justifyH or "LEFT"
                self.draw_text(canvas, o, box, item["alpha"], item["clip"])
            else:
                self.draw_text(canvas, o, box, item["alpha"], item["clip"])

    def clip_box(self, box, clip):
        if not clip:
            return box
        c = self.px_rect(clip)
        return (max(box[0], c[0]), max(box[1], c[1]), min(box[2], c[2]), min(box[3], c[3]))

    def draw_texture(self, canvas, o, box, alpha, clip):
        x0, y0 = int(round(box[0])), int(round(box[1]))
        x1, y1 = int(round(box[2])), int(round(box[3]))
        if x1 <= x0:
            x1 = x0 + 1 if box[2] - box[0] > 0.3 else x0
        if y1 <= y0:
            y1 = y0 + 1 if box[3] - box[1] > 0.3 else y0
        w, h = x1 - x0, y1 - y0
        if w <= 0 or h <= 0:
            return
        if o._texture is not None:
            img = self.texture(o._texture)
            if img is None:
                arr = np.zeros((h, w, 4), dtype=np.float32)
                arr[..., :3] = 0.35
                arr[..., 3] = 1
            else:
                tc = o._texCoord
                coords = [tc[i] for i in range(1, 5)] if tc else [0, 1, 0, 1]
                l, r, t, b = coords
                src = img
                wrap = o._wrap
                if wrap and wrap[1] == "REPEAT" and l < r and t < b and (l < 0 or t < 0 or r > 1 or b > 1):
                    # A repeating texture (the grain): laid side by side as
                    # many times as its coordinates run, from wherever they
                    # start.
                    sw, sh = src.size
                    x0t, y0t = int(math.floor(l)), int(math.floor(t))
                    tiled = np.tile(np.asarray(src), (int(math.ceil(b)) - y0t, int(math.ceil(r)) - x0t, 1))
                    cx, cy = int(round((l - x0t) * sw)), int(round((t - y0t) * sh))
                    tiled = tiled[cy:max(cy + 1, int(round((b - y0t) * sh))), cx:max(cx + 1, int(round((r - x0t) * sw)))]
                    src = Image.fromarray(tiled).resize((w, h), Image.NEAREST)
                    l, r, t, b = 0, 1, 0, 1
                if l > r:
                    src = src.transpose(Image.FLIP_LEFT_RIGHT)
                    l, r = 1 - l, 1 - r
                if t > b:
                    src = src.transpose(Image.FLIP_TOP_BOTTOM)
                    t, b = 1 - t, 1 - b
                sw, sh = src.size
                # A coordinate range of no width (0.5 to 0.5, or 1 to 1)
                # stretches one row or column of texels, kept inside the image.
                cl = min(int(round(l * sw)), sw - 1)
                ct = min(int(round(t * sh)), sh - 1)
                src = src.crop((cl, ct, max(cl + 1, int(round(r * sw))), max(ct + 1, int(round(b * sh)))))
                src = src.resize((w, h), Image.BILINEAR)
                arr = np.asarray(src).astype(np.float32) / 255.0
            vc = o._vertex
            if vc:
                arr[..., 0] *= vc[1]
                arr[..., 1] *= vc[2]
                arr[..., 2] *= vc[3]
                arr[..., 3] *= vc[4]
        elif o._color is not None:
            c = o._color
            arr = np.zeros((h, w, 4), dtype=np.float32)
            arr[..., 0], arr[..., 1], arr[..., 2], arr[..., 3] = c[1], c[2], c[3], c[4]
        else:
            return
        g = o._gradient
        if g:
            orientation, low, high = g[1], g[2], g[3]
            low = np.array([low[1], low[2], low[3], low[4]], dtype=np.float32)
            high = np.array([high[1], high[2], high[3], high[4]], dtype=np.float32)
            if orientation == "VERTICAL":
                t = np.linspace(1, 0, h, dtype=np.float32)[:, None, None]
                grad = low + (high - low) * t
                grad = np.broadcast_to(grad, (h, w, 4))
            else:
                t = np.linspace(0, 1, w, dtype=np.float32)[None, :, None]
                grad = low + (high - low) * t
                grad = np.broadcast_to(grad, (h, w, 4))
            arr = arr * grad
        offsets = o._vertexOffsets
        if offsets:
            # Corners moved (1 top left, 2 bottom left, 3 top right, 4 bottom
            # right): only the inside of the bent shape is drawn.
            arr = np.array(arr)
            k, ss = self.k, 4
            def corner(index, cx, cy):
                off = offsets[index]
                if off is None:
                    return (cx * ss, cy * ss)
                return ((cx + off[1] * k) * ss, (cy - off[2] * k) * ss)
            mask = Image.new("L", (w * ss, h * ss), 0)
            ImageDraw.Draw(mask).polygon(
                [corner(1, 0, 0), corner(3, w, 0), corner(4, w, h), corner(2, 0, h)], fill=255)
            mask = mask.resize((w, h), Image.BOX)
            arr[..., 3] *= np.asarray(mask).astype(np.float32) / 255.0
        arr[..., 3] *= alpha
        self.paste(canvas, arr, x0, y0, clip)

    def paste(self, canvas, arr, x0, y0, clip):
        h, w = arr.shape[:2]
        cx0, cy0, cx1, cy1 = 0, 0, canvas.shape[1], canvas.shape[0]
        if clip:
            c = self.px_rect(clip)
            cx0, cy0 = max(cx0, int(round(c[0]))), max(cy0, int(round(c[1])))
            cx1, cy1 = min(cx1, int(round(c[2]))), min(cy1, int(round(c[3])))
        ax0, ay0 = max(x0, cx0), max(y0, cy0)
        ax1, ay1 = min(x0 + w, cx1), min(y0 + h, cy1)
        if ax1 <= ax0 or ay1 <= ay0:
            return
        part = arr[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0]
        dst = canvas[ay0:ay1, ax0:ax1]
        a = np.clip(part[..., 3:4], 0, 1)
        dst[..., :3] = part[..., :3] * a + dst[..., :3] * (1 - a)

    def draw_text(self, canvas, o, box, alpha, clip, pieces=None):
        size = (o._fontSize or 12) * self.k
        if pieces is None:
            text = o._text
            if not text:
                return
            tc = o._textColor
            base = (int(tc[1] * 255), int(tc[2] * 255), int(tc[3] * 255), tc[4]) if tc else (255, 255, 255, 1)
            pieces = parse(str(text), base)
            # Words wrap at the font string's width, as in game.
            width = o._width
            if width and width > 0 and o._wordWrap is not False:
                lines = wrap_pieces(pieces, size, width * self.k)
                if len(lines) > 1:
                    x0, y0, x1, y1 = box
                    step = (y1 - y0) / len(lines)
                    for i, line in enumerate(lines):
                        self.draw_text(canvas, o, (x0, y0 + i * step, x1, y0 + (i + 1) * step),
                                       alpha, clip, line)
                    return
        total = sum(piece_width(kind, value, size) for kind, value, _ in pieces)
        x0, y0, x1, y1 = box
        justify = o._justifyH or "CENTER"
        if justify == "LEFT":
            x = x0
        elif justify == "RIGHT":
            x = x1 - total
        else:
            x = (x0 + x1) / 2 - total / 2
        f = font(size)
        ascent, descent = f.getmetrics()
        y = (y0 + y1) / 2 - (ascent + descent) / 2 + descent * 0.25
        pad = int(size)
        lx0, ly0 = int(math.floor(x)) - pad, int(math.floor(y)) - pad
        lw, lh = int(total) + 3 * pad, int(ascent + descent) + 3 * pad
        layer = Image.new("RGBA", (max(1, lw), max(1, lh)), (0, 0, 0, 0))
        draw = ImageDraw.Draw(layer)
        cx = x - lx0
        cy = y - ly0
        for kind, value, color in pieces:
            if kind == "icon" and ours(value):
                bits = str(value).split(":")
                img = self.texture(bits[0])
                side_px, shift = icon_spec(value, size)
                side = max(1, int(round(side_px)))
                if img is not None:
                    pic = img.resize((side, side), Image.BILINEAR)
                    top = int(round(cy + (ascent + descent) / 2 - side / 2 - descent * 0.25))
                    layer.alpha_composite(pic, (int(round(cx + shift)), max(0, top)))
                cx += piece_width(kind, value, size)
                continue
            if kind == "icon":
                d = size * 0.72
                coin = next((c for c in COIN_COLORS if c + "Icon" in value), None)
                left = cx + size * 0.08
                top = cy + ascent - d * 0.95
                if coin:
                    hi, mid, lo = COIN_COLORS[coin]
                    draw.ellipse((left, top, left + d, top + d), fill=mid + (255,))
                    draw.ellipse((left + d * 0.18, top + d * 0.15, left + d * 0.55, top + d * 0.5), fill=hi + (200,))
                else:
                    draw.rectangle((left, top, left + d, top + d), fill=(90, 90, 90, 255))
                cx += piece_width(kind, value, size)
                continue
            for ch in value:
                f2 = cjk_font(size) if is_cjk(ch) else f
                a = int(255 * (color[3] if len(color) > 3 else 1))
                draw.text((cx, cy), ch, font=f2, fill=(color[0], color[1], color[2], a))
                cx += f2.getlength(ch)
        shadow = o._shadow
        if shadow:
            # The words' shadow: the same letters in the shadow color, moved
            # by the offset and softened a little, under the words.
            sc = o._shadowColor
            scol = (int(sc[1] * 255), int(sc[2] * 255), int(sc[3] * 255)) if sc else (0, 0, 0)
            sa = float(sc[4]) if sc and sc[4] is not None else 1.0
            dx = int(round(float(shadow[1] or 0) * self.k))
            dy = int(round(-float(shadow[2] or 0) * self.k))
            mask = np.asarray(layer)[..., 3].astype(np.float32) * sa
            shade = Image.new("RGBA", layer.size, scol + (0,))
            shade.putalpha(Image.fromarray(mask.astype(np.uint8)))
            moved = Image.new("RGBA", layer.size, (0, 0, 0, 0))
            moved.paste(shade, (dx, dy))
            moved = moved.filter(ImageFilter.GaussianBlur(0.6))
            moved.alpha_composite(layer)
            layer = moved
        arr = np.asarray(layer).astype(np.float32) / 255.0
        arr[..., 3] *= alpha
        self.paste(canvas, arr, lx0, ly0, clip)

    # ------------------------------------------------------------- scenes

    def run(self, name, background):
        scene = self.scenes[name]
        info = scene["build"](self.env)
        self.env.Layout()
        items = self.collect()
        base = Image.open(background).convert("RGB") if background else Image.new("RGB", (3840, 2160), (70, 80, 90))
        canvas = np.asarray(base).astype(np.float32) / 255.0
        canvas = canvas.copy()
        self.draw(canvas, items)
        out = Image.fromarray((np.clip(canvas, 0, 1) * 255).astype(np.uint8))
        crop = scene["crop"]
        crop = tuple(crop[i] for i in range(1, 5)) if crop else None
        return out, crop, info


def intersect(a, b):
    l = max(a[0], b[0])
    btm = max(a[1], b[1])
    r = min(a[0] + a[2], b[0] + b[2])
    t = min(a[1] + a[3], b[1] + b[3])
    return (l, btm, max(0, r - l), max(0, t - btm))


def clean_background(path, boxes):
    """The mockup with its own panels taken out: each box filled from its
    surroundings and blurred, so ours can be drawn where they were."""
    img = Image.open(path).convert("RGB")
    blurred = img.filter(ImageFilter.GaussianBlur(60))
    for box in boxes:
        x0, y0, x1, y1 = box
        margin = 120
        around = img.crop((max(0, x0 - margin), max(0, y0 - margin), min(img.width, x1 + margin), min(img.height, y1 + margin)))
        fill = around.resize((1, 1), Image.BOX).getpixel((0, 0))
        patch = Image.new("RGB", (x1 - x0, y1 - y0), fill)
        img.paste(patch, (x0, y0))
    img = Image.blend(img, img.filter(ImageFilter.GaussianBlur(40)), 0.6)
    return img


def true_background(path, top_rows):
    """A mockup that shows only the world (and the old opaque bar): the very
    picture the glass mockups were drawn over. The top rows, under the old
    bar, are filled by mirroring the rows just below them."""
    img = Image.open(path).convert("RGB")
    if top_rows:
        band = img.crop((0, top_rows, img.width, top_rows * 2)).transpose(Image.FLIP_TOP_BOTTOM)
        img.paste(band, (0, 0))
    return img


def main(argv):
    args = [a for a in argv[1:] if not a.startswith("--")]
    mockups = None
    if "--mockups" in argv:
        mockups = argv[argv.index("--mockups") + 1]
        args = [a for a in args if a != mockups]
    # --night PATH: a screenshot from the game at night (kept out of the
    # repo: it is the player's own), drawn behind scenes marked night.
    night = None
    if "--night" in argv:
        night = argv[argv.index("--night") + 1]
        args = [a for a in args if a != night]
    os.makedirs(OUT, exist_ok=True)
    preview = Preview()
    names = []
    scenes = preview.scenes
    for key in scenes.keys():
        names.append(key)
    names.sort()
    if args:
        names = [n for n in names if n in args]
    for name in names:
        scene = scenes[name]
        background = None
        mock = scene["mockup"]
        clean = None
        if scene["night"]:
            if not night:
                print("skipped %s: it needs --night" % name)
                continue
            background = night
        elif mockups and mock:
            mock_path = os.path.join(mockups, mock)
            if scene["background"]:
                clean = true_background(os.path.join(mockups, scene["background"]), scene["backgroundTop"] or 0)
            else:
                boxes = scene["clear"]
                boxes = [tuple(boxes[i][j] for j in range(1, 5)) for i in range(1, len(boxes) + 1)] if boxes else []
                clean = clean_background(mock_path, boxes)
            clean_path = os.path.join(OUT, name + "-bg.png")
            clean.save(clean_path)
            background = clean_path
        out, crop, _ = preview.run(name, background)
        out.save(os.path.join(OUT, name + ".png"))
        if mockups and mock and not scene["night"]:
            mock_img = Image.open(os.path.join(mockups, mock)).convert("RGB")
            if crop:
                a, b = mock_img.crop(crop), out.crop(crop)
            else:
                a, b = mock_img, out
            if scene["stack"]:
                side = Image.new("RGB", (a.width, a.height * 2 + 20), (255, 0, 255))
                side.paste(a, (0, 0))
                side.paste(b, (0, a.height + 20))
            else:
                side = Image.new("RGB", (a.width * 2 + 20, a.height), (255, 0, 255))
                side.paste(a, (0, 0))
                side.paste(b, (a.width + 20, 0))
            side.save(os.path.join(OUT, name + "-side.png"))
        print("drew %s" % name)
        preview = Preview()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
