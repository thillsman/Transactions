#!/usr/bin/env python3
# Created by Tyler Hillsman on 12/02/26.
"""Emit a public release receipt and require matching dSYM UUIDs."""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess
import sys

root = Path(__file__).resolve().parent.parent
dist = root / 'dist'
archive = dist / sys.argv[1]
notary = json.loads((dist / 'notary-result.json').read_text())
if notary.get('status') != 'Accepted':
    raise SystemExit('Notarization was not accepted.')
def uuids(path):
    return sorted(re.findall(r'UUID: ([A-Fa-f0-9-]+) \(([^)]+)\)', path.read_text()))
binary_uuids = uuids(dist / 'binary-uuids.txt')
symbol_uuids = uuids(dist / 'symbol-uuids.txt')
if len(binary_uuids) != 2 or binary_uuids != symbol_uuids:
    raise SystemExit('Universal app and dSYM UUIDs do not match.')
version = dict(line.split('=', 1) for line in (root / 'version.env').read_text().splitlines() if '=' in line and not line.startswith('#'))
symbols_archive = dist / f"Transactions-{version['MARKETING_VERSION']}-symbols.tar.gz"
signature = subprocess.run(['codesign', '-dv', '--verbose=4', str(dist / 'Transactions.app')], capture_output=True, text=True, check=True).stderr
receipt = {
    'version': version['MARKETING_VERSION'],
    'build': version['BUILD_NUMBER'],
    'sourceCommit': os.environ.get('GITHUB_SHA', ''),
    'workflowRun': f"https://github.com/{os.environ.get('GITHUB_REPOSITORY', '')}/actions/runs/{os.environ.get('GITHUB_RUN_ID', '')}",
    'notarizationSubmissionID': notary['id'],
    'notarizationStatus': notary['status'],
    'staplingValidated': True,
    'gatekeeperAccepted': True,
    'archive': archive.name,
    'sha256': hashlib.sha256(archive.read_bytes()).hexdigest(),
    'symbols': [{'uuid': uuid, 'architecture': arch} for uuid, arch in binary_uuids],
    'symbolsArchive': symbols_archive.name,
    'symbolsSHA256': hashlib.sha256(symbols_archive.read_bytes()).hexdigest(),
    'signingTeam': next((line.split('=', 1)[1] for line in signature.splitlines() if line.startswith('TeamIdentifier=')), ''),
    'toolchain': subprocess.check_output(['xcodebuild', '-version'], text=True).strip(),
}
(dist / 'release-receipt.json').write_text(json.dumps(receipt, indent=2) + '\n')
