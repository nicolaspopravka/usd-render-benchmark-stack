#!/usr/bin/env bash
# Run in the runnable companion image. Collect independent evidence per scene.
set -euo pipefail
cd /out
package="aswf==${YEAR:?annual profile year required}"
export REZ_PACKAGES_PATH=/tests/packages
export LIBGL_ALWAYS_SOFTWARE=1 MESA_GL_VERSION_OVERRIDE=4.5
mkdir -p logs renderers/Moonray
{
    cat /etc/os-release
    lscpu
    grep Cpus_allowed_list /proc/self/status
    for limit in cpu.max memory.max; do
        if [[ -f /sys/fs/cgroup/$limit ]]; then
            echo "$limit $(cat /sys/fs/cgroup/$limit)"
        fi
    done
    rez --version
    rez env "$package" -- python3 /tests/check_environment.py
    rez env "$package" -- python3 /tests/discovery.py
    find "$MOONRAY_CLASS_PATH" -name '*.json' -size +0c | wc -l
} 2>&1 | tee system.txt
failed=0
render() {
    local name=$1 camera=$2 scene=$3 mode=$4 status=0 limit=1200
    if [[ $scene == /tests/minimal.usda ]]; then limit=180; fi
    local log="logs/Moonray_$name.log" image="renderers/Moonray/$name.exr"
    local -a cmd=(rez env "$package" -- usdrecord --renderer Moonray --camera "$camera" --purposes render --imageWidth 512)
    if [[ $mode == cpu ]]; then cmd+=(--disableGpu); fi
    cmd+=("$scene" "$image")
    printf 'Running: ' > "$log"
    printf '%q ' "${cmd[@]}" >> "$log"
    printf '\n' >> "$log"
    /usr/bin/time -f 'Time: %E\nMemory: %M KB' timeout "$limit" xvfb-run -a "${cmd[@]}" >> "$log" 2>&1 || status=$?
    echo "$status" > "$name.exit"
    if (( status )); then echo 'ERROR: usdrecord returned non-zero exit status' >> "$log"; fi
    echo "Exit status: $status" >> "$log"
    echo "$name ($mode) exit $status"
    if [[ -s $image ]]; then
        python3 /tests/image_stats.py --require-variation "$image" > "$name.stats.json" || status=1
        oiiotool "$image" --ch R,G,B --tocolorspace sRGB -o "${image%.exr}.png" || status=1
    else
        status=1
    fi
    if [[ $mode == cpu && $status != 0 ]]; then failed=1; fi
}
render default /World/Camera /tests/minimal.usda default
render minimal /World/Camera /tests/minimal.usda cpu
if grep -q 'RezSetupFail' logs/Moonray_minimal.log; then
    echo "Arras could not resolve the worker environment. Skipping both larger scenes." >&2
    exit 1
fi
render McUsd /McUsd/Camera /assets/full_assets/McUsd/McUsd.usda cpu
render chess_set main_cam /assets/full_assets/OpenChessSet/chess_set.usda cpu
exit "$failed"
