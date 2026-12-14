# Copyright (C) 2026  BrightScript Runtime Project Contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""CLI for c2brs."""
from __future__ import annotations

import argparse
import os
import sys

from .converter import convert_c_file


def main(argv=None) -> int:
    p = argparse.ArgumentParser(prog="c2brs", description="Convert C to BrightScript for Roku OS")
    p.add_argument("input", help="Input .c file or directory")
    p.add_argument("-o", "--output", help="Output .brs file or directory")
    p.add_argument("--stdout", action="store_true", help="Print result to stdout")
    args = p.parse_args(argv)

    inp = args.input
    if os.path.isdir(inp):
        out_dir = args.output or (inp + "_brs")
        os.makedirs(out_dir, exist_ok=True)
        for name in os.listdir(inp):
            if name.endswith(".c") or name.endswith(".h"):
                src = os.path.join(inp, name)
                dst = os.path.join(out_dir, os.path.splitext(name)[0] + ".brs")
                brs = convert_c_file(src)
                with open(dst, "w", encoding="utf-8") as f:
                    f.write(brs)
                print(f"Converted {src} -> {dst}")
        return 0

    brs = convert_c_file(inp)
    if args.stdout or not args.output:
        sys.stdout.write(brs)
        return 0
    os.makedirs(os.path.dirname(args.output) or ".", exist_ok=True)
    with open(args.output, "w", encoding="utf-8") as f:
        f.write(brs)
    print(f"Converted {inp} -> {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
