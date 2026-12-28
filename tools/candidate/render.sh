#!/usr/bin/env bash
set -eu
export LIBGL_ALWAYS_SOFTWARE=1 PYTHONUNBUFFERED=1
export MOONRAY_CLASS_PATH=/usr/local/shader_json RDL2_DSO_PATH=/usr/local/rdl2dso REZ_MOONRAY_ROOT=/usr/local
cd /out
python3 -c 'from pxr import Usd, UsdImagingGL as U; print(Usd.GetVersion()); print([(p,U.Engine.GetRendererDisplayName(p)) for p in U.Engine.GetRendererPlugins()])' | tee discovery.log
failed=0
for plugin in HdStormRendererPlugin HdMoonrayRendererPlugin HdCyclesPlugin; do
    options=()
    if [[ $plugin == HdMoonrayRendererPlugin ]]; then options+=(--disableGpu); fi
    cmd=(usdrecord --renderer "$plugin" "${options[@]}" --camera /World/Camera --imageWidth 128 /checks/minimal.usda "$plugin.exr")
    printf '%q ' "${cmd[@]}" > "$plugin.command"
    status=0
    timeout 420 "${cmd[@]}" > "$plugin.log" 2>&1 || status=$?
    echo "$status" > "$plugin.exit"
    cat "$plugin.log"
    if [[ $status != 0 || ! -s "$plugin.exr" ]] || ! grep -Fxq "Renderer plugin: $plugin" "$plugin.log"; then
        failed=1
    fi
done
exit "$failed"
