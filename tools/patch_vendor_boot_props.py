#!/usr/bin/env python3
"""Set ro.virtual_ab.userspace.snapshots.enabled=false in the LI9 vendor_boot.

OrangeFox's reference vendor_boot (data/stock-vendor_boot.img, vendor_boot v4)
carries a recovery ramdisk with prop.default enabling userspace Virtual A/B
snapshots, but snapuserd is absent from the recovery ramdisk. Patch that single
property in the LZ4-legacy recovery ramdisk and repack the image in place.

Idempotent: does nothing if prop.default already has the false value.
"""

import lz4.block
import struct
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IMG = REPO / "data" / "stock-vendor_boot.img"
OLD = b"ro.virtual_ab.userspace.snapshots.enabled=true"
NEW = b"ro.virtual_ab.userspace.snapshots.enabled=false"
BLOCK = 8 * 1024 * 1024
LZ4_LEGACY_MAGIC = 0x184C2102


def a4(x):
    return (x + 3) & ~3


def ap(x, page):
    return (x + page - 1) // page * page


def decompress_legacy(chunk):
    assert struct.unpack_from("<I", chunk, 0)[0] == LZ4_LEGACY_MAGIC
    out = bytearray()
    pos = 4
    while pos + 4 <= len(chunk):
        size = struct.unpack_from("<I", chunk, pos)[0]
        pos += 4
        if size == 0 or size > BLOCK:
            break
        out += lz4.block.decompress(chunk[pos:pos + size], uncompressed_size=BLOCK)
        pos += size
    return bytes(out)


def compress_legacy(cpio):
    out = bytearray(struct.pack("<I", LZ4_LEGACY_MAGIC))
    for off in range(0, len(cpio), BLOCK):
        block = cpio[off:off + BLOCK]
        if len(block) < BLOCK:
            block += b"\x00" * (BLOCK - len(block))
        comp = lz4.block.compress(block, mode="high_compression", store_size=False)
        out += struct.pack("<I", len(comp)) + comp
    return bytes(out)


def patch_prop_default(cpio):
    out = bytearray(cpio)
    pos = 0
    patched = 0
    while pos + 110 <= len(out):
        assert out[pos:pos + 6] == b"070701", f"bad cpio magic at {pos}"
        size = int(out[pos + 54:pos + 62], 16)
        nsize = int(out[pos + 94:pos + 102], 16)
        nstart = pos + 110
        name = bytes(out[nstart:nstart + nsize])[:-1]
        fstart = a4(nstart + nsize)
        if name == b"prop.default":
            data = bytes(out[fstart:fstart + size])
            if OLD in data:
                new_data = data.replace(OLD, NEW)
                assert len(new_data) == size + 1
                assert a4(fstart + len(new_data)) == a4(fstart + size)
                out[pos + 54:pos + 62] = f"{len(new_data):08x}".encode("ascii")
                out[fstart:fstart + len(new_data)] = new_data
                patched += 1
            elif NEW in data:
                print("prop.default already disabled; nothing to do")
            else:
                raise ValueError("prop.default has neither the old nor new snapshot value")
            break
        pos = a4(fstart + size)
        if name == b"TRAILER!!!":
            break
    if patched != 1:
        raise ValueError("prop.default not found in recovery ramdisk")
    return bytes(out), patched


def main():
    full = IMG.read_bytes()
    orig_size = len(full)
    hdr = bytearray(full[:4096])
    assert hdr[:8] == b"VNDRBOOT", "not a vendor_boot image"
    ver, page, _, _, vr_size = struct.unpack("<IIIII", hdr[8:28])
    assert ver == 4 and page == 4096
    dtb_size = struct.unpack_from("<I", hdr, 0x834)[0]
    table_size, num_entries, entry_size, bootconfig_size = struct.unpack_from("<IIII", hdr, 0x840)
    assert num_entries == 2 and bootconfig_size == 0

    vr_off = page
    dtb_off = ap(vr_off + vr_size, page)
    tbl_off = ap(dtb_off + dtb_size, page)
    dtb = full[dtb_off:dtb_off + dtb_size]
    tbl = bytearray(full[tbl_off:tbl_off + table_size])

    e0_size, e0_off, _ = struct.unpack_from("<III", tbl, 0)
    e1_size, e1_off, _ = struct.unpack_from("<III", tbl, entry_size)
    assert e0_off == 0
    e0 = full[vr_off + e0_off:vr_off + e0_off + e0_size]
    e1 = full[vr_off + e1_off:vr_off + e1_off + e1_size]

    cpio, changed = patch_prop_default(decompress_legacy(e1))
    if not changed:
        return 0
    e1_new = compress_legacy(cpio)
    new_vr_size = len(e0) + len(e1_new)

    struct.pack_into("<I", hdr, 24, new_vr_size)
    struct.pack_into("<III", tbl, entry_size, len(e1_new), len(e0), 2)

    out = bytearray(hdr)
    out += e0
    out += e1_new
    out += b"\x00" * (ap(len(out), page) - len(out))
    out += dtb
    out += b"\x00" * (ap(len(out), page) - len(out))
    out += tbl
    out += b"\x00" * (ap(len(out), page) - len(out))
    assert len(out) <= orig_size, f"image grew: {len(out)} > {orig_size}"
    out += b"\x00" * (orig_size - len(out))

    IMG.write_bytes(out)
    print(f"patched {IMG.relative_to(REPO)}: e1 {e1_size} -> {len(e1_new)}, vr_size {vr_size} -> {new_vr_size}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
