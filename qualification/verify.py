"""Exercise all candidate compositions without a Docker daemon."""
from pathlib import Path
import sys
from unittest.mock import patch

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root))
from tools import build

for year in range(2025, 2028):
    with patch.object(build.subprocess, "run") as run, patch.object(
        build.subprocess, "check_output", return_value="revision"
    ):
        build.build(root / "qualification" / f"{year}.json")
        assert run.call_count == 2
        for call in run.call_args_list:
            assert call.args[0][:2] == ["docker", "build"]
        pristine, runtime = run.call_args_list
        assert "MOONRAY_TAG=v2026.51.0" in pristine.args[0]
        assert "ARG MOONRAY_TAG" in pristine.kwargs["input"]
        assert "build_cycles.sh" not in pristine.kwargs["input"]
        assert "PXR_PLUGINPATH_NAME" in runtime.kwargs["input"]
