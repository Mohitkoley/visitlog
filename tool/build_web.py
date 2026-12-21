#!/usr/bin/env python3
"""Build a Flutter web release and cache its app files for offline use."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / 'build' / 'web'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--base-href', default='/', help='Hosting path, e.g. /visitlog/')
    args = parser.parse_args()
    if not args.base_href.startswith('/') or not args.base_href.endswith('/') or '?' in args.base_href or '#' in args.base_href:
        parser.error('base href must start and end with / and have no query or fragment')
    subprocess.run(['flutter', 'build', 'web', '--base-href', args.base_href], cwd=ROOT, check=True)
    canvas_files = {'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm',
                    'canvaskit/chromium/canvaskit.js', 'canvaskit/chromium/canvaskit.wasm'}
    files = sorted(p.relative_to(BUILD).as_posix() for p in BUILD.rglob('*')
                   if p.is_file() and not p.name.startswith('.') and not p.name.endswith(('.map', '.symbols'))
                   and p.name not in {'service_worker.js', 'flutter_service_worker.js'}
                   and (not p.relative_to(BUILD).as_posix().startswith('canvaskit/') or p.relative_to(BUILD).as_posix() in canvas_files))
    required = {'index.html', 'flutter_bootstrap.js', 'main.dart.js', 'sqflite_sw.js', 'sqlite3.wasm'} | canvas_files
    if not required.issubset(files):
        raise SystemExit(f'Missing offline assets: {sorted(required - set(files))}')
    template = (ROOT / 'tool' / 'web_service_worker.js').read_text()
    digest = hashlib.sha256(template.encode())
    for name in files:
        digest.update(name.encode())
        digest.update((BUILD / name).read_bytes())
    worker = template.replace('__VERSION__', digest.hexdigest()[:16]).replace('__FILES__', json.dumps(files))
    (BUILD / 'service_worker.js').write_text(worker)
    print(f'Offline cache configured for {len(files)} files.')


if __name__ == '__main__':
    main()
