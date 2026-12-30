#!/usr/bin/env python3
"""Repair two Godot Android export defects, preserving every other APK member.

The non-Gradle exporter can rewrite authorities on every provider to
<app>.fileprovider, including AndroidX Startup. It can also omit the
themed-icon XML still named in resources.arsc. Fix only those exact cases
and fail on ambiguous manifests. Run before alignment and signing.
"""
import argparse
import copy
import importlib.util
import struct
from pathlib import Path
from zipfile import ZipFile

helper_path = Path(__file__).parent.parent / "chess" / "package-android-engine.py"
spec = importlib.util.spec_from_file_location("ns_binary_xml", helper_path)
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)

NO_INDEX = 0xFFFFFFFF
ANDROID = "http://schemas.android.com/apk/res/android"
START = 0x0102
FILE_PROVIDER = "androidx.core.content.FileProvider"
STARTUP_PROVIDER = "androidx.startup.InitializationProvider"


def chunks(blob):
    kind, header, size = struct.unpack_from("<HHI", blob)
    if kind != 3 or size != len(blob):
        raise ValueError("Invalid binary Android XML header")
    offset = header
    while offset < size:
        tag, hsize, csize = struct.unpack_from("<HHI", blob, offset)
        if csize < hsize or hsize < 8 or offset + csize > size:
            raise ValueError("Invalid binary XML chunk")
        yield offset, tag, hsize, csize
        offset += csize


def locate(blob):
    pool = None
    elements = []
    for offset, tag, hsize, _ in chunks(blob):
        if tag == 1:
            pool = offset
        if tag != START:
            continue
        if pool is None:
            raise ValueError("Missing string pool")
        ext = offset + hsize
        _, name, astart, asize, count = struct.unpack_from("<IIHHH", blob, ext)
        attrs = {}
        for i in range(count):
            at = ext + astart + i * asize
            ns, key, raw, _, _, typ, val = struct.unpack_from("<IIIHBBI", blob, at)
            n = helper.pool_string(blob, pool, ns)
            k = helper.pool_string(blob, pool, key)
            v = helper.pool_string(blob, pool, val) if typ == 3 else val
            attrs[n, k] = (at, raw, typ, val, v)
        elements.append((helper.pool_string(blob, pool, name), attrs))
    return pool, elements


def append_utf16(blob, pool, value):
    """Append a string; keep all old indexes and resource IDs unchanged."""
    kind, header, size, count, styles, flags, start, style_start = struct.unpack_from("<HHI5I", blob, pool)
    if kind != 1 or header != 28 or styles or style_start or flags != 0:
        raise ValueError("Unsupported Android XML string pool format")
    if start != header + count * 4:
        raise ValueError("Unexpected string pool offset layout")
    old_strings = bytes(blob[pool + start:pool + size])
    enc = value.encode("utf-16le")
    units = len(enc) // 2
    if units >= 0x8000:
        raise ValueError("String too long")
    appended = struct.pack("<H", units) + enc + b"\x00\x00"
    data = old_strings + appended
    data += b"\x00" * ((-len(data)) % 4)
    h = struct.pack("<HHI5I", 1, 28, 28 + (count + 1) * 4 + len(data), count + 1, 0, 0, start + 4, 0)
    offsets = bytes(blob[pool + header:pool + start]) + struct.pack("<I", len(old_strings))
    newer = bytearray(blob[:pool] + h + offsets + data + blob[pool + size:])
    struct.pack_into("<I", newer, 4, len(newer))
    return newer, count


def providers(blob):
    _, els = locate(blob)
    manifest = [attrs for name, attrs in els if name == "manifest"]
    if len(manifest) != 1:
        raise ValueError("Expected one manifest")
    package = manifest[0]["", "package"][4]
    rows = {}
    for element, attrs in els:
        if element != "provider":
            continue
        name = attrs[ANDROID, "name"][4]
        if name in rows:
            raise ValueError("Duplicate provider class")
        rows[name] = attrs[ANDROID, "authorities"]
    return package, rows


def repair_manifest(blob):
    package, rows = providers(blob)
    expected_file = package + ".fileprovider"
    expected_startup = package + ".androidx-startup"
    if rows[FILE_PROVIDER][4] != expected_file:
        raise ValueError("FileProvider authority mismatch")
    startup = rows[STARTUP_PROVIDER]
    if startup[4] == expected_file:
        pool, _ = locate(blob)
        fixed, index = append_utf16(blob, pool, expected_startup)
        _, after_rows = providers(fixed)
        at, raw, typ, val, _ = after_rows[STARTUP_PROVIDER]
        if typ != 3:
            raise ValueError("Expected string authority")
        if raw != NO_INDEX:
            struct.pack_into("<I", fixed, at + 8, index)
        struct.pack_into("<I", fixed, at + 16, index)
        blob = bytes(fixed)
    elif startup[4] != expected_startup:
        raise ValueError("Unexpected Startup authority")
    _, repaired = providers(blob)
    authorities = [a for row in repaired.values() for a in row[4].split(";")]
    if len(authorities) != len(set(authorities)) or repaired[STARTUP_PROVIDER][4] != expected_startup:
        raise ValueError("Provider authority remains ambiguous")
    return blob


def repair_apk(source, dest):
    if source.resolve() == dest.resolve() or dest.exists():
        raise ValueError("Use a fresh output")
    with ZipFile(source) as before, ZipFile(dest, "w") as after:
        names = set(before.namelist())
        if len(names) != len(before.namelist()):
            raise ValueError("Duplicate ZIP entries")
        for info in before.infolist():
            n = info.filename
            # Re-signing is mandatory after manifest edits.
            if n.startswith("META-INF/") and n.rsplit(".", 1)[-1].upper() in {"RSA", "SF", "DSA", "EC", "MF"}:
                continue
            data = before.read(info)
            if n == "AndroidManifest.xml":
                data = repair_manifest(data)
            after.writestr(copy.copy(info), data)
        themed = "res/mipmap-anydpi-v26/themed_icon.xml"
        normal = "res/mipmap-anydpi-v26/icon.xml"
        if themed not in names and normal in names:
            # Valid adaptive icon fallback; preserve the approved normal artwork.
            after.writestr(themed, before.read(normal), compress_type=before.getinfo(normal).compress_type)

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("input", type=Path)
    p.add_argument("output", type=Path)
    ns = p.parse_args()
    repair_apk(ns.input, ns.output)
