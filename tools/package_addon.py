#!/usr/bin/env python3
"""Build an install-ready WoWX addon ZIP without development or handoff files.

Example: python tools/package_addon.py --addon . --output dist/WoWX.zip
For another flavor, point --addon at that flavor's checkout.
"""
import argparse
from pathlib import Path, PurePosixPath
import zipfile

ASSET_EXTENSIONS = {'.blp', '.tga', '.png', '.jpg', '.jpeg', '.dds', '.ttf', '.otf', '.ogg', '.mp3', '.wav'}
CODE_EXTENSIONS = {'.lua', '.xml', '.toc'}
SKIP_PARTS = {'.git', '.github', '.agents', '.codex', '__pycache__', 'tools', 'tests', 'test', 'docs', 'dist'}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--addon', type=Path, required=True, help='Addon source directory')
    parser.add_argument('--output', type=Path, required=True, help='Output ZIP path')
    parser.add_argument('--folder', default='WoWX', help='Top-level folder inside ZIP (default: WoWX)')
    args = parser.parse_args()
    source = args.addon.resolve()
    if not source.is_dir(): parser.error('addon directory does not exist')
    if not args.folder or args.folder in ('.', '..') or '/' in args.folder or '\\' in args.folder:
        parser.error('folder must be a single directory name')
    toc = source / (args.folder + '.toc')
    if not toc.is_file(): parser.error('expected addon TOC: ' + str(toc))
    paths = {toc}
    for raw in toc.read_text(encoding='utf-8-sig').splitlines():
        line = raw.strip()
        if not line or line.startswith('#'): continue
        relative = PurePosixPath(line.replace('\\', '/'))
        if relative.is_absolute() or '..' in relative.parts: raise ValueError('Unsafe TOC entry: ' + line)
        item = source.joinpath(*relative.parts)
        if not item.is_file(): raise FileNotFoundError('Missing TOC entry: ' + line)
        paths.add(item)
    # XML can load sibling scripts and textures dynamically, so include runtime files
    # in standard addon directories as well as the explicit TOC entries.
    for folder in ('Systems', 'Textures', 'Libs', 'Locales', 'Media'):
        root = source / folder
        if not root.is_dir(): continue
        for item in root.rglob('*'):
            if item.is_file() and not item.is_symlink() and not (set(item.relative_to(source).parts) & SKIP_PARTS):
                if item.suffix.lower() in ASSET_EXTENSIONS | CODE_EXTENSIONS: paths.add(item)
    output = args.output.resolve(); output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for item in sorted(paths, key=lambda p: p.relative_to(source).as_posix().lower()):
            relative = item.relative_to(source).as_posix()
            info = zipfile.ZipInfo(args.folder + '/' + relative, (2020, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            archive.writestr(info, item.read_bytes())
    print(f'Created {output} with {len(paths)} runtime files')

if __name__ == '__main__': main()
