"""Shared include expansion and credential-free source release backups."""
from pathlib import Path
import re
import zipfile
from datetime import datetime

ROOT = Path(__file__).resolve().parent

def expand(name):
    source = ROOT.joinpath(name).read_text(encoding='utf-8')
    return re.sub(r'^-- @include ([A-Za-z0-9_]+\.lua)\s*$',
                  lambda match: expand(match[1]), source, flags=re.MULTILINE)

def ascii_lua(text):
    return ''.join(c if c.isascii() else ''.join(f'\\{b:03d}' for b in c.encode('utf-8')) for c in text)

def backup():
    destination = ROOT.parent / 'backups/dmhub-source'
    destination.mkdir(parents=True, exist_ok=True)
    target = destination / f'SessionLab-before-{datetime.now():%Y%m%d-%H%M%S-%f}.zip'
    with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(ROOT.glob('SessionLab*.lua')):
            archive.write(path, path.name)
    for old in sorted(destination.glob('SessionLab-before-*.zip'), reverse=True)[3:]:
        old.unlink()
    return target
