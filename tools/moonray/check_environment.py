"""Guard against hdMoonray selecting a second Rez environment for Arras."""
import os
import shutil

usdrecord = shutil.which("usdrecord")
print(usdrecord)
if usdrecord != "/usr/local/bin/usdrecord":
    raise SystemExit("Expected stock /usr/local/bin/usdrecord")
# ArrasSettings.cc getMoonPackage() checks these in order. The image
# provides the worker and its libraries directly through the session file.
for key in ("REZ_MOONSHINE_VERSION", "REZ_MOONBASE_PROXIES_VERSION", "REZ_MOONRAY_VERSION"):
    if os.environ.get(key):
        raise SystemExit(f"{key} would trigger Arras worker package selection")
