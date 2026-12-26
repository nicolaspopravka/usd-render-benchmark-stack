"""Verify all annual MoonRay recipes without pulling or publishing images."""
from pathlib import Path
import sys
from unittest.mock import patch

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root))
from tools import build

for year, variant in [(2025, None), (2026, "sdr10"), (2027, "hd28")]:
    with patch.object(build.subprocess, "run") as run, patch.object(
        build.subprocess, "check_output", return_value="test"
    ):
        build.build(root / "profiles" / "moonray" / f"cy{year}.json")
        pristine, runnable = run.call_args_list
        assert all(c.args[0][:2] == ["docker", "build"] for c in run.call_args_list)
        args = pristine.args[0]
        assert f"CXX_CONFORMANCE={year}" in args
        assert "MOONRAY_TAG=v2026.51.0" in args
        pins = [a for a in args if a.startswith("MOONRAY_CANDIDATE=")]
        assert pins == ([f"MOONRAY_CANDIDATE={variant}"] if variant else [])
        recipe = pristine.kwargs["input"]
        assert "build_moonray.sh" in recipe and "build_cycles.sh" not in recipe
        assert "build_rez.sh" in recipe and "install -y time" in recipe
        for field in ("PXR_PLUGINPATH_NAME", "MOONRAY_CLASS_PATH", "RDL2_DSO_PATH", "ARRAS_SESSION_PATH"):
            assert field in runnable.kwargs["input"]
