#!/usr/bin/env bash
# Follow upstream OpenMoonRay build instructions, using ASWF dependencies.
# Keep upstream GPU defaults; install into the ASWF prefix.
set -euo pipefail

MOONRAY_TAG="${MOONRAY_TAG:?MOONRAY_TAG required, e.g. v2026.29.1}"

MOONRAY_REPO_URL="${MOONRAY_REPO_URL:-https://github.com/OpenMoonRay/openmoonray.git}"
CMAKE_INSTALL_PREFIX="${CMAKE_INSTALL_PREFIX:-${ASWF_INSTALL_PREFIX:-/usr/local}}"
BUILD_JOBS="${BUILD_JOBS:-$(nproc)}"

# MoonRay requires OptiX 7.6 headers; ASWF installs SDK versions in separate directories.
OPTIX_ROOT="${OPTIX_ROOT:-${ASWF_INSTALL_PREFIX:-/usr/local}/NVIDIA-OptiX-SDK-7.6.0}"
CUDA_ROOT="${CUDA_ROOT:-${ASWF_INSTALL_PREFIX:-/usr/local}/cuda}"
export OPTIX_ROOT

BUILD_ROOT="${MOONRAY_BUILD_ROOT:-/opt/build-moonray}"
rm -rf "${BUILD_ROOT}"
MOONRAY_SRC="${BUILD_ROOT}/src"
MOONRAY_BUILD="${BUILD_ROOT}/build"

git clone --branch "${MOONRAY_TAG}" --recurse-submodules \
    "${MOONRAY_REPO_URL}" "${MOONRAY_SRC}"
git -C "${MOONRAY_SRC}" lfs pull

CXX_ARGS=()
if [ -n "${VFX_CXX_STANDARD:-}" ]; then
    CXX_ARGS=(-DCMAKE_CXX_STANDARD="$VFX_CXX_STANDARD"
              -DCMAKE_CXX_STANDARD_REQUIRED=ON)
fi

# Release qualification preflight
if [[ "$MOONRAY_TAG" == v2026.51.0 ]]; then
    test "$(git -C "$MOONRAY_SRC" rev-parse HEAD)" = b123489eb9ab6c95d8cd9f67526d1a24c94b2a9b
    git -C "$MOONRAY_SRC" submodule status --recursive | tee /tmp/status
    awk '{print $1,$2}' /tmp/status | diff -u "${ASWF_INSTALL_PREFIX}/aswf/build-support/moonray51/pins.txt" -
    # Verify the full release first, then replace exactly one leaf dependency.
    case "${MOONRAY_CANDIDATE:-release}" in
        release) ;;
        sdr10)
            module=moonray_sdr_plugins
            revision=a8dcdb51456b4f066b9e11ac090547d36f520d4b
            ref=$revision ;;
        hd28)
            module=hdMoonray
            revision=3209c2403258289be2391d64f90e6763c2f9fe84
            ref=refs/pull/28/head ;;
        *) echo "Unknown MoonRay candidate" >&2; exit 1 ;;
    esac
    if [[ ${MOONRAY_CANDIDATE:-release} != release ]]; then
        dependency="$MOONRAY_SRC/moonray/hydra/$module"
        git -C "$dependency" fetch --no-tags origin "$ref"
        test "$(git -C "$dependency" rev-parse FETCH_HEAD)" = "$revision"
        git -C "$dependency" checkout --detach "$revision"
        echo "MoonRay candidate $MOONRAY_CANDIDATE: $module $revision"
        git -C "$MOONRAY_SRC" submodule status --recursive
    fi
    g++ --version
    cmake --version
    echo "C++ $VFX_CXX_STANDARD"
    rpm -qa | sort
    version=$(awk '/^#define PXR_VERSION / {print $3}' /usr/local/include/pxr/pxr.h)
    echo "PXR_VERSION=$version"
    (( version >= 2505 ))
    api=ndr
    if (( version >= 2603 )); then api=sdr; fi
    grep -nE '2603|2605' "$MOONRAY_SRC"/moonray/hydra/moonray_sdr_plugins/{UsdShaderApi.h,CMakeLists.txt,moonrayShaderDiscovery/discoveryPlugin.h}
    for header in discoveryPlugin parserPlugin debugCodes; do
        test -s "/usr/local/include/pxr/usd/$api/$header.h" || {
            echo "Missing $api/$header.h"; exit 1;
        }
    done
    CXX_ARGS+=("-DCMAKE_MODULE_PATH=${ASWF_INSTALL_PREFIX}/aswf/build-support/moonray51"
               "-DMOONRAY_FIND_DIR=$MOONRAY_SRC/cmake_modules/cmake"
               -DCMAKE_FIND_PACKAGE_TARGETS_GLOBAL=ON -DMOONRAY_USE_OPTIX=OFF)
fi
cmake -S "${MOONRAY_SRC}" -B "${MOONRAY_BUILD}" \
    ${CXX_ARGS[@]+"${CXX_ARGS[@]}"} \
    -DCMAKE_PREFIX_PATH="${ASWF_INSTALL_PREFIX}" \
    -DCMAKE_PROJECT_INCLUDE="${ASWF_INSTALL_PREFIX}/aswf/build-support/aswf_usd_deps.cmake" \
    -DCUDAToolkit_ROOT="${CUDA_ROOT}" \
    -DBOOST_PYTHON_COMPONENT_NAME="python${ASWF_PYTHON_MAJOR_MINOR_VERSION//./}" \
    -DBUILD_QT_APPS=NO

cmake --build "${MOONRAY_BUILD}" --parallel "${BUILD_JOBS}"

# The superproject redirects /usr/local at configure time; set the final prefix at installation.
cmake --install "${MOONRAY_BUILD}" --prefix "${CMAKE_INSTALL_PREFIX}"
