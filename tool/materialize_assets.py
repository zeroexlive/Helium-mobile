#!/usr/bin/env python3
"""Materialize provided kit PNG assets from base64 text sources.

The repository is pushed through a text-only snapshot route, so PNG
binaries are not committed. The provided design-kit PNGs (downscaled /
quantized where sensible) live as base64 text in tool/assets_b64/*.png.b64;
this script (Python standard library only) decodes them into
assets/images/*.png and generates the Android launcher icons from the
provided app-icon-256.png:

- mipmap-*/ic_launcher.png: the provided mark composited on white at
  48/72/96/144/192 px.
- mipmap-*/ic_launcher_foreground.png: adaptive-icon foreground, the
  provided mark inset into the 108dp canvas safe zone on transparency
  (background colour is @color/ic_launcher_background).

Note: the kit's invoice-qr-sample.png is deliberately excluded; it is
fictional sample data and this app ships no sample data.

Run directly, or via tool/generate_icon.py (which CI calls).
"""
import base64
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B64_DIR = os.path.join(ROOT, "tool", "assets_b64")
IMAGES_DIR = os.path.join(ROOT, "assets", "images")
RES_DIR = os.path.join(ROOT, "android", "app", "src", "main", "res")
APP_ICON = "app-icon-256.png"

DENSITIES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


# --- Minimal PNG codec (8-bit, non-interlaced; colour types 0/2/3/4/6) ---

def decode_png(data):
    """Return (width, height, RGBA bytearray)."""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    pos = 8
    width = height = bit_depth = colour_type = interlace = None
    palette = None
    trns = None
    idat = bytearray()
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        tag = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            width, height, bit_depth, colour_type, _, _, interlace = (
                struct.unpack(">IIBBBBB", chunk))
        elif tag == b"PLTE":
            palette = chunk
        elif tag == b"tRNS":
            trns = chunk
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
    if bit_depth != 8 or interlace != 0:
        raise ValueError(
            "unsupported PNG: bit_depth=%r interlace=%r" % (bit_depth, interlace))
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[colour_type]
    raw = zlib.decompress(bytes(idat))
    stride = width * channels
    rows = []
    prev = bytearray(stride)
    offset = 0
    for _ in range(height):
        filt = raw[offset]
        offset += 1
        row = bytearray(raw[offset:offset + stride])
        offset += stride
        if filt == 1:
            for i in range(channels, stride):
                row[i] = (row[i] + row[i - channels]) & 0xFF
        elif filt == 2:
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 0xFF
        elif filt == 3:
            for i in range(stride):
                left = row[i - channels] if i >= channels else 0
                row[i] = (row[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif filt == 4:
            for i in range(stride):
                a = row[i - channels] if i >= channels else 0
                b = prev[i]
                c = prev[i - channels] if i >= channels else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pred = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[i] = (row[i] + pred) & 0xFF
        elif filt != 0:
            raise ValueError("unsupported PNG filter %r" % filt)
        rows.append(row)
        prev = row
    rgba = bytearray(width * height * 4)
    for y, row in enumerate(rows):
        for x in range(width):
            src = x * channels
            dst = (y * width + x) * 4
            if colour_type == 6:
                rgba[dst:dst + 4] = row[src:src + 4]
            elif colour_type == 2:
                rgba[dst:dst + 3] = row[src:src + 3]
                rgba[dst + 3] = 255
            elif colour_type == 4:
                rgba[dst] = rgba[dst + 1] = rgba[dst + 2] = row[src]
                rgba[dst + 3] = row[src + 1]
            elif colour_type == 0:
                rgba[dst] = rgba[dst + 1] = rgba[dst + 2] = row[src]
                rgba[dst + 3] = 255
            elif colour_type == 3:
                idx = row[src]
                rgba[dst:dst + 3] = palette[idx * 3:idx * 3 + 3]
                rgba[dst + 3] = trns[idx] if trns and idx < len(trns) else 255
    return width, height, rgba


def encode_png(width, height, rgba):
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(rgba[y * stride:(y + 1) * stride])

    def chunk(tag, payload):
        return (struct.pack(">I", len(payload)) + tag + payload
                + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF))

    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
            + chunk(b"IEND", b""))


def resize_rgba(width, height, rgba, new_w, new_h):
    """Bilinear resize with premultiplied alpha (avoids colour fringes)."""
    out = bytearray(new_w * new_h * 4)
    for dy in range(new_h):
        sy = (dy + 0.5) * height / new_h - 0.5
        y0 = max(0, int(sy // 1))
        y1 = min(height - 1, y0 + 1)
        fy = min(1.0, max(0.0, sy - y0))
        for dx in range(new_w):
            sx = (dx + 0.5) * width / new_w - 0.5
            x0 = max(0, int(sx // 1))
            x1 = min(width - 1, x0 + 1)
            fx = min(1.0, max(0.0, sx - x0))
            acc = [0.0, 0.0, 0.0, 0.0]
            for yy, wy in ((y0, 1 - fy), (y1, fy)):
                for xx, wx in ((x0, 1 - fx), (x1, fx)):
                    w = wx * wy
                    if w == 0:
                        continue
                    i = (yy * width + xx) * 4
                    a = rgba[i + 3] / 255.0
                    acc[0] += rgba[i] * a * w
                    acc[1] += rgba[i + 1] * a * w
                    acc[2] += rgba[i + 2] * a * w
                    acc[3] += rgba[i + 3] * w
            o = (dy * new_w + dx) * 4
            alpha = acc[3]
            if alpha > 0:
                scale = 255.0 / alpha
                out[o] = min(255, round(acc[0] * scale))
                out[o + 1] = min(255, round(acc[1] * scale))
                out[o + 2] = min(255, round(acc[2] * scale))
            out[o + 3] = round(alpha)
    return out


def composite_on(width, height, rgba, background):
    """Composite RGBA over an opaque (r, g, b) background."""
    out = bytearray(width * height * 4)
    for i in range(0, len(rgba), 4):
        a = rgba[i + 3] / 255.0
        for c in range(3):
            out[i + c] = round(rgba[i + c] * a + background[c] * (1 - a))
        out[i + 3] = 255
    return out


def inset(width, height, rgba, canvas, fraction):
    """Centre the image scaled to `fraction` of a square transparent canvas."""
    inner = max(1, round(canvas * fraction))
    scaled = resize_rgba(width, height, rgba, inner, inner)
    out = bytearray(canvas * canvas * 4)
    off = (canvas - inner) // 2
    for y in range(inner):
        src = y * inner * 4
        dst = ((y + off) * canvas + off) * 4
        out[dst:dst + inner * 4] = scaled[src:src + inner * 4]
    return out


def write_file(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    print("wrote", os.path.relpath(path, ROOT), len(data))


def main():
    os.makedirs(IMAGES_DIR, exist_ok=True)
    names = sorted(n for n in os.listdir(B64_DIR) if n.endswith(".png.b64"))
    if not names:
        raise SystemExit("no *.png.b64 sources in %s" % B64_DIR)
    app_icon = None
    for name in names:
        with open(os.path.join(B64_DIR, name), "r", encoding="ascii") as f:
            data = base64.b64decode("".join(f.read().split()))
        png_name = name[:-len(".b64")]
        write_file(os.path.join(IMAGES_DIR, png_name), data)
        if png_name == APP_ICON:
            app_icon = data
    if app_icon is None:
        raise SystemExit("%s.b64 missing; cannot generate launcher icons" % APP_ICON)
    width, height, rgba = decode_png(app_icon)
    for folder, size in DENSITIES.items():
        legacy = composite_on(
            size, size, resize_rgba(width, height, rgba, size, size),
            (255, 255, 255))
        write_file(os.path.join(RES_DIR, folder, "ic_launcher.png"),
                   encode_png(size, size, legacy))
        # Adaptive foreground: 108dp canvas; keep the mark inside the
        # central safe zone so launcher masks do not crop it.
        canvas = int(size * 2.25)
        foreground = inset(width, height, rgba, canvas, 0.66)
        write_file(os.path.join(RES_DIR, folder, "ic_launcher_foreground.png"),
                   encode_png(canvas, canvas, foreground))


if __name__ == "__main__":
    main()
