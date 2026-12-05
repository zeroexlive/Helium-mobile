#!/usr/bin/env python3
"""Generate launcher icon PNGs from text source at build time.

The repository is pushed through a text-only snapshot route, so icon
binaries are not committed. This script draws the Helium mark (green
tile, white H bars, matching the design kit) as PNGs using only the
Python standard library.
"""
import os
import struct
import zlib

GREEN = (11, 122, 62, 255)      # #0B7A3E
WHITE = (255, 255, 255, 255)
TRANSPARENT = (0, 0, 0, 0)

# H bars in a 40x40 design space (same geometry as the in-app mark).
BARS = [(9, 9, 7, 22), (21, 9, 10, 9), (21, 22, 10, 9)]


def pixel(x, y, size, foreground_only):
    # Design space coordinates.
    dx = x * 40.0 / size
    dy = y * 40.0 / size
    for bx, by, bw, bh in BARS:
        if bx <= dx < bx + bw and by <= dy < by + bh:
            return WHITE
    if foreground_only:
        return TRANSPARENT
    # Rounded-corner green tile (radius ~28% like the kit mark).
    r = 11.0
    cx = min(max(dx, r), 40 - r)
    cy = min(max(dy, r), 40 - r)
    if (dx - cx) ** 2 + (dy - cy) ** 2 > r * r:
        return TRANSPARENT
    return GREEN


def write_png(path, size, foreground_only=False):
    raw = bytearray()
    for y in range(size):
        raw.append(0)  # filter: none
        for x in range(size):
            raw.extend(pixel(x, y, size, foreground_only))
    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        c += struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        return c
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path, size)


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    res = os.path.join(root, "android/app/src/main/res")
    densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, size in densities.items():
        write_png(os.path.join(res, folder, "ic_launcher.png"), size)
        # Adaptive-icon foreground at 108dp equivalent scale.
        write_png(
            os.path.join(res, folder, "ic_launcher_foreground.png"),
            int(size * 2.25),
            foreground_only=True,
        )


if __name__ == "__main__":
    main()
