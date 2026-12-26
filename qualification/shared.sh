#!/usr/bin/env bash
# Run once in the pinned CY2025 ASWF base, before building any delegates.
set -euo pipefail
maketx --version
python3 /tests/tile.py /assets/full_assets/McUsd
cd /tmp/tiled
find . -type f -name '*.tx' | LC_ALL=C sort > /tmp/files
test "$(wc -l </tmp/files)" -eq 76
echo ./McUsd.usda >> /tmp/files
tar -cf /out/tiles.tar -T /tmp/files
sha256sum /out/tiles.tar
