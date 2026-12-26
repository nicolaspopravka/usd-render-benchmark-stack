"""Verify that local Arras workers can reuse the resolved Rez context."""
import os
import shutil

usdrecord = shutil.which("usdrecord")
print(usdrecord)
if usdrecord != "/usr/local/bin/usdrecord":
    raise SystemExit("Expected stock /usr/local/bin/usdrecord")

# ArrasSettings.cc setupPackaging() checks all three component versions.
year = os.environ["YEAR"]
expected = {
    "REZ_ASWF_VERSION": year,
    "REZ_OPENUSD_VERSION": {"2025": "25.05.01", "2026": "26.03", "2027": "26.08"}[year],
    "REZ_OPENMOONRAY_VERSION": "3.6",
    "REZ_MOONRAY_VERSION": "18.4",
    "REZ_MCRT_COMPUTATION_VERSION": "16.4",
    "REZ_ARRAS4_CORE_VERSION": "4.10.4",
    "REZ_MOONRAY_ROOT": "/usr/local",
}
for key, version in expected.items():
    actual = os.environ.get(key)
    print(f"{key}={actual}")
    if actual != version:
        raise SystemExit(f"Expected {key}={version}, got {actual!r}")
