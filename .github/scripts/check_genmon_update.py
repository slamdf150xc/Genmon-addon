#!/usr/bin/env python3
"""Check upstream jgyates/genmon for updates and sync HA add-on metadata."""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

UPSTREAM_REPO = "jgyates/genmon"
UPSTREAM_BRANCH = "master"
DEFAULTS_URL = (
    f"https://raw.githubusercontent.com/{UPSTREAM_REPO}/{UPSTREAM_BRANCH}"
    "/genmonlib/program_defaults.py"
)
CHANGELOG_URL = (
    f"https://raw.githubusercontent.com/{UPSTREAM_REPO}/{UPSTREAM_BRANCH}"
    "/changelog.md"
)
COMMIT_API_URL = (
    f"https://api.github.com/repos/{UPSTREAM_REPO}/commits/{UPSTREAM_BRANCH}"
)

REPO_ROOT = Path(__file__).resolve().parents[2]
CONFIG_PATH = REPO_ROOT / "genmon" / "config.yaml"
DOCKERFILE_PATH = REPO_ROOT / "genmon" / "Dockerfile"
CHANGELOG_PATH = REPO_ROOT / "genmon" / "CHANGELOG.md"


def http_get(url: str) -> str:
    headers = {"User-Agent": "Genmon-HA-Addon-Updater"}
    token = os.environ.get("GITHUB_TOKEN")
    if token and "api.github.com" in url:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.read().decode("utf-8", errors="replace")


def parse_version_tuple(version_str: str) -> tuple[int, ...]:
    base = version_str.split("-", 1)[0]
    parts = re.findall(r"\d+", base)
    return tuple(int(p) for p in parts) if parts else (0,)


def get_upstream_info() -> tuple[str, str, str]:
    defaults_text = http_get(DEFAULTS_URL)
    match = re.search(
        r'^\s*GENMON_VERSION\s*=\s*["\']([^"\']+)["\']',
        defaults_text,
        re.MULTILINE,
    )
    if not match:
        raise RuntimeError("Could not parse GENMON_VERSION from program_defaults.py")
    upstream_version = match.group(1).strip()

    commit_data = json.loads(http_get(COMMIT_API_URL))
    upstream_sha = commit_data["sha"].strip()
    commit_msg = commit_data["commit"]["message"].splitlines()[0].strip()
    return upstream_version, upstream_sha, commit_msg


def get_current_info() -> tuple[str, str, str]:
    config_text = CONFIG_PATH.read_text(encoding="utf-8")
    dockerfile_text = DOCKERFILE_PATH.read_text(encoding="utf-8")

    cfg_match = re.search(
        r'^version:\s*["\']?([^"\'\s]+)["\']?\s*$', config_text, re.MULTILINE
    )
    ver_match = re.search(
        r'^ARG\s+GENMON_VERSION=["\']([^"\']+)["\']', dockerfile_text, re.MULTILINE
    )
    sha_match = re.search(
        r'^ARG\s+GENMON_COMMIT=["\']([^"\']+)["\']', dockerfile_text, re.MULTILINE
    )

    if not (cfg_match and ver_match and sha_match):
        raise RuntimeError(
            "Could not parse current version/commit from config.yaml or Dockerfile"
        )

    return cfg_match.group(1), ver_match.group(1), sha_match.group(1)


def extract_upstream_notes(upstream_version: str) -> list[str]:
    try:
        text = http_get(CHANGELOG_URL)
    except Exception:
        return []

    lines = text.splitlines()
    header_re = re.compile(
        r"^##\s+" + re.escape(upstream_version) + r"(?:\b|\s|-)", re.IGNORECASE
    )
    notes: list[str] = []
    collecting = False

    for line in lines:
        if line.startswith("## "):
            if collecting:
                break
            if header_re.match(line):
                collecting = True
            continue
        if collecting:
            stripped = line.strip()
            if stripped.startswith("- "):
                notes.append(stripped)

    return notes[:15]


def next_revision_version(current_addon_version: str, base_version: str) -> str:
    if current_addon_version == base_version:
        return f"{base_version}-1"
    m = re.match(r"^" + re.escape(base_version) + r"-(\d+)$", current_addon_version)
    if m:
        return f"{base_version}-{int(m.group(1)) + 1}"
    return f"{base_version}-1"


def update_files(
    new_addon_version: str,
    upstream_version: str,
    upstream_sha: str,
    commit_msg: str,
    notes: list[str],
) -> None:
    # 1. Update genmon/config.yaml
    config_text = CONFIG_PATH.read_text(encoding="utf-8")
    new_config_text, count = re.subn(
        r'^(version:\s*)["\']?[^"\'\s]+["\']?(\s*)$',
        rf'\g<1>"{new_addon_version}"\g<2>',
        config_text,
        count=1,
        flags=re.MULTILINE,
    )
    if count != 1:
        raise RuntimeError("Failed to update version in genmon/config.yaml")
    CONFIG_PATH.write_text(new_config_text, encoding="utf-8", newline="\n")

    # 2. Update genmon/Dockerfile
    dockerfile_text = DOCKERFILE_PATH.read_text(encoding="utf-8")
    dockerfile_text, c1 = re.subn(
        r'^(ARG\s+GENMON_VERSION=)["\'][^"\']+["\']',
        rf'\g<1>"{upstream_version}"',
        dockerfile_text,
        count=1,
        flags=re.MULTILINE,
    )
    dockerfile_text, c2 = re.subn(
        r'^(ARG\s+GENMON_COMMIT=)["\'][^"\']+["\']',
        rf'\g<1>"{upstream_sha}"',
        dockerfile_text,
        count=1,
        flags=re.MULTILINE,
    )
    if c1 != 1 or c2 != 1:
        raise RuntimeError("Failed to update GENMON_VERSION/GENMON_COMMIT in Dockerfile")
    DOCKERFILE_PATH.write_text(dockerfile_text, encoding="utf-8", newline="\n")

    # 3. Prepend release entry to genmon/CHANGELOG.md
    short_sha = upstream_sha[:7]
    entry_lines = [
        f"## {new_addon_version}",
        "",
        f"- Updated upstream GenMon to **{upstream_version}** "
        f"([`{short_sha}`](https://github.com/{UPSTREAM_REPO}/commit/{upstream_sha})).",
    ]
    if notes:
        entry_lines.append("")
        entry_lines.append("### Upstream GenMon Highlights")
        entry_lines.extend(notes)
    else:
        entry_lines.append(f"- Latest upstream commit: {commit_msg}")
    entry_block = "\n".join(entry_lines) + "\n"

    existing = CHANGELOG_PATH.read_text(encoding="utf-8") if CHANGELOG_PATH.exists() else "# Changelog\n"
    if existing.startswith("# "):
        first_nl = existing.find("\n")
        header = existing[: first_nl + 1]
        rest = existing[first_nl + 1 :].lstrip("\r\n")
        updated_changelog = f"{header}\n{entry_block}\n{rest}"
    else:
        updated_changelog = f"# Changelog\n\n{entry_block}\n{existing.lstrip()}"
    CHANGELOG_PATH.write_text(updated_changelog, encoding="utf-8", newline="\n")


def write_github_outputs(outputs: dict[str, str]) -> None:
    gh_output = os.environ.get("GITHUB_OUTPUT")
    if not gh_output:
        return
    with open(gh_output, "a", encoding="utf-8") as fh:
        for k, v in outputs.items():
            fh.write(f"{k}={v}\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--force",
        action="store_true",
        help="Update to latest master commit even if GENMON_VERSION has not bumped",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Check for updates without modifying any files",
    )
    args = parser.parse_args()

    current_addon_ver, current_genmon_ver, current_sha = get_current_info()
    upstream_ver, upstream_sha, commit_msg = get_upstream_info()

    print(f"Current add-on version : {current_addon_ver}")
    print(f"Current GenMon pinned  : {current_genmon_ver} ({current_sha[:7]})")
    print(f"Upstream GenMon latest : {upstream_ver} ({upstream_sha[:7]}) - {commit_msg}")

    version_bumped = parse_version_tuple(upstream_ver) > parse_version_tuple(
        current_genmon_ver
    )
    commit_changed = upstream_sha != current_sha

    if version_bumped:
        new_addon_ver = upstream_ver
    elif args.force and commit_changed:
        new_addon_ver = next_revision_version(current_addon_ver, upstream_ver)
    else:
        print("No update needed.")
        write_github_outputs(
            {
                "updated": "false",
                "new_version": current_addon_ver,
                "upstream_version": upstream_ver,
                "upstream_commit": upstream_sha,
            }
        )
        return 0

    print(f"Update available -> {new_addon_ver} (commit {upstream_sha[:7]})")
    if args.dry_run:
        print("Dry-run enabled; skipping file modifications.")
        return 0

    notes = extract_upstream_notes(upstream_ver) if version_bumped else []
    update_files(new_addon_ver, upstream_ver, upstream_sha, commit_msg, notes)
    write_github_outputs(
        {
            "updated": "true",
            "new_version": new_addon_ver,
            "upstream_version": upstream_ver,
            "upstream_commit": upstream_sha,
        }
    )
    print(f"Updated config.yaml, Dockerfile, and CHANGELOG.md to {new_addon_ver}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
