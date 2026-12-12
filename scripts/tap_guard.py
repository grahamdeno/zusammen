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
STYLE = re.compile(r'struct (\w+): (?:Primitive)?ButtonStyle')


def check_styles(path: pathlib.Path, text: str) -> int:
    """Every ButtonStyle must give its whole shape to taps. Glass and backgrounds alone don't count on iOS 26."""
    failures = 0
    for m in STYLE.finditer(text):
        start = m.end()
        nxt = STYLE.search(text, start)
        body = text[start: nxt.start() if nxt else len(text)]
        body = body.split("\nstruct ", 1)[0]
        if ".contentShape(" not in body:
            line = text[: m.start()].count("\n") + 1
            print(f"::error file={path},line={line}::{m.group(1)} has no .contentShape: only the words will respond to taps")
            failures += 1
    return failures


def check(root: pathlib.Path) -> int:
    failures = 0
    for path in sorted((root / "App").rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        failures += check_styles(path, text)
        lines = text.split("\n")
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
