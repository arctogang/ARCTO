#!/usr/bin/env python3
"""Одна команда для обновления офлайн-архива Россия-3.

Запуск из корня проекта:
    python3 tools/update_rossia3.py

Можно повторять: mirror/images используют кэш и докачивают только недостающее.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path


def run(script: Path, project: Path, extra: list[str]) -> None:
    command = [sys.executable, str(script), '--project', str(project), *extra]
    print('\n>', ' '.join(command), flush=True)
    subprocess.run(command, cwd=project, check=True)




def run_plain(script: Path, project: Path, extra: list[str] | None = None) -> None:
    command = [sys.executable, str(script), *(extra or [])]
    print('\n>', ' '.join(command), flush=True)
    subprocess.run(command, cwd=project, check=True)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--project', default=None, help='корень Flutter-проекта')
    parser.add_argument('--snapshot', default='20200712051617')
    parser.add_argument('--mode', choices=('cdx', 'crawl', 'both'), default='both')
    args = parser.parse_args()

    here = Path(__file__).resolve()
    project = Path(args.project).resolve() if args.project else here.parent.parent
    tools = project / 'tools'

    run(tools / 'rossia3_mirror.py', project,
        ['--snapshot', args.snapshot, '--mode', args.mode])
    run(tools / 'rossia3_images.py', project,
        ['--snapshot', args.snapshot])

    # Packed builds intentionally do not keep ~91 MiB of editable JSON.
    # Restore it only for the converter, then repack and remove it again.
    run_plain(tools / 'unpack_article_assets.py', project)
    run(tools / 'rossia3_converter.py', project, [])
    run_plain(tools / 'pack_article_assets.py', project, ['--remove-json'])

    print('\nРоссия-3 обновлена и XZ-assets пересобраны. Теперь можно собирать APK:')
    print('  flutter build apk --release')


if __name__ == '__main__':
    main()
