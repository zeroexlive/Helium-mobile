#!/bin/sh
# Fetch pinned official Vazirmatn v33.003 TTFs (OFL-1.1) into
# assets/fonts at build time. Font binaries are not committed through
# the text-only snapshot route; the app never fetches fonts at runtime.
set -eu
cd "$(dirname "$0")/.."
mkdir -p assets/fonts
base="https://raw.githubusercontent.com/rastikerdar/vazirmatn/v33.003"
fetch() {
  file="$1"
  sha="$2"
  if [ -f "assets/fonts/$file" ] && \
     echo "$sha  assets/fonts/$file" | sha256sum -c - >/dev/null 2>&1; then
    echo "$file already present (sha256 ok)"
    return
  fi
  curl -fsSL -o "assets/fonts/$file" "$base/fonts/ttf/$file"
  echo "$sha  assets/fonts/$file" | sha256sum -c -
}
fetch Vazirmatn-Regular.ttf b69fd4c680b8f3f225feabcc655a2c585d97627b8f5f5c0f9985e894069f3a56
fetch Vazirmatn-Medium.ttf b986623e4ddef10755e04be39f8ea7bcb1dc08bfe8dd0aa6af395736f256ad4a
fetch Vazirmatn-SemiBold.ttf 3f239d8364c14ee32c46b6839fa197c28958358b82a9673d2c6acc8506d78bc5
fetch Vazirmatn-Bold.ttf f635fdbea28f265de395ba83b4b1570dcf2f58d13c65469e61903b1c2d2ae723
if [ ! -f assets/fonts/OFL.txt ]; then
  curl -fsSL -o assets/fonts/OFL.txt "$base/OFL.txt"
fi
echo "17e355067c8284f47743a1ee3b1ef7ff684ff0601eda357f9353b10b3016ab31  assets/fonts/OFL.txt" | sha256sum -c -
