"""Prepare reviewed notes, update the TOC, and tag a local release."""
import argparse
import release_film
import json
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
    release_film.check(Path.cwd(), version)
    release_film.discord_movie(Path.cwd(), version)
    log = Path("CHANGELOG.md").read_text()
    if re.search(r"^## Unreleased\s*\n(?=\s*\S)", log, re.M):
        log = log.replace("## Unreleased", "## " + version, 1)
    elif reuse:
        block = re.search(r"^## " + re.escape(previous) + r"\n(.+?)(?=^## |\Z)", log, re.M | re.S)
        log = log.replace("## " + previous, "## " + version + "\n" + block[1] + "## " + previous, 1)
    else:
        raise ValueError("Add reviewed notes under ## Unreleased in CHANGELOG.md before bumping.")
    return version, toc.replace("## Version: " + previous + "\n","## Version: " + version + "\n"), log


def render_notes(log):
    """Embed published changelog entries for the in-game reader."""
    lines = ["-- Generated from CHANGELOG.md by scripts/bump_version.py.", "local _, H = ...", "H.releaseNotes = {"]
    for match in re.finditer(r"^## (\d+\.\d+\.\d+(?:-(?:alpha|beta)\.\d+)?)\s*\n(.*?)(?=^## |\Z)", log, re.M | re.S):
        version, body = match.groups()
        bullets = re.split(r"^- ", body.strip(), flags=re.M)[1:]
        if not bullets:
            continue
        lines.append('    {version="' + version + '", entries={')
        for bullet in bullets:
            text = " ".join(bullet.split())
            text = re.sub(r"\[([^]]+)\]\([^)]+\)", r"\1", text).replace("`", "")
            lines.append("        " + json.dumps(text, ensure_ascii=False) + ",")
        lines.append("    }},")
    return "\n".join([*lines, "}", ""])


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
    Path("ReleaseNotesData.lua").write_text(render_notes(log))
    subprocess.run(["git","commit","-m","Release ChocolateBars "+version,"--","chocolatebars.toc","CHANGELOG.md","ReleaseNotesData.lua"],check=True)
    subprocess.run(["git","tag","-a","v"+version,"-m","ChocolateBars "+version],check=True)
