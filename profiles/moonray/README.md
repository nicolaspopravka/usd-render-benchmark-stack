# MoonRay CPU companion profiles

The annual defaults remain separate. These profiles use digest-pinned
ASWF ci-moonray images and build MoonRay without Cycles. They use the
2026.51.0 release and check the release commit and all submodule pins
before applying the indicated upstream revision.

| Profile | ASWF base | OpenUSD | Source |
| --- | --- | --- | --- |
| [CY2025](cy2025.json) | 2025.10 | 25.05 | Release |
| [CY2026](cy2026.json) | 2026.7 | 26.03 | [Merged Sdr change](https://github.com/OpenMoonRay/moonray_sdr_plugins/commit/a8dcdb51456b4f066b9e11ac090547d36f520d4b) |
| [CY2027](cy2027.json) | 2027.2 | 26.08 | [hdMoonray PR 28](https://github.com/OpenMoonRay/hdMoonray/pull/28) at 3209c240 |

The CY2027 build stops if the PR head changes. The stack resolves CMake
aliases for Log4cplus and OpenVDB, disables OptiX and generates shader
descriptions in the runnable image. Rez and GNU time are included.

## Local use

From the repository root, run the following commands to check composition
and build a profile without publishing images.

    python3 -B tools/moonray/verify.py
    python3 tools/build.py profiles/moonray/cy2025.json

The second command prints the local runnable image name. Mount the
benchmark checkout as the working directory. For a run branch, use a
Rez package that exposes the installed environment. The minimal package
under tools/moonray/packages demonstrates this. Use `rez env moonray_stack`.
A package named `moonray` sets REZ_MOONRAY_VERSION and causes hdMoonray
to request a separate Rez worker environment in this image. Check that usdrecord
resolves to the stock executable. An existing Storm package can alias it
to an EGL wrapper.

## Qualification

The Build stack workflow accepts the special profile input `annual-moonray`
for three read-only CI jobs. Ordinary profile paths still select the image
publication job. Each check uses usd-wg/assets at 907d5f17, the original
McUsd PNGs and OpenChessSet, with render purpose and 512-pixel EXRs.
The diagnostic package runs stock usdrecord through Rez. All scored
checks use --disableGpu. The default minimal invocation is a separate
compatibility probe and its failure does not suppress the CPU checks.

The artifacts include build logs, profile, source revisions, machine
details, per-scene timing, memory, exit codes, EXRs, statistics and previews.
A zero exit and varying pixels do not establish material fidelity. Check
the logs for OIIO sample failures and compare the original images before
drawing conclusions. These jobs do not update published benchmark results.
