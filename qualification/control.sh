# Sourced by test.sh with the same runtime as the other diagnostics.
set -e
maketx --version
echo "$TILES_SHA  /shared/tiles.tar" | sha256sum -c -
scene=/assets/full_assets/McUsd
python3 /tests/tile.py "$scene" > convert.log
manifest() {
    (cd /tmp/tiled && find . -type f \( -name '*.tx' -o -name McUsd.usda \) -print0 |
        LC_ALL=C sort -z | xargs -0 sha256sum)
}
manifest > native.sha256
test "$(wc -l < native.sha256)" -eq 77
mv /tmp/tiled /tmp/native
cp -a "$scene" /tmp/tiled
tar -xf /shared/tiles.tar -C /tmp/tiled
cmp /tmp/native/McUsd.usda /tmp/tiled/McUsd.usda
manifest > shared.sha256
test "$(wc -l < shared.sha256)" -eq 77
echo "$TILES_SHA" > archive.sha256
# Each invocation gets a fresh process and the same scene and texture paths.
set +e
render shared "${record[@]}" --camera /McUsd/Camera /tmp/tiled/McUsd.usda
set -e
mv /tmp/tiled /tmp/shared
mv /tmp/native /tmp/tiled
set +e
render native "${record[@]}" --camera /McUsd/Camera /tmp/tiled/McUsd.usda
oiiotool shared.exr native.exr --diff > texture-diff.log 2>&1
echo "$?" > texture-diff.exit
exit "$failed"
