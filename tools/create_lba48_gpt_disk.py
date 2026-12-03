#!/usr/bin/env python3
"""Create a sparse >2 TiB GPT disk for CharisOS ATA LBA48 integration tests.

Only the MBR and bounded GPT metadata sectors are written. The rest of the
large raw image remains sparse, so the test exercises high-LBA reads without
allocating or writing terabytes of data.
"""
from __future__ import annotations

import argparse
import os
import struct
import uuid
import zlib

SECTOR_SIZE = 512
ENTRY_COUNT = 128
ENTRY_SIZE = 128
ENTRY_ARRAY_BYTES = ENTRY_COUNT * ENTRY_SIZE
ENTRY_ARRAY_SECTORS = (ENTRY_ARRAY_BYTES + SECTOR_SIZE - 1) // SECTOR_SIZE
LBA28_LIMIT = 1 << 28
LBA32_LIMIT = 1 << 32
LBA48_LIMIT = 1 << 48


def build_entries() -> bytes:
    entries = bytearray(ENTRY_ARRAY_BYTES)
    type_guid = uuid.UUID("C12A7328-F81F-11D2-BA4B-00A0C93EC93B").bytes_le
    unique_guid = uuid.UUID("A7F94B6E-2B68-4E15-9A24-3D1E74A9C401").bytes_le
    entries[0:16] = type_guid
    entries[16:32] = unique_guid
    struct.pack_into("<QQQ", entries, 32, 2048, 4095, 0)
    name = "CharisOS LBA48 Test".encode("utf-16le")
    entries[56:56 + len(name)] = name
    return bytes(entries)


def build_header(current_lba: int, backup_lba: int, entries_lba: int,
                 first_usable: int, last_usable: int, disk_guid: bytes,
                 entries_crc: int) -> bytes:
    header = bytearray(SECTOR_SIZE)
    header[0:8] = b"EFI PART"
    struct.pack_into("<I", header, 8, 0x00010000)
    struct.pack_into("<I", header, 12, 92)
    struct.pack_into("<I", header, 16, 0)
    struct.pack_into("<I", header, 20, 0)
    struct.pack_into("<QQQQ", header, 24, current_lba, backup_lba,
                     first_usable, last_usable)
    header[56:72] = disk_guid
    struct.pack_into("<QIII", header, 72, entries_lba, ENTRY_COUNT,
                     ENTRY_SIZE, entries_crc)
    crc = zlib.crc32(header[:92]) & 0xFFFFFFFF
    struct.pack_into("<I", header, 16, crc)
    return bytes(header)


def create_disk(path: str, extra_sectors: int) -> tuple[int, int, int]:
    disk_sectors = LBA32_LIMIT + extra_sectors
    if disk_sectors >= LBA48_LIMIT:
        raise ValueError("requested disk exceeds the ATA LBA48 address range")
    backup_header_lba = disk_sectors - 1
    backup_entries_lba = backup_header_lba - ENTRY_ARRAY_SECTORS
    first_usable = 34
    last_usable = backup_entries_lba - 1
    if backup_entries_lba <= LBA32_LIMIT:
        raise ValueError("backup GPT metadata must lie above the 32-bit LBA boundary")

    entries = build_entries()
    entries_crc = zlib.crc32(entries) & 0xFFFFFFFF
    disk_guid = uuid.UUID("E2B12DB8-2C3D-4794-90E1-7E93F33072D4").bytes_le

    primary_header = build_header(
        1, backup_header_lba, 2, first_usable, last_usable,
        disk_guid, entries_crc)
    backup_header = build_header(
        backup_header_lba, 1, backup_entries_lba, first_usable,
        last_usable, disk_guid, entries_crc)

    mbr = bytearray(SECTOR_SIZE)
    entry = 446
    mbr[entry + 4] = 0xEE
    struct.pack_into("<II", mbr, entry + 8, 1, min(disk_sectors - 1, 0xFFFFFFFF))
    mbr[510:512] = b"\x55\xAA"

    total_bytes = disk_sectors * SECTOR_SIZE
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as image:
        image.truncate(total_bytes)
        image.seek(0)
        image.write(mbr)
        image.seek(SECTOR_SIZE)
        image.write(primary_header)
        image.seek(2 * SECTOR_SIZE)
        image.write(entries)
        image.seek(backup_entries_lba * SECTOR_SIZE)
        image.write(entries)
        image.seek(backup_header_lba * SECTOR_SIZE)
        image.write(backup_header)

    return disk_sectors, backup_entries_lba, backup_header_lba


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", help="destination sparse raw disk image")
    parser.add_argument(
        "--extra-sectors", type=int, default=65536,
        help="sectors beyond 2^32 (default: 65536)")
    args = parser.parse_args()

    if args.extra_sectors <= ENTRY_ARRAY_SECTORS + 64:
        parser.error("--extra-sectors must leave room for GPT metadata and usable sectors")

    try:
        disk_sectors, entries_lba, header_lba = create_disk(
            args.output, args.extra_sectors)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))

    print(f"Created sparse GPT disk: {args.output}")
    print(f"Disk sectors: {disk_sectors}")
    print(f"Backup entry-array LBA: {entries_lba}")
    print(f"Backup header LBA: {header_lba}")
    print(f"Last LBA exceeds 32-bit range: {header_lba > 0xFFFFFFFF}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
