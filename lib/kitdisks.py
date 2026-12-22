#!/usr/bin/env python3
"""Find each server's disk chain in an unpacked lab kit.

Usage: kitdisks.py KIT      prints one line per VM: NAME <tab> BASE <tab> ... <tab> LEAF
Every differencing disk stores its parent's file name and ID, so nothing here depends on
the kit version. A chain is only printed when every parent exists and its ID matches.
"""
import glob
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vhdxflat import Vhdx


def disks_in(folder, deep):
    found = glob.glob(glob.escape(folder) + ('/**/*' if deep else '/*'), recursive=deep)
    return [p for p in found if p.lower().endswith(('.vhdx', '.avhdx')) and os.path.isfile(p)]


def chain(name, folder, shared):
    own = {os.path.basename(p).lower(): p for p in disks_in(folder, True)}
    if not own:
        sys.exit(f'{name}: no disks in {folder}; unpack the kit again')
    everything = {**shared, **own}
    info, parent = {}, {}

    def load(path):
        if path in info:
            return
        info[path] = disk = Vhdx(path)
        if not disk.has_parent:
            return
        want = disk.parent.get('relative_path') or disk.parent.get('absolute_win32_path', '')
        want = want.replace('\\', '/').rsplit('/', 1)[-1]
        up = everything.get(want.lower())
        if not up:
            sys.exit(f'{name}: {os.path.basename(path)} needs {want}, which is missing; unpack the kit again')
        load(up)
        linked = [v.strip('{}').lower() for k, v in disk.parent.items() if k.startswith('parent_linkage')]
        if str(info[up].data_id) not in linked:
            sys.exit(f'{name}: {want} was changed after {os.path.basename(path)} was made; unpack the kit again')
        parent[path] = up

    for p in own.values():
        load(p)
    leaves = [p for p in own.values() if p not in parent.values()]
    if len(leaves) != 1:
        sys.exit(f'{name}: expected one current disk, found {len(leaves)}: ' + ', '.join(map(os.path.basename, leaves)))
    layers = [leaves[0]]
    while layers[-1] in parent:
        layers.append(parent[layers[-1]])
    return layers[::-1]


def main():
    kit = sys.argv[1]
    folders = sorted(d for d in glob.glob(glob.escape(kit) + '/HYD-*') if os.path.isdir(d))
    if not folders:
        sys.exit(f'no HYD-* folders in {kit}; is this the unpacked kit?')
    shared = {os.path.basename(p).lower(): p for p in disks_in(kit, False)}
    lines = ['\t'.join([os.path.basename(d), *chain(os.path.basename(d), d, shared)]) for d in folders]
    print('\n'.join(lines))


if __name__ == '__main__':
    main()
