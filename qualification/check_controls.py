"""Validate downloaded shared-mcusd evidence before computing image differences."""
from pathlib import Path
from hashlib import sha256
import json
import shlex
import sys


def verify(root):
    reference = None
    for profile in ('2025', '2026-sdr10', '2027-hd28'):
        folder, = root.glob(f'moonray51-{profile}-*')
        archive = (folder / 'archive.sha256').read_text().strip()
        manifest = (folder / 'shared.sha256').read_bytes()
        if len(manifest.splitlines()) != 77 or len(archive) != 64:
            raise ValueError(f'{profile}: incomplete texture evidence')
        for name in ('shared', 'native'):
            command = shlex.split((folder / f'{name}.command').read_text())
            key = archive, manifest, command[:-1]
            if reference is None:
                reference = key
            if key != reference or '--disableGpu' not in command or command[-1] != name+'.exr':
                raise ValueError(f'{profile}/{name}: inconsistent inputs or invocation')
            for suffix in ('exit', 'stats.exit'):
                if int((folder / f'{name}.{suffix}').read_text()):
                    raise ValueError(f'{profile}/{name}: failed {suffix}')
            stats = json.loads((folder / f'{name}.stats.log').read_text())
            digest = sha256((folder / f'{name}.exr').read_bytes()).hexdigest()
            if digest != stats['sha256'] or not stats['pixel_varying'] or (
                stats['finite_samples'] != stats['width'] * stats['height'] * len(stats['channels'])
            ):
                raise ValueError(f'{profile}/{name}: invalid EXR')
            failures = (folder / f'{name}.log').read_text(errors='replace').count('unknown oiio sample failure')
            print(profile, name, digest, 'sampling error lines', failures)


if __name__ == '__main__':
    verify(Path(sys.argv[1]))
