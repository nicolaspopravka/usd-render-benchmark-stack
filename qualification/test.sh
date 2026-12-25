#!/usr/bin/env bash
set -uo pipefail
cd /out || exit 1
export LIBGL_ALWAYS_SOFTWARE=1 MESA_GL_VERSION_OVERRIDE=4.5
export MOONRAY_CLASS_PATH=/usr/local/shader_json RDL2_DSO_PATH=/usr/local/rdl2dso REZ_MOONRAY_ROOT=/usr/local
failed=0
run() {
    local name=$1 status
    shift
    printf '%q ' "$@" > "$name.command"
    "$@" > "$name.log" 2>&1
    status=$?
    echo "$status" > "$name.exit"
    echo "$name exited $status"
    if (( status )); then failed=1; tail -30 "$name.log"; fi
}
render() {
    local name=$1
    shift
    run "$name" timeout 600 "$@" "$name.exr"
    run "$name.stats" python3 /tests/image_stats.py --require-variation "$name.exr"
    run "$name.preview" oiiotool "$name.exr" --ch R,G,B --tocolorspace sRGB -o "$name.png"
}
# cmake --install --prefix relocates the binaries but not the configured setup root.
setup() {
    export DEPS_PREFIX=/usr/local
    grep '^omr_root=' /usr/local/scripts/setup.sh || return 1
    sed 's|^omr_root=.*|omr_root="/usr/local"|' /usr/local/scripts/setup.sh >/tmp/runtime-setup.sh || return 1
    set +u
    source /tmp/runtime-setup.sh
    local rc=$?
    set -u
    echo "setup status=$rc PYTHONPATH=$PYTHONPATH"
    return "$rc"
}
run setup setup
run modules find /usr/local -iname '*moonrayshader*'
run shaders bash -ec 'find "$MOONRAY_CLASS_PATH" -name "*.json" -size +0c > shader-files.txt; wc -l shader-files.txt; test -s shader-files.txt'
run glx xvfb-run -a python3 /tests/glx.py
run help usdrecord --help
run discovery python3 /tests/discovery.py
run libraries bash -ec 'lib=$(find /usr/local -name libhydramoonray.so -print -quit); test -n "$lib"; ldd "$lib" >libraries.txt; ! grep "not found" libraries.txt'
record=(xvfb-run -a usdrecord --renderer Moonray --imageWidth 256)
render minimal "${record[@]}" --camera /World/Camera /tests/minimal.usda
if grep -q -- --disableGpu help.log; then
    render minimal-cpu "${record[@]}" --disableGpu --camera /World/Camera /tests/minimal.usda
else
    echo "Missing --disableGpu"
    exit 1
fi
valid() {
    [[ $(cat "$1.exit") == 0 && $(cat "$1.stats.exit") == 0 ]]
}
subdivision=(xvfb-run -a usdrecord)
if ! valid minimal; then
    valid minimal-cpu || exit 1
    subdivision+=(--disableGpu)
    record+=("--disableGpu")
fi
if command -v hd_render >/dev/null; then
    render refine-zero hd_render -in /tests/subdivision.usd -refine-level 0 -size 640 480 -out
else
    echo "hd_render absent. Separate low-complexity usdrecord diagnostic."
    render subdivision-low "${subdivision[@]}" --renderer "Moonray (debug)" --complexity low --imageWidth 640 /tests/subdivision.usd
fi
scene=/assets/full_assets/McUsd
render untiled "${record[@]}" --camera /McUsd/Camera "$scene/McUsd.usda"
run convert python3 /tests/tile.py "$scene"
if [[ $(cat convert.exit) == 0 ]]; then
    render tiled "${record[@]}" --camera /McUsd/Camera /tmp/tiled/McUsd.usda
    oiiotool untiled.exr tiled.exr --diff >texture-diff.log 2>&1
    echo $? >texture-diff.exit
fi
exit "$failed"
