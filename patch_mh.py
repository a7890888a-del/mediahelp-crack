#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""MediaHelper (murongyun574/mh-private) license gate patch.

Target: latest tag (version 1.7.8.57), Nuitka onefile launcher at
        /app/backend/dist_nuitka/main

Layout of that file:
    offset 0x0000 ..        ELF header of the onefile bootstrap
    offset 0x6000 ..        .rodata = onefile payload
    payload format:         b"KA" + b"X" + name + b"\\0" + flag(1) + size(8, LE) + data
    first entry:            "main.bin", flag=0x01 (stored, uncompressed),
                            data starts at file offset 0x6015
    main.bin is an ELF whose virtual addresses equal its file offsets
    (verified: .text addr == .text file offset), so
        launcher_offset = 0x6015 + main_bin_vaddr

Patch point:
    verify_startup_license  entry @ main.bin VA 0x0a73260
      push r15 / push r14 / push r13 / push r12 / push rbp / push rbx
      sub rsp, 0x98 ...
    Rewritten to:
      mov rax, [_Py_TrueStruct@GOT]   ; .data.rel.ro slot 0x0de91458 (GLOB_DAT)
      ret
    which makes `verify_startup_license()` return Py_True, so main() skips the
    "license invalid -> sys.exit(1)" branch and starts every service.

Usage:
    python patch_mh.py <launcher> [out]

The script refuses to touch the file when the expected original bytes are not
found (i.e. after an upstream version bump).
"""
import os
import shutil
import struct
import sys

PAYLOAD_OFF = 0x6015
FUNC_VA = 0xA73260
PYTRUE_SLOT = 0x0DE91458
EXPECT = b"\x41\x57\x41\x56\x41\x55"          # push r15; push r14; push r13


def build_patch():
    disp = PYTRUE_SLOT - (FUNC_VA + 7)
    return b"\x48\x8b\x05" + struct.pack("<i", disp) + b"\xc3"


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    src = sys.argv[1]
    dst = sys.argv[2] if len(sys.argv) > 2 else src + ".patched"
    off = PAYLOAD_OFF + FUNC_VA
    patch = build_patch()

    size = os.path.getsize(src)
    if size < off + 16:
        raise SystemExit("file too small: %d" % size)

    if os.path.abspath(src) != os.path.abspath(dst):
        shutil.copy2(src, dst)

    with open(dst, "r+b") as f:
        f.seek(off)
        old = f.read(8)
        print("launcher      : %s (%d bytes)" % (src, size))
        print("patch offset  : 0x%x" % off)
        print("original bytes: %s" % old.hex())
        if old[:6] != EXPECT:
            raise SystemExit(
                "unexpected bytes at verify_startup_license entry.\n"
                "This build's layout differs (upstream changed); re-locate the "
                "function before patching.")
        f.seek(off)
        f.write(patch)
    with open(dst, "rb") as f:
        f.seek(off)
        print("patched bytes : %s" % f.read(8).hex())
    print("output        : %s" % dst)


if __name__ == "__main__":
    main()
