#!/usr/bin/env python3
"""Disable the phantom MT6360 LED node so only OCP81375 registers a torch.

Android loads both leds_mt6360 and ocp81375_mos; the MT6360 LED driver also
registers with the MTK flashlight core and wins the torch.  This tree ships the
device DTB (prebuilt/dtb.img) that goes into vendor_boot, so disabling the
mediatek,mt6360-led node there removes the need for the KernelSU workaround.

Usage:
    python tools/disable_mt6360_led.py --check
    python tools/disable_mt6360_led.py --apply

The script is idempotent: it does nothing if the node is already disabled.
Keep a copy of the original files (git) so the change can be reverted.
"""

import argparse
import struct
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
DTB = REPO / "prebuilt" / "dtb.img"
VENDOR_BOOT = REPO / "data" / "stock-vendor_boot.img"

DTBO_MAGIC = 0xD7B7AB1E
FDT_MAGIC = 0xD00DFEED
TARGET_NODE = "led"
TARGET_PARENT = "mt6360@34"
TARGET_COMPAT = "mediatek,mt6360-led"


def be32(buf, off):
    return struct.unpack_from(">I", buf, off)[0]


def put_be32(buf, off, value):
    struct.pack_into(">I", buf, off, value)


def fdt_header(fdt):
    (magic, totalsize, off_struct, off_strings, off_rsv, version,
     last_comp, boot_cpuid, size_strings, size_struct) = struct.unpack_from(">10I", fdt, 0)
    if magic != FDT_MAGIC:
        raise ValueError(f"not an FDT: {magic:#x}")
    return {
        "totalsize": totalsize, "off_struct": off_struct, "off_strings": off_strings,
        "size_strings": size_strings, "size_struct": size_struct,
    }


def fdt_strings(fdt, hdr):
    return fdt[hdr["off_strings"]:hdr["off_strings"] + hdr["size_strings"]]


def parse_nodes(fdt, hdr):
    """Return [(name, depth, node_start, after_name, {prop: (value, prop_start, length)})]."""
    strings = fdt_strings(fdt, hdr)
    nodes = []
    stack = []
    i = hdr["off_struct"]
    end = hdr["off_struct"] + hdr["size_struct"]
    current = None
    while i < end:
        token = be32(fdt, i)
        tok_off = i
        i += 4
        if token == 1:  # FDT_BEGIN_NODE
            e = fdt.index(b"\x00", i)
            name = fdt[i:e].decode()
            after_name = (e + 1 + 3) & ~3
            current = {"name": name, "start": tok_off, "after_name": after_name,
                       "props": {}, "children": [], "depth": len(stack)}
            if stack:
                stack[-1]["children"].append(current)
            else:
                nodes.append(current)  # only used for root bookkeeping
            stack.append(current)
            i = after_name
        elif token == 2:  # FDT_END_NODE
            if stack:
                stack.pop()
            current = stack[-1] if stack else None
        elif token == 3:  # FDT_PROP
            length, nameoff = struct.unpack_from(">II", fdt, i)
            i += 8
            value = fdt[i:i + length]
            prop_start = tok_off
            name_end = strings.index(b"\x00", nameoff)
            prop_name = strings[nameoff:name_end].decode()
            if current is not None:
                current["props"][prop_name] = (value, prop_start, length)
            i = (i + length + 3) & ~3
        elif token == 4:  # FDT_NOP
            pass
        elif token == 9:  # FDT_END
            break
        else:
            raise ValueError(f"bad FDT token {token} at {i - 4}")
    return stack[0] if stack else (nodes[0] if nodes else None)


def find_string(strings, wanted):
    needle = wanted.encode() + b"\x00"
    off = strings.find(needle)
    return off if off >= 0 else None


def patch_fdt(fdt):
    hdr = fdt_header(fdt)
    root = parse_nodes(fdt, hdr)
    if root is None:
        raise ValueError("empty FDT")

    def walk(node, path):
        here = path + [node["name"]]
        if (node["name"] == TARGET_NODE and len(path) >= 1 and path[-1] == TARGET_PARENT
                and node["props"].get("compatible", (b"", 0, 0))[0].rstrip(b"\x00") == TARGET_COMPAT.encode()):
            yield node, here
        for child in node.get("children", []):
            yield from walk(child, here)

    hits = list(walk(root, []))
    if len(hits) != 1:
        raise ValueError(f"expected exactly one {TARGET_PARENT}/{TARGET_NODE}, found {len(hits)}")
    node, path = hits[0]
    print("target:", "/" + "/".join(path))

    status = node["props"].get("status")
    if status is not None and status[0].rstrip(b"\x00") == b"disabled":
        print("already disabled; nothing to do")
        return fdt, False

    strings = fdt_strings(fdt, hdr)
    new_strings = b""
    nameoff = find_string(strings, "status")
    if nameoff is None:
        nameoff = len(strings)
        new_strings = b"status\x00"

    value = b"disabled\x00"
    prop = struct.pack(">III", 3, len(value), nameoff) + value
    prop += b"\x00" * (-len(prop) % 4)

    # Replace an existing stale status property, otherwise add one before the
    # node's first property (both positions are legal FDT structure).
    if status is not None:
        _, prop_start, length = status
        old_end = prop_start + 12 + length
        old_end = (old_end + 3) & ~3
        insert_at = prop_start
        remove = old_end - prop_start
    else:
        insert_at = node["after_name"]
        remove = 0

    out = bytearray(fdt[:insert_at] + prop + fdt[insert_at + remove:])
    out += new_strings
    delta = len(prop) - remove + len(new_strings)

    # The strings block lives after the structure block, so it moves by the
    # structure insertion delta before the optional appended string.
    put_be32(out, 4, hdr["totalsize"] + delta)          # totalsize
    put_be32(out, 8, hdr["off_struct"])                 # off_dt_struct
    put_be32(out, 12, hdr["off_strings"] + len(prop) - remove)  # off_dt_strings
    put_be32(out, 32, hdr["size_strings"] + len(new_strings))
    put_be32(out, 36, hdr["size_struct"] + len(prop) - remove)
    hdr2 = fdt_header(out)
    if hdr2["totalsize"] != len(out):
        raise ValueError(f"FDT size mismatch: header {hdr2['totalsize']}, actual {len(out)}")
    return bytes(out), True


def patch_dtbo(data):
    magic, total, header_size, entry_size, count, entries_off, page_size, version = \
        struct.unpack_from(">8I", data, 0)
    if magic != DTBO_MAGIC:
        raise ValueError(f"not a DTBO image: {magic:#x}")
    if count != 1:
        raise ValueError(f"expected 1 DTBO entry, found {count}")
    dt_size, dt_offset = struct.unpack_from(">II", data, entries_off)
    if dt_offset + dt_size > len(data):
        raise ValueError("DTBO entry out of range")
    fdt = data[dt_offset:dt_offset + dt_size]
    new_fdt, changed = patch_fdt(fdt)
    if not changed:
        return data, False
    delta = len(new_fdt) - dt_size
    out = bytearray(data[:dt_offset]) + new_fdt + data[dt_offset + dt_size:]
    put_be32(out, 4, total + delta)  # DTBO total_size
    put_be32(out, entries_off, len(new_fdt))  # entry dt_size
    return bytes(out), True


def verify_dtbo(data, label):
    magic, total = struct.unpack_from(">II", data, 0)
    if magic != DTBO_MAGIC or total != len(data):
        raise ValueError(f"{label}: bad DTBO header")
    count, entries_off = be32(data, 16), be32(data, 20)
    dt_size, dt_offset = struct.unpack_from(">II", data, entries_off)
    if dt_offset + dt_size != len(data):
        raise ValueError(f"{label}: DTBO entry does not end at EOF")
    fdt = data[dt_offset:dt_offset + dt_size]
    root = parse_nodes(fdt, fdt_header(fdt))
    found = False

    def walk(node):
        nonlocal found
        if (node["name"] == TARGET_NODE and node["props"].get("compatible", (b"",))[0].rstrip(b"\x00") == TARGET_COMPAT.encode()):
            st = node["props"].get("status", (b"",))[0].rstrip(b"\x00")
            if st != b"disabled":
                raise ValueError(f"{label}: target status is {st!r}")
            found = True
        for c in node.get("children", []):
            walk(c)

    walk(root)
    if not found:
        raise ValueError(f"{label}: target node not found")
    print(f"{label}: OK ({len(data)} bytes, led node disabled)")


def patch_vendor_boot(img):
    page_size = struct.unpack_from("<I", img, 12)[0]
    hsize, dtb_size = struct.unpack_from("<II", img, 0x830)
    vrsize = struct.unpack_from("<I", img, 24)[0]
    al = lambda x: (x + page_size - 1) // page_size * page_size
    dtb_off = al(al(hsize) + vrsize)
    dtb = img[dtb_off:dtb_off + dtb_size]
    new_dtb, changed = patch_dtbo(dtb)
    if not changed:
        return img, False
    delta = len(new_dtb) - dtb_size
    table_off = al(dtb_off + dtb_size)
    if dtb_off + len(new_dtb) > table_off:
        raise ValueError("patched DTB no longer fits before the vendor_boot table")
    out = bytearray(img)
    out[dtb_off:dtb_off + len(new_dtb)] = new_dtb
    struct.pack_into("<I", out, 0x834, dtb_size + delta)  # vendor_boot dtb_size
    return bytes(out), True


def patch_vendor_boot_check(img):
    page_size = struct.unpack_from("<I", img, 12)[0]
    hsize, dtb_size = struct.unpack_from("<II", img, 0x830)
    vrsize = struct.unpack_from("<I", img, 24)[0]
    al = lambda x: (x + page_size - 1) // page_size * page_size
    dtb_off = al(al(hsize) + vrsize)
    dtb = img[dtb_off:dtb_off + dtb_size]
    verify_dtbo(dtb, "vendor_boot dtb")
    # The recovery fragment must still be reachable after the resize.  The v4
    # table has no on-disk header; its entry count/size live in the boot header.
    table_off = al(dtb_off + dtb_size)
    t_size, t_num, t_ent, _ = struct.unpack_from("<IIII", img, 0x840)
    if t_size != t_num * t_ent:
        raise ValueError("vendor_boot table header mismatch")
    first = struct.unpack_from("<III", img, table_off)
    if first[2] not in (1, 2, 3) or first[0] == 0 or first[1] != 0:
        raise ValueError(f"vendor_boot table entry looks wrong: {first}")
    print(f"vendor_boot: OK (dtb_size={dtb_size}, table at {table_off}, {t_num} entries)")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    if not (args.apply or args.check):
        ap.error("choose --check or --apply")

    dtb = DTB.read_bytes()
    new_dtb, changed = patch_dtbo(dtb)
    if args.apply and changed:
        DTB.write_bytes(new_dtb)
        print(f"patched {DTB.relative_to(REPO)}: {len(dtb)} -> {len(new_dtb)} bytes")

    vb = VENDOR_BOOT.read_bytes()
    new_vb, vb_changed = patch_vendor_boot(vb)
    if args.apply and vb_changed:
        VENDOR_BOOT.write_bytes(new_vb)
        print(f"patched {VENDOR_BOOT.relative_to(REPO)}: dtb updated in place")

    verify_dtbo(new_dtb if (args.apply and changed) else (DTB.read_bytes() if args.apply else new_dtb), "prebuilt/dtb.img")
    patch_vendor_boot_check(new_vb if (args.apply and vb_changed) else (VENDOR_BOOT.read_bytes() if args.apply else new_vb))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        print(f"error: {exc}", file=sys.stderr)
        sys.exit(1)
