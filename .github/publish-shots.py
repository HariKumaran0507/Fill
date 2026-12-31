"""Publishes simulator screenshots as public annotations: artifacts need a GitHub sign-in to download.

GitHub keeps 10 notices per step, so each step passes the page of names it publishes.
"""
import base64
import json
import pathlib
import subprocess
import sys

NAMES = [
    "Audit Today 1", "Audit Today 2", "Audit Profile 1", "Audit Profile 2", "Audit Profile 3",
    "Audit Shortcuts 1", "Audit Shortcuts 2", "Week missed day", "Week hit day", "Slots filled to target",
    "Audit Setup 1", "Dark mode Today", "Largest text Today", "Largest text after log", "APP-2 store failure",
    "Status Behind pace", "Custom 10 oz", "NFC steps", "Profile high target caution", "HLT-1 Profile Health section",
    "FLO-2 check-in collapsed", "Electrolyte tip", "Over target", "Week empty", "Setup invalid weight",
    "Profile manual target", "FLO-1 first log", "Custom 500 oz rejected", "Today manual target", "FLO-7 Today with 32 oz",
]
LIMIT = 45_000

page = int(sys.argv[1])
folder = pathlib.Path("shots")
if not folder.exists():
    subprocess.run(
        ["xcrun", "xcresulttool", "export", "attachments", "--path", "TestResults.xcresult", "--output-path", folder],
        check=True,
    )
files = {}
for test in json.loads((folder / "manifest.json").read_text()):
    for item in test["attachments"]:
        files[item["suggestedHumanReadableName"].split("_")[0]] = folder / item["exportedFileName"]
print(sorted(files))
for name in NAMES[page * 10:page * 10 + 10]:
    if name not in files:
        print("missing", name)
        continue
    for height, quality in ((900, 50), (800, 35), (700, 25), (500, 20)):
        subprocess.run(
            ["sips", "-Z", str(height), "-s", "format", "jpeg", "-s", "formatOptions", str(quality),
             files[name], "--out", "shot.jpg"],
            check=True, stdout=subprocess.DEVNULL,
        )
        text = base64.b64encode(pathlib.Path("shot.jpg").read_bytes()).decode()
        if len(text) < LIMIT:
            print(f"::notice title=shot {name}::{text}")
            break
