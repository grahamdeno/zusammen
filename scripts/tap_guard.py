#!/usr/bin/env python3
"""Fails when a button draws its padding, frame or background outside its label.

Those buttons look tappable across their whole shape but only respond on the words. Put the styling inside
`label:` (with .contentShape) or use a ButtonStyle. Run: python3 scripts/tap_guard.py
"""
import pathlib
import re
import sys

BUTTON = re.compile(r'^\s*Button\((?:"[^"]*"|[A-Za-z_][\w.()]*)(?:, action: \w+)?\)\s*(\{.*\})?(.*)$')
OUTSIDE = re.compile(r'\.(padding|frame|background)\(')


def check(root: pathlib.Path) -> int:
    failures = 0
    for path in sorted((root / "App").rglob("*.swift")):
        lines = path.read_text(encoding="utf-8").split("\n")
        for i, line in enumerate(lines):
            m = BUTTON.match(line)
            if not m:
                continue
            chain = m.group(2) or ""
            j = i + 1
            while j < len(lines) and lines[j].strip().startswith("."):
                chain += lines[j].strip()
                j += 1
            if ".buttonStyle(" in chain:
                continue
            if OUTSIDE.search(chain):
                print(f"::error file={path},line={i + 1}::Button styled outside its label: only the words will respond to taps")
                failures += 1
    return failures


if __name__ == "__main__":
    bad = check(pathlib.Path(__file__).resolve().parent.parent)
    print("Tap guard: every styled button responds across its whole shape." if not bad else f"Tap guard: {bad} button(s) to fix.")
    sys.exit(1 if bad else 0)
