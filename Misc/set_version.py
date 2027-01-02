#!/usr/bin/env python3
"""Writes the version of Pixelodge to all of the files that contain it.

usage:
  set_version.py              copies the version of project.godot to the other files
  set_version.py patch        1 is added to the last number: only fixes
  set_version.py minor        1 is added to the number in the middle: new features
  set_version.py v0.2.0       uses this version
  set_version.py --check      changes nothing, and fails if the files do not have the same version

project.godot also has Pixelorama_Version, the version of Pixelorama that Pixelodge is based on.
It is never changed here.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION = r"v(\d+)\.(\d+)\.(\d+)"
PROJECT = ("project.godot", r'^config/version="(.*)"$', "v{}", 1)
# The file, the line, the way the version is written there, and the number of these lines.
OTHERS = [
    ("export_presets.cfg", r'^application/file_version="(.*)"$', "{}.0", 2),
    ("export_presets.cfg", r'^application/product_version="(.*)"$', "{}.0", 2),
    ("export_presets.cfg", r'^application/short_version="(.*)"$', "{}", 1),
    ("export_presets.cfg", r'^application/version="(.*)"$', "{}", 1),
    ("export_presets.cfg", r'^version/name="(.*)"$', "{}", 1),
    ("installer/pixelorama.nsi", r'^  !define APPVERSION "(.*)"$', "v{}", 1),
    (".github/workflows/release.yml", r"^  TAG: (.*)$", "v{}", 1),
]


def read(name):
    with open(ROOT / name, encoding="utf-8", newline="") as file:
        return file.read()


def find(text, place):
    name, pattern, _form, count = place
    found = list(re.finditer(pattern.replace("$", r"(?=\r?$)"), text, re.MULTILINE))
    if len(found) != count:
        sys.exit(f"{name}: {len(found)} lines instead of {count} match {pattern}")
    return found


def write(place, number):
    text = read(place[0])
    for match in reversed(find(text, place)):
        text = text[: match.start(1)] + place[2].format(number) + text[match.end(1) :]
    with open(ROOT / place[0], "w", encoding="utf-8", newline="") as file:
        file.write(text)


def main(arguments):
    if len(arguments) > 1 or arguments[:1] in (["-h"], ["--help"]):
        sys.exit(__doc__)
    version = find(read(PROJECT[0]), PROJECT)[0].group(1)
    action = arguments[0] if arguments else ""
    match = re.fullmatch(VERSION, action if action.startswith("v") else version)
    if not match:
        sys.exit("The version has to look like v0.1.0.")
    major, minor, patch = map(int, match.groups())
    if action == "patch":
        patch += 1
    elif action == "minor":
        minor, patch = minor + 1, 0
    elif action and action != "--check" and not action.startswith("v"):
        sys.exit(__doc__)
    number = f"{major}.{minor}.{patch}"
    for place in OTHERS:  # Nothing is written if a line can not be found.
        for found in find(read(place[0]), place):
            if action == "--check" and found.group(1) != place[2].format(number):
                sys.exit(f"{place[0]} has {found.group(1)}, but project.godot has {version}.")
    if action != "--check":
        for place in [PROJECT, *OTHERS]:
            write(place, number)
    print(f"v{number}")


if __name__ == "__main__":
    main(sys.argv[1:])
