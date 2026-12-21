"""One-time relocation of existing Wheels artifacts, with content verification."""
from pathlib import Path
import hashlib
import json
import shutil

PROJECT = Path(__file__).resolve().parents[3]
DEST = PROJECT / 'hardware' / 'wheels'
SOURCE = Path('C:/Users/jiken/.codex/visualizations/2026/12/18/01a2874e-48c5-7483-83af-b5936eec6743')
records = []

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def relocate(src, dst):
    src, dst = src.resolve(), dst.resolve()
    assert src.is_relative_to(SOURCE.resolve())
    assert dst.is_relative_to(DEST.resolve())
    assert not dst.exists(), dst
    before = digest(src)
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(src), str(dst))
    assert digest(dst) == before
    records.append({'source': str(src), 'destination': str(dst.relative_to(PROJECT)), 'sha256': before})

for entry in sorted(SOURCE.glob('Wheels*')):
    if entry.name == 'Wheels_R2_Review':
        for src in sorted(entry.rglob('*')):
            if not src.is_file() or src.name.endswith('.lck'):
                continue
            rel = src.relative_to(entry)
            if src.suffix == '.kicad_prl':
                target = DEST / 'archive' / 'session-state' / src.name
            elif src.suffix == '.pdf' or src.suffix == '.md':
                target = DEST / 'r2' / 'docs' / rel
            elif src.suffix == '.csv':
                target = DEST / 'r2' / 'bom' / rel
            elif src.name in ['check.txt', 'erc.txt', 'circuit.net', 'netlist_audit.json']:
                target = DEST / 'r2' / 'reports' / rel
            else:
                target = DEST / 'r2' / 'kicad' / rel
            relocate(src, target)
    elif entry.is_dir():
        for src in sorted(entry.rglob('*')):
            if src.is_file() and not src.name.endswith('.lck'):
                relocate(src, DEST / 'archive' / entry.name / src.relative_to(entry))
    elif entry.is_file():
        group = 'packages' if entry.suffix == '.zip' else 'planning'
        relocate(entry, DEST / 'archive' / group / entry.name)

manifest = DEST / 'archive' / 'migration_manifest.json'
manifest.write_text(json.dumps(records, ensure_ascii=False, indent=2), encoding='utf8')
print(f'Migrated and SHA-256 verified {len(records)} files')
