"""Copies a test run's pictures out of an exported result folder, under the names the test gave them."""
import json
import os
import shutil
import sys

source, target = sys.argv[1:3]
with open(os.path.join(source, "manifest.json")) as file:
    tests = json.load(file)
for test in tests:
    for item in test.get("attachments", []):
        exported = item["exportedFileName"]
        if not exported.lower().endswith(".png"):
            continue
        name = (item.get("suggestedHumanReadableName") or exported).split("_0_")[0]
        name = "".join(c if c.isalnum() or c in "-_." else "-" for c in name).removesuffix(".png")
        shutil.copy(os.path.join(source, exported), os.path.join(target, name + ".png"))
