#!/usr/bin/env python3
"""Generate launcher icons (and materialize kit PNGs) at build time.

CI calls this script; it delegates to tool/materialize_assets.py, which
decodes the provided design-kit PNGs from base64 text sources into
assets/images/ and generates the Android launcher icons from the
provided app-icon-256.png. No drawn substitute is used any more.
"""
import os
import runpy
import sys


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    sys.argv = [os.path.join(here, "materialize_assets.py")]
    runpy.run_path(sys.argv[0], run_name="__main__")


if __name__ == "__main__":
    main()
