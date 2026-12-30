#!/usr/bin/env python3
"""Create and verify the corresponding source archive for a portable build."""
import hashlib
import io
import json
import pathlib
import re
import subprocess
import zipfile

PROJECT_FILES = {
    'project.godot', 'export_presets.cfg', '.gitignore', '.gitattributes',
    'SPEC.md', 'PLAN.md', 'README.md', 'TEST.md', 'TESTS.md', 'LICENSE',
    'THIRD_PARTY_NOTICES.txt', 'CHANGELOG.md', 'CONTRIBUTING.md',
    'CODE_OF_CONDUCT.md', 'SECURITY.md', 'CITATION.cff',
    '.github/ISSUE_TEMPLATE/bug_report.md', '.github/ISSUE_TEMPLATE/feature_request.md',
    '.github/pull_request_template.md',
    'docs/INSTALL_WINDOWS.md', 'docs/LICENSING.md', 'docs/PLAYER_GUIDE.md',
    'docs/ASSET_LICENSES.md', 'docs/BUILD_FROM_SOURCE.md', 'docs/TESTING.md',
    'docs/THIRD_PARTY_NOTICES.txt', 'docs/screenshots/gameplay.png',
    'docs/qbertesche/RELEASE_NOTES_2.0.md', 'docs/qbertesche/WINDOWS_TEST.md',
    'docs/qbertesche/ART_ASSET_REGISTER.md', 'docs/qbertesche/START_WINDOWS.txt',
    'assets/audio/SHA256SUMS.txt', 'data/README.md', 'tests/fixtures/baseline_input.txt',
    'tests/fixtures/escher_solutions.json', 'tools/toolchain.json',
}
SOURCE_TYPES = {
    'assets': {'.fnt', '.ico', '.import', '.mp3', '.png', '.svg', '.wav'},
    'data': {'.tres'},
    'scenes': {'.tscn'},
    'scripts': {'.gd', '.uid'},
    'tests': {'.gd', '.uid', '.ps1', '.py'},
    'tools': {'.gd', '.uid', '.py', '.sh'},
}


def selected(name):
    if name in PROJECT_FILES:
        return True
    path = pathlib.PurePosixPath(name)
    if len(path.parts) < 2 or path.as_posix() != name or '\\' in name:
        return False
    if any(part.startswith('.') or part in {'__pycache__', 'builds'} for part in path.parts):
        return False
    return path.suffix in SOURCE_TYPES.get(path.parts[0], ())


def entries(root):
    result = subprocess.check_output(['git', '-C', str(root), 'ls-files', '-z',
                                    '--cached', '--others', '--exclude-standard'])
    return sorted({n.decode('utf-8') for n in result.split(b'\0') if n and selected(n.decode('utf-8'))})


def snapshot(root):
    records = []
    for name in entries(root):
        path = root / name
        if path.is_symlink():
            raise ValueError('Symlink non ammesso nei sorgenti distribuibili: ' + name)
        if not path.exists():
            continue  # A tracked deletion must remain absent from the distributed snapshot.
        if not path.is_file():
            raise ValueError('Sorgente non regolare: ' + name)
        records.append(hashlib.sha256(path.read_bytes()).hexdigest() + '  ' + name)
    manifest = '\n'.join(records) + '\n'
    return manifest, hashlib.sha256(manifest.encode()).hexdigest()


def create(root, package):
    manifest, identity = snapshot(root)
    commit = subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD']).decode().strip()
    with zipfile.ZipFile(package / 'QBertPyramid-source.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
        archive.writestr('SOURCE_FILES.sha256', manifest)
        archive.writestr('PROVENANCE.json', json.dumps({'commit': commit,
            'source_identity_sha256': identity,
            'format': 'standalone-snapshot-v1'}, indent=2) + '\n')
        for record in manifest.splitlines():
            name = record.split('  ', 1)[1]
            archive.write(root / name, 'source/' + name)

    verify((package / 'QBertPyramid-source.zip').read_bytes(), manifest, commit)


def verify(content, expected_manifest=None, expected_commit=None):
    with zipfile.ZipFile(io.BytesIO(content)) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)):
            raise ValueError('Voci duplicate nei sorgenti.')
        if not {'PROVENANCE.json', 'SOURCE_FILES.sha256'}.issubset(names):
            raise ValueError('Archivio sorgenti incompleto.')
        if archive.testzip():
            raise ValueError('CRC sorgenti errato.')
        manifest = archive.read('SOURCE_FILES.sha256').decode('utf-8')
        info = json.loads(archive.read('PROVENANCE.json'))
        if not re.fullmatch('[0-9a-f]{40,64}', info['commit']):
            raise ValueError('Commit sorgenti non valido.')
        if expected_commit is not None and info['commit'] != expected_commit:
            raise ValueError('Commit sorgenti diverso dalla build.')
        if hashlib.sha256(manifest.encode()).hexdigest() != info['source_identity_sha256']:
            raise ValueError('Identità sorgenti errata.')
        if expected_manifest is not None and manifest != expected_manifest:
            raise ValueError('Manifest sorgenti diverso dalla build.')
        remaining = set(names) - {'PROVENANCE.json', 'SOURCE_FILES.sha256'}
        seen = set()
        for record in manifest.splitlines():
            match = re.fullmatch(r'([0-9a-f]{64})  (.+)', record)
            if not match or not selected(match[2]) or match[2] in seen:
                raise ValueError('Voce manifest sorgenti non valida.')
            value, name = match.groups()
            seen.add(name)
            path = 'source/' + name
            if path not in remaining or hashlib.sha256(archive.read(path)).hexdigest() != value:
                raise ValueError('Sorgente mancante o alterato: ' + name)
            remaining.remove(path)
        if remaining or not {'project.godot', 'tools/build_windows.sh', 'tools/toolchain.json'}.issubset(seen):
            raise ValueError('Contenuto sorgenti inatteso o incompleto.')
        if info.get('format') != 'standalone-snapshot-v1':
            raise ValueError('Formato sorgenti non valido.')
