"""Prepare reviewed notes, update the TOC, and tag a local release."""
import argparse
import re
import subprocess
from pathlib import Path


def plan(bump, channel, reuse=False):
    toc = Path("chocolatebars.toc").read_text()
    previous = re.search(r"^## Version: (.+)$", toc, re.M)[1]
    match = re.fullmatch(r"(\d+)\.(\d+)\.(\d+)(?:-(alpha|beta)\.(\d+))?", previous)
    parts = list(map(int, match.group(1, 2, 3)))
    if not match[4]:
        index = ("major", "minor", "patch").index(bump)
        parts[index] += 1
        parts[index+1:] = [0] * (2-index)
    version = ".".join(map(str, parts))
    if channel != "stable":
        serial = int(match[5]) + 1 if match[4] == channel else 1
        version += "-" + channel + "." + str(serial)
    log = Path("CHANGELOG.md").read_text()
    if re.search(r"^## Unreleased\s*\n(?=\s*\S)", log, re.M):
        log = log.replace("## Unreleased", "## " + version, 1)
    elif reuse:
        block = re.search(r"^## " + re.escape(previous) + r"\n(.+?)(?=^## |\Z)", log, re.M | re.S)
        log = log.replace("## " + previous, "## " + version + "\n" + block[1] + "## " + previous, 1)
    else:
        raise ValueError("Add reviewed notes under ## Unreleased in CHANGELOG.md before bumping.")
    return version, toc.replace("## Version: " + previous + "\n","## Version: " + version + "\n"), log


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("bump", choices=("major","minor","patch"))
    parser.add_argument("channel", choices=("stable","alpha","beta"))
    parser.add_argument("--reuse-notes", action="store_true")
    args = parser.parse_args()
    version, toc, log = plan(args.bump, args.channel, args.reuse_notes)
    if subprocess.check_output(["git","tag","--list","v"+version]).strip():
        raise SystemExit("Release tag already exists.")
    Path("chocolatebars.toc").write_text(toc)
    Path("CHANGELOG.md").write_text(log)
    subprocess.run(["git","commit","-m","Release ChocolateBars "+version,"--","chocolatebars.toc","CHANGELOG.md"],check=True)
    subprocess.run(["git","tag","-a","v"+version,"-m","ChocolateBars "+version],check=True)
