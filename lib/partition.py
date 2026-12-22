#!/usr/bin/env python3
"""Copy the Windows partition out of a raw GPT disk image and back, without root.

Usage: partition.py out DISK.raw PART.img      partition.py in DISK.raw PART.img
Only the used parts of the sparse files are copied.
"""
import errno
import os
import struct
import sys

BASIC_DATA = bytes.fromhex('a2a0d0ebe5b9334487c068b6b72699c7')


def windows_partition(disk):
    disk.seek(512)
    header = disk.read(92)
    if header[:8] != b'EFI PART':
        sys.exit(f'{disk.name}: no GPT partition table')
    table, count, size = struct.unpack_from('<QII', header, 72)
    disk.seek(table * 512)
    rows = [disk.read(size) for _ in range(count)]
    spans = [struct.unpack_from('<QQ', r, 32) for r in rows if r[:16] == BASIC_DATA]
    if not spans:
        sys.exit(f'{disk.name}: no Windows partition')
    first, last = max(spans, key=lambda s: s[1] - s[0])
    return first * 512, (last - first + 1) * 512


def copy(src, s_off, dst, d_off, length):
    pos, end = s_off, s_off + length
    while pos < end:
        try:
            start = os.lseek(src, pos, os.SEEK_DATA)
        except OSError as e:
            if e.errno == errno.ENXIO:   # only empty space left
                return
            raise
        stop = min(os.lseek(src, start, os.SEEK_HOLE), end)
        pos = start
        while pos < stop:
            data = os.pread(src, min(4 << 20, stop - pos), pos)
            view, at = memoryview(data), d_off + pos - s_off
            while view:
                n = os.pwrite(dst, view, at)
                view, at = view[n:], at + n
            pos += len(data)
        pos = max(pos, stop)


mode, disk_path, part_path = sys.argv[1:4]
with open(disk_path, 'r+b') as disk, open(part_path, 'w+b' if mode == 'out' else 'r+b') as part:
    offset, length = windows_partition(disk)
    if mode == 'out':
        part.truncate(length)
        copy(disk.fileno(), offset, part.fileno(), 0, length)
    else:
        copy(part.fileno(), 0, disk.fileno(), offset, length)
