#!/usr/bin/env python3
"""Rebuild the bundled Simplified Chinese fallback fonts.

The upstream Noto CJK variable fonts are ~18-25 MB each; the client ships
weight-pinned subsets covering GB2312 (6763 hanzi), CJK/fullwidth/general
punctuation, and every non-ASCII glyph in the web and Godot dictionaries.
Re-run this when new Chinese copy uses characters outside GB2312.

Requires: pip install fonttools
Usage: python3 scripts/build_cjk_fonts.py
"""

from __future__ import annotations

import glob
import io
import os
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FONT_DIR = ROOT / "assets" / "fonts"
REPO = ROOT.parent.parent

SOURCES = [
    {
        "family": "notoserifsc",
        "file": "NotoSerifSC%5Bwght%5D.ttf",
        "weight": 700,
        "output": "NotoSerifSC-Bold.ttf",
        "license_url": "https://raw.githubusercontent.com/google/fonts/main/ofl/notoserifsc/OFL.txt",
        "license_file": "OFL-NotoSerifSC.txt",
    },
    {
        "family": "notosanssc",
        "file": "NotoSansSC%5Bwght%5D.ttf",
        "weight": 500,
        "output": "NotoSansSC-Medium.ttf",
        "license_url": "https://raw.githubusercontent.com/google/fonts/main/ofl/notosanssc/OFL.txt",
        "license_file": "OFL-NotoSansSC.txt",
    },
]


def build_charset() -> str:
    chars = set()
    for hi in range(0xB0, 0xF8):
        for lo in range(0xA1, 0xFF):
            try:
                chars.add(bytes([hi, lo]).decode("gb2312"))
            except UnicodeDecodeError:
                pass
    for start, end in [(0x2000, 0x206F), (0x3000, 0x303F), (0xFF00, 0xFFEF)]:
        chars.update(chr(cp) for cp in range(start, end + 1))
    patterns = [
        REPO / "packages/client/src/i18n/*.ts",
        REPO / "packages/client-godot/game/messages.gd",
        REPO / "packages/client-godot/game/cards.gd",
        REPO / "packages/client-godot/theme/*.gd",
        REPO / "packages/client-godot/screens/*.gd",
    ]
    for pattern in patterns:
        for path in glob.glob(str(pattern)):
            for ch in Path(path).read_text(encoding="utf-8"):
                if ord(ch) > 0x7F:
                    chars.add(ch)
    chars.update("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz .,:;!?'\"()-–—·…")
    return "".join(sorted(chars))


def fetch(url: str, dest: Path) -> None:
    urllib.request.urlretrieve(url, dest)


def main() -> int:
    charset = build_charset()
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        text_file = tmp_path / "chars.txt"
        text_file.write_text(charset, encoding="utf-8")
        for src in SOURCES:
            base_url = f"https://raw.githubusercontent.com/google/fonts/main/ofl/{src['family']}/"
            var_font = tmp_path / f"{src['family']}-var.ttf"
            fetch(base_url + src["file"], var_font)
            instanced = tmp_path / f"{src['family']}-{src['weight']}.ttf"
            subprocess.run([
                sys.executable, "-m", "fontTools.varLib.instancer", str(var_font),
                f"wght={src['weight']}", "-o", str(instanced),
            ], check=True)
            output = FONT_DIR / src["output"]
            subprocess.run([
                sys.executable, "-m", "fontTools.subset", str(instanced),
                f"--text-file={text_file}", f"--output-file={output}",
                "--no-hinting", "--desubroutinize",
            ], check=True)
            license_path = FONT_DIR / src["license_file"]
            urllib.request.urlretrieve(src["license_url"], license_path)
            print(f"wrote {output.relative_to(ROOT)} ({output.stat().st_size // 1024} KiB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
