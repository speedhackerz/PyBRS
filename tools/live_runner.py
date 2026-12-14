#!/usr/bin/env python3
# Copyright (C) 2026  BrightScript Runtime Project Contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""
Live runner: watch Python/C source files, convert to BrightScript, build a Roku
channel package, and deploy to a Roku device via the Developer Web Installer.

This gives a simple "live converter" workflow:
  1. You edit .py or .c files locally.
  2. This tool converts them to .brs.
  3. It packages a Roku channel (manifest + source + runtime).
  4. It sideloads the channel to your Roku over the network.

Requirements:
- Roku in Developer Mode (Home x3, Up x2, Right, Left, Right, Left, Right)
- Roku dev web installer enabled (default port 80, user 'rokudev')
- Python 3.8+ (standard library only)

Usage:
  python tools/live_runner.py --src examples/hello.py --roku 192.168.1.50 --password rokudev
  python tools/live_runner.py --src examples/ --roku 192.168.1.50 --password rokudev --watch
"""
from __future__ import annotations

import argparse
import base64
import os
import sys
import time
import zipfile
import io
import http.client
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from py2brs.converter import convert_python_file
from c2brs.converter import convert_c_file

RUNTIME_FILES = [
    "roku_runtime/runtime.brs",
    "roku_runtime/py_stdlib.brs",
    "roku_runtime/net.brs",
    "roku_runtime/web.brs",
    "roku_runtime/ui_tk.brs",
    "roku_runtime/ui_tkc.brs",
]

MANIFEST = """\
title=PyBRS Live App
major_version=1
minor_version=0
build_version=0
mm_icon_focus_hd=pkg:/images/icon.png
splash_screen_hd=pkg:/images/splash.png
splash_color=#1e1e1e
ui_resolutions=hd
"""


def convert_file(path: Path) -> str:
    if path.suffix == ".py":
        return convert_python_file(str(path))
    if path.suffix in (".c", ".h"):
        return convert_c_file(str(path))
    raise ValueError(f"Unsupported source type: {path}")


def collect_sources(src: Path) -> list[Path]:
    if src.is_file():
        return [src]
    files = []
    for p in sorted(src.rglob("*")):
        if p.suffix in (".py", ".c"):
            files.append(p)
    return files


def _strip_main(brs: str) -> str:
    """Remove sub Main()...end sub block so only one Main remains in the channel."""
    lines = brs.splitlines()
    out = []
    skip = False
    for line in lines:
        st = line.strip().lower()
        if st.startswith("sub main(") or st == "sub main()":
            skip = True
            continue
        if skip and st == "end sub":
            skip = False
            continue
        if not skip:
            out.append(line)
    return "\n".join(out) + "\n"


def build_zip(src: Path, out_zip: Path) -> Path:
    sources = collect_sources(src)
    if not sources:
        raise SystemExit(f"No .py or .c source files found in {src}")

    converted = []
    main_name = None
    for p in sources:
        brs = convert_file(p)
        name = p.stem + ".brs"
        converted.append((name, brs, p))
        if p.stem.lower() in ("main", "app", "hello"):
            main_name = name
    if main_name is None:
        main_name = converted[0][0]

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("manifest", MANIFEST)
        for rf in RUNTIME_FILES:
            z.write(ROOT / rf, "source/" + Path(rf).name)
        for name, brs, _p in converted:
            if name != main_name:
                brs = _strip_main(brs)
            z.writestr("source/" + name, brs)
        z.writestr("images/.keep", "")
    out_zip.parent.mkdir(parents=True, exist_ok=True)
    out_zip.write_bytes(buf.getvalue())
    print(f"[live] built {out_zip} ({len(sources)} source file(s), main={main_name})")
    return out_zip


def build_main_entry(main_brs: str) -> str:
    # The generated file defines Main() which calls __py_main__ or __c_main__.
    # We just include it; Roku will call Main() from the compiled channel.
    # But we also need to make sure only one Main exists. Our generated files
    # each define Main(); so we generate a single entry that calls the right one.
    # Simpler: rely on the generated Main() in the selected main file and
    # do NOT emit a separate Main here. We name this file so it doesn't conflict.
    return (
        "' PyBRS live entry shim\n"
        "' Copyright (C) 2026 BrightScript Runtime Project Contributors\n"
        "' SPDX-License-Identifier: GPL-3.0-or-later\n"
        "'\n"
        "' The generated main file provides Main(). This file is intentionally empty.\n"
    )


def deploy(zip_path: Path, roku_host: str, user: str, password: str) -> None:
    """Sideload zip to Roku dev installer."""
    boundary = "----PyBRSBoundary"
    body = io.BytesIO()
    def field(name, value):
        body.write(f"--{boundary}\r\n".encode())
        body.write(f'Content-Disposition: form-data; name="{name}"\r\n\r\n'.encode())
        body.write(str(value).encode())
        body.write(b"\r\n")
    field("mysubmit", "Install")
    field("archive", "")
    # file part
    body.write(f"--{boundary}\r\n".encode())
    body.write(b'Content-Disposition: form-data; name="archive"; filename="app.zip"\r\n')
    body.write(b"Content-Type: application/zip\r\n\r\n")
    body.write(zip_path.read_bytes())
    body.write(b"\r\n")
    body.write(f"--{boundary}--\r\n".encode())
    payload = body.getvalue()

    auth = base64.b64encode(f"{user}:{password}".encode()).decode()
    conn = http.client.HTTPConnection(roku_host, 80, timeout=15)
    try:
        conn.request("POST", "/plugin_install", payload, {
            "Content-Type": f"multipart/form-data; boundary={boundary}",
            "Content-Length": str(len(payload)),
            "Authorization": f"Basic {auth}",
        })
        resp = conn.getresponse()
        data = resp.read().decode("utf-8", errors="ignore")
        if resp.status in (200, 302):
            print(f"[live] deployed to {roku_host} (HTTP {resp.status})")
        else:
            print(f"[live] deploy failed: HTTP {resp.status}")
            # print short snippet
            snippet = data[:300].replace("\n", " ")
            print(f"[live] response: {snippet}")
    finally:
        conn.close()


def snapshot(src: Path) -> dict:
    files = collect_sources(src)
    snap = {}
    for p in files:
        try:
            snap[str(p)] = p.stat().st_mtime_ns
        except FileNotFoundError:
            pass
    return snap


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="PyBRS live converter/runner for Roku OS")
    ap.add_argument("--src", required=True, help="Source .py/.c file or directory")
    ap.add_argument("--roku", help="Roku device IP/hostname (for deploy)")
    ap.add_argument("--user", default="rokudev", help="Roku dev username")
    ap.add_argument("--password", default="", help="Roku dev password")
    ap.add_argument("--out", default="build/app.zip", help="Output zip path")
    ap.add_argument("--watch", action="store_true", help="Watch for changes and redeploy")
    ap.add_argument("--interval", type=float, default=1.0, help="Watch interval seconds")
    ap.add_argument("--no-deploy", action="store_true", help="Only build zip, do not deploy")
    args = ap.parse_args(argv)

    src = Path(args.src).resolve()
    out_zip = Path(args.out).resolve()
    if not src.exists():
        print(f"Source not found: {src}", file=sys.stderr)
        return 2

    def once():
        build_zip(src, out_zip)
        if not args.no_deploy and args.roku:
            deploy(out_zip, args.roku, args.user, args.password)
        elif not args.no_deploy and not args.roku:
            print("[live] no --roku given; built zip only (use --no-deploy to silence)")

    once()
    if not args.watch:
        return 0

    print(f"[live] watching {src} (Ctrl+C to stop)...")
    last = snapshot(src)
    try:
        while True:
            time.sleep(args.interval)
            cur = snapshot(src)
            if cur != last:
                last = cur
                print("[live] change detected, rebuilding...")
                try:
                    once()
                except Exception as e:
                    print(f"[live] error: {e}", file=sys.stderr)
    except KeyboardInterrupt:
        print("\n[live] stopped")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
