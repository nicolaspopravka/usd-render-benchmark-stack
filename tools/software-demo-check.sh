#!/bin/bash
set -euo pipefail
mkdir results
python3 tools/build.py profiles/cy2027.json 2>&1 | tee results/build.log
image=$(sed -n 's/^Runnable: //p' results/build.log | tail -1)
out="$PWD/results/cy2027"
mkdir -p "$out"
docker inspect --format '{{.Id}} {{json .RepoDigests}} {{json .Config.Labels}}' "$image" > "$out/image.txt"
git clone --filter=blob:none --no-checkout --branch demo/run1 --single-branch https://github.com/nicolaspopravka/usd-render-benchmark.git demo
run="$PWD/demo"
git -C "$run" checkout b7fb867ca850da5e89c409475cd681da685cc5a7
git -C "$run" submodule update --init assets
git -C "$run" rev-parse HEAD > "$out/checkout.txt"
git -C "$run" submodule status > "$out/assets.txt"
mkdir "$run/previous"
mv "$run/logs" "$run/renderers" "$run/render_summary.md" "$run/previous/"
set +e
docker run --rm --platform linux/amd64 \
  --mount "type=bind,source=$run,target=/benchmark" \
  --env REZ_PACKAGES_PATH=/benchmark/packages \
  --workdir /benchmark --entrypoint bash "$image" -c '
    set -e
    cat /etc/os-release > os-release.txt
    rpm -qa | sort | grep -E "^(mesa|llvm|libglvnd)" > packages-before.txt
    if [ -r /usr/local/lib/dri/swrast_dri.so ]; then
      export LIBGL_DRIVERS_PATH=/usr/local/lib/dri
      echo supplied-driver > driver-selection.txt
    else
      dnf install -y --disablerepo=cuda mesa-dri-drivers
      echo system-driver > driver-selection.txt
    fi
    rpm -qa | sort | grep -E "^(mesa|llvm|libglvnd)" > packages-after.txt
    llvm_dir=/usr/lib64/llvm22/lib64
    test "$llvm_dir/libLLVM.so.22.1" -ef /usr/lib64/libLLVM.so.22.1
    export LD_LIBRARY_PATH="$llvm_dir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    echo "LD_LIBRARY_PATH=$LD_LIBRARY_PATH"
    rpm -qf /usr/lib64/libLLVM.so.22.1
    readlink -f "$llvm_dir/libLLVM.so.22.1"
    for f in /usr/local/lib/dri/swrast_dri.so /usr/lib64/dri/swrast_dri.so /usr/lib/dri/swrast_dri.so /usr/local/lib/libOSMesa.so.8 /usr/lib64/libOSMesa.so.8; do
      if [ -e "$f" ]; then
        echo "FILE $f"; readlink -f "$f"; ls -l "$f"
        readelf -d "$f" || true
        ldd "$f" || true
      fi
    done > driver-libraries.txt 2>&1
    set +e
    LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a bash render_script.sh
    ordinary=$?
    python3 generate_render_summary.py --system-specs "CY2027 clang22.4 EL9.9 distro LLVM 22 diagnostic"
    mv logs ordinary-logs
    mv renderers ordinary-renderers
    mkdir loader
    LIBGL_ALWAYS_SOFTWARE=1 LD_DEBUG=libs,files LD_DEBUG_OUTPUT=/benchmark/loader/ld xvfb-run -a bash render_script.sh > loader-trace.log 2>&1
    traced=$?
    echo "ordinary=$ordinary traced=$traced"
    set -e
    test "$ordinary" = 0 && test "$traced" = 0 || exit 1
    test -s ordinary-renderers/GL/Teapot.jpg
    test -s renderers/GL/Teapot.jpg
    for log in ordinary-logs/GL_Teapot.log logs/GL_Teapot.log; do
      test -s "$log"
      if grep -q "ERROR: usdrecord returned non-zero exit status" "$log"; then exit 1; fi
    done
    grep -l libgallium loader/ld.*
  ' 2>&1 | tee "$out/container.log"
status=${PIPESTATUS[0]}
set -e
printf 'container=%s\n' "$status" > "$out/status.txt"
for item in logs ordinary-logs renderers render_summary.md packages-before.txt packages-after.txt driver-selection.txt driver-libraries.txt loader loader-trace.log os-release.txt ordinary-renderers; do
  if [[ -e "$run/$item" ]]; then sudo cp -a "$run/$item" "$out/"; fi
done
exit "$status"
