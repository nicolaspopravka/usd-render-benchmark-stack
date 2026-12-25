import re
import shutil
import subprocess
import sys
from pathlib import Path

root = Path("/tmp/tiled")
shutil.copytree(sys.argv[1], root)
scene = root / "McUsd.usda"
text = scene.read_text()
paths = sorted(set(re.findall(r"@([^@]+[.]png)@", text)))
if not paths:
    raise ValueError("No PNG texture references")
for path in paths:
    source = (root / path).resolve()
    if root not in source.parents:
        raise ValueError(path)
    subprocess.run(["maketx", str(source), "-o", str(source.with_suffix(".tx"))], check=True)
    text = text.replace(f"@{path}@", f"@{path[:-4]}.tx@")
    print(path)
scene.write_text(text)
