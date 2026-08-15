#!/usr/bin/env python3
"""Build every fixed English label used by the World IC Cup renderer.

Keeping the strings and 5x7 rasterization here avoids a large ASCII decoder in
the FPGA.  Message IDs are part of the renderer/ROM interface; append new
entries instead of reordering existing ones.
"""

from __future__ import annotations

import argparse
from pathlib import Path

from build_font5x7 import SLOT_BY_CHAR, build_words


ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUTPUT = ROOT / "fpga" / "src" / "assets" / "message5x7.mem"

# Every message reserves 16 characters x 8 rows.  IDs 0..55 are the existing
# role-skill UI and question bank; new fixed labels must only be appended.
MESSAGES = (
    "WORLD IC CUP",       #  0
    "CHOOSE PLAYER",      #  1
    "GOALKEEPER",         #  2
    "PACKAGING TEST",     #  3
    "DEFENDER",           #  4
    "EQUIP MATERIAL",     #  5
    "MIDFIELDER",         #  6
    "WAFER FOUNDRY",      #  7
    "FORWARD",            #  8
    "IC DESIGN",          #  9
    "FABLESS",            # 10
    "CAPTAIN COACH",      # 11
    "SYSTEM BRAND",       # 12
    "PRESS CONFIRM",      # 13
    "LEFT RIGHT PICK",    # 14
    "PK TERM DUEL",       # 15
    "NO FAB IC DESIGN",   # 16
    "MAKES IC WAFERS",    # 17
    "FINAL QUALITY",      # 18
    "SUPPLIES TOOLS",     # 19
    "BUILDS PRODUCTS",    # 20
    "DESIGNS IC CHIPS",   # 21
    "LINKS IC CHAIN",     # 22
    "TESTS GOOD DIES",    # 23
    "BOCHENG TSAI",       # 24
    "YANRUI HUANG",       # 25
    "WEIXUAN HUANG",      # 26
    "SHAOXUAN ZHANG",     # 27
    "YUZHANG WU",         # 28
    "KICK THE TERM",      # 29
    "CORRECT",            # 30
    "WRONG",              # 31
    "SIDELINE PASS",      # 32: 邊線長傳
    "VAR SLOW MOTION",    # 33: VAR慢動作
    "GOAL FRAME",         # 34: 門框效應
    "VAR REVERSAL",       # 35: VAR翻盤
    "FLOODED PITCH",      # 36: 球場積水（延賽危機）
    "RED CARD",           # 37: 紅牌
    "SCORE",              # 38
    "TIME",               # 39
    "BEST",               # 40
    "GAME OVER",          # 41
    "EASTER COMPLETE",    # 42
    "COLLECT LETTERS",    # 43
    "HIGH SCORE",         # 44
    "LEFT OPTION",        # 45
    "RIGHT OPTION",       # 46
    "NEW BEST",           # 47
    "QUALITY GUARD",      # 48
    "SUPPLY SUPPORT",     # 49
    "YIELD BOOST",        # 50
    "INNOVATION",         # 51
    "SYSTEM LINK",        # 52
    "SKILL READY",        # 53
    "SKILL ACTIVE",       # 54
    "SKILL WAIT",         # 55
    "MAGNET",             # 56
    "DOUBLE SCORE",       # 57
    "SPEED BOOST",        # 58
    "GUARD",              # 59
    "SHIELD",             # 60
    "STAR RAIN",          # 61
    "GAMBLER",            # 62
    "PORTAL",             # 63
    "SLOW FALL",          # 64
    "TRAMPOLINE",         # 65
    "LIGHTNING",          # 66
    "COMBO",              # 67
    "+10",                # 68
    "+20",                # 69
    "+50",                # 70
    "ENERGY",             # 71
)


def build_rows() -> list[int]:
    font = build_words()
    rows = [0] * (len(MESSAGES) * 16 * 8)
    for message_id, text in enumerate(MESSAGES):
        if len(text) > 16:
            raise ValueError(f"message {message_id} is longer than 16 characters")
        for index, char in enumerate(text):
            slot = SLOT_BY_CHAR[char]
            for row in range(8):
                address = (message_id << 7) | (index << 3) | row
                rows[address] = font[slot * 8 + row]
    if len(rows) != len(MESSAGES) * 16 * 8:
        raise AssertionError("message ROM geometry changed")
    return rows


def format_mem(rows: list[int]) -> str:
    return "".join(f"{row:05b}\n" for row in rows)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    expected = format_mem(build_rows())

    if args.check:
        actual = args.output.read_text() if args.output.exists() else ""
        if actual != expected:
            raise SystemExit(f"{args.output} is stale; regenerate it with this script")
        print(f"PASS: {args.output} contains {len(MESSAGES)} fixed World IC Cup messages")
        return

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(expected)
    print(f"Wrote {args.output} with {len(MESSAGES)} fixed World IC Cup messages")


if __name__ == "__main__":
    main()
