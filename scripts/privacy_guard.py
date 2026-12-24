#!/usr/bin/env python3
"""Fails CI if app code could send family data anywhere but Apple's CloudKit (requirement R1).

Zusammen keeps recipes, photos and videos in the family's own iCloud through CloudKit. Nothing else leaves the phone:
no network clients, web views, web addresses, analytics or crash reporting SDKs, and no third-party packages.
The one exception is recipe import (Services/RecipeImporter.swift): it fetches a web page the person pasted, with no
cookies or stored data, and sends nothing about the family. Network use is allowed in that file only.
Design/SiteLinks.swift may name the app's own two pages (support and privacy policy on zusammen.tangomike.app),
which open in Safari when tapped in Settings (Graham, 2026-12-18). No other address is allowed there.
Usage: privacy_guard.py check | selftest
"""
import re
import sys
from pathlib import Path

FORBIDDEN = [
    (r"\bURLSession\b", "network (URLSession)"),
    (r"\bURLRequest\b", "network request"),
    (r"\bNWConnection\b|\bNWListener\b|\bNWBrowser\b", "network (Network.framework)"),
    (r"import\s+Network\b", "Network.framework"),
    (r"\bWKWebView\b|import\s+WebKit\b", "web view"),
    (r"\bSFSafariViewController\b", "in-app browser"),
    (r"\bData\s*\(\s*contentsOf:\s*URL\s*\(\s*string", "downloading data"),
    (r"https?://", "a web address"),
    (r"import\s+(Firebase\w*|Mixpanel|Amplitude|Segment\w*|Sentry|Bugsnag|Crashlytics|AppCenter\w*|TelemetryDeck|PostHog)",
     "analytics or crash reporting SDK"),
    (r"\bCKContainer\.default\(\)", "the default container (use iCloud.com.grahamdeno.zusammen)"),
    (r"publicCloudDatabase", "the public CloudKit database (family data is private)"),
    (r"\.publicPermission\s*=\s*\.(readOnly|readWrite)", "a public share link"),
]

# Patterns allowed only in the recipe importer.
IMPORTER = "RecipeImporter.swift"
IMPORTER_ALLOWED = {"network (URLSession)", "network request", "a web address"}

# The app's own pages, opened in Safari from Settings. Only these addresses, only in this file.
SITE_LINKS = "SiteLinks.swift"
SITE_PREFIX = "https://zusammen.tangomike.app"

PACKAGE_FILES = ["Package.swift", "Package.resolved", "Podfile", "Cartfile"]


def scan(text, filename=""):
    hits = []
    for pattern, why in FORBIDDEN:
        if filename == IMPORTER and why in IMPORTER_ALLOWED:
            continue
        for m in re.finditer(pattern, text):
            if filename == SITE_LINKS and why == "a web address" and text.startswith(SITE_PREFIX, m.start()) \
                    and text[m.start() + len(SITE_PREFIX)] in '/"':
                continue
            hits.append((text.count("\n", 0, m.start()) + 1, why))
    return hits


def check(root):
    failures = 0
    # The app, its Live Activity extension and the code they share (tests excluded).
    app_code = [p for folder in ("Zusammen", "ZusammenWidgets", "Shared") for p in (root / "App" / folder).rglob("*.swift")]
    for path in sorted(app_code):
        for line, why in scan(path.read_text(encoding="utf-8"), path.name):
            print(f"::error file={path},line={line}::{why} is not allowed in Zusammen: family data goes only to the family's iCloud")
            failures += 1
    for name in PACKAGE_FILES:
        for p in root.rglob(name):
            if ".git" in p.parts or "build" in p.parts:
                continue
            print(f"::error file={p}::third-party packages are not allowed in Zusammen")
            failures += 1
    project = root / "project.yml"
    if project.exists() and re.search(r"^\s*packages\s*:", project.read_text(encoding="utf-8"), re.M):
        print(f"::error file={project}::third-party packages are not allowed in Zusammen")
        failures += 1
    if failures == 0:
        print("Privacy guard: only CloudKit, no other network use, web views, analytics or third-party packages.")
    return 1 if failures else 0


def selftest():
    assert scan("let s = URLSession.shared")
    assert scan("var r = URLRequest(url: u)")
    assert scan("import Network")
    assert scan("let w = WKWebView()")
    assert scan('let u = "https://example.com"')
    assert scan("import FirebaseAnalytics")
    assert scan("let c = CKContainer.default()")
    assert scan("container.publicCloudDatabase")
    assert scan("share.publicPermission = .readOnly")
    assert not scan("share.publicPermission = .none")
    assert not scan('let container = CKContainer(identifier: "iCloud.com.grahamdeno.zusammen")')
    assert not scan("container.sharedCloudDatabase")
    assert not scan("import CloudKit")
    assert not scan("let s = URLSession(configuration: c)", IMPORTER)
    assert scan("let s = URLSession(configuration: c)", "CloudStore.swift")
    assert scan("let w = WKWebView()", IMPORTER)
    assert scan("import FirebaseAnalytics", IMPORTER)
    assert not scan('let p = "https://zusammen.tangomike.app/privacy"', SITE_LINKS)
    assert not scan('let h = "https://zusammen.tangomike.app"', SITE_LINKS)
    assert scan('let x = "https://zusammen.tangomike.app.evil.com"', SITE_LINKS)
    assert scan('let x = "https://example.com"', SITE_LINKS)
    assert scan('let p = "https://zusammen.tangomike.app/privacy"', "CloudStore.swift")
    assert scan("let s = URLSession.shared", SITE_LINKS)
    print("Privacy guard self-test passed.")
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    sys.exit(selftest() if cmd == "selftest" else check(Path(__file__).resolve().parent.parent))
