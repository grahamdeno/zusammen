"""Writes App/Shared/Localizable.xcstrings from scripts/translations.py.

Checks that each translation keeps the English text's placeholders (same count and types), so a
translation can never crash or show the wrong value. Run: python3 scripts/build_strings.py
"""
import json, pathlib, re, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from translations import T

SPEC = re.compile(r'%(?:(\d+)\$)?(lld|@|lf|d)')

def specs(s):
    found = SPEC.findall(s)
    if any(p for p, _ in found):
        return sorted((int(p), t) for p, t in found)
    return [(i + 1, t) for i, (_, t) in enumerate(found)]

problems = []
out = {"sourceLanguage": "en", "strings": {}, "version": "1.0"}
for key in sorted(T):
    es, de = T[key]
    for lang, text in (("es", es), ("de", de)):
        if specs(text) != specs(key):
            problems.append(f"{lang}: placeholders differ for {key!r}")
    out["strings"][key] = {"localizations": {
        lang: {"stringUnit": {"state": "translated", "value": text}} for lang, text in (("es", es), ("de", de))}}
if problems:
    print("\n".join(problems)); sys.exit(1)
path = pathlib.Path(__file__).parent.parent / "App/Shared/Localizable.xcstrings"
path.write_text(json.dumps(out, ensure_ascii=False, indent=2, sort_keys=True) + "\n")
print(f"{len(T)} strings in Spanish and German")
