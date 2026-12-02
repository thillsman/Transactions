#!/usr/bin/env python3
# Created by Tyler Hillsman on 12/02/26.
"""Check tracked/public candidate files without printing any matched secrets."""
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parent.parent
paths = subprocess.check_output(
    ['git', 'ls-files', '--cached', '--others', '--exclude-standard', '-z'], cwd=root
).decode().split('\0')
patterns = {
    'private key': re.compile(rb'-----BEGIN (?:EC |RSA )?PRIVATE KEY-----\r?\n[A-Za-z0-9+/]{20}'),
    'RevenueCat secret key': re.compile(rb'\bsk_[A-Za-z0-9]{24,}\b'),
    'GitHub token': re.compile(rb'\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{40,})\b'),
    'live anonymous customer ID': re.compile(rb'\$RCAnonymousID:[0-9a-fA-F]{32}'),
}
forbidden = {'.p8', '.p12', '.key', '.csr', '.cer', '.webarchive'}
issues = []
for relative in sorted(set(filter(None, paths))):
    path = root / relative
    if not path.is_file():
        continue
    if path.suffix.lower() in forbidden or relative.startswith(('.build/', 'dist/', 'releases/symbols/')):
        issues.append((relative, 'private/generated file'))
        continue
    data = path.read_bytes()
    for name, pattern in patterns.items():
        if pattern.search(data):
            issues.append((relative, name))
if issues:
    for path, name in issues:
        print(f'{path}: potential {name}; inspect locally before publishing.', file=sys.stderr)
    raise SystemExit(1)
print(f'Public-source audit passed ({len(set(filter(None, paths)))} files).')
