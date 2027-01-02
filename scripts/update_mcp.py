#!/usr/bin/env python3
"""Refresh pinned MCP sources for review, without running package code."""
import argparse
import base64
import json
from pathlib import Path
import re
import subprocess

from mcp_bottles import strip_bottle
from update_casks import checksum, download, version_key

ROOT = Path(__file__).resolve().parents[1] / "Formula"
NPM = {
    "boxes-mcp": "boxes-mcp",
    "codegraph": "@colbymchenry/codegraph",
    "computer-use-linux": "@agent-sh/computer-use-linux",
    "firefox-mcp": "@mozilla/firefox-mcp",
    "peekaboo": "@steipete/peekaboo",
}


def latest(name, old_url):
    if name in NPM:
        package = NPM[name]
        base = "https://registry.npmjs.org/" + package
        data = json.loads(download(base + "/latest"))
        version, dist = data["version"], data["dist"]
        filename = package.rsplit("/", 1)[-1]
        url = f"{base}/-/{filename}-{version}.tgz"
        if data["name"] != package or dist["tarball"] != url:
            raise ValueError("unexpected npm tarball")
        algorithm, encoded = dist["integrity"].split("-", 1)
        digest = base64.b64decode(encoded, validate=True)
        if algorithm != "sha512" or len(digest) != 64:
            raise ValueError("expected npm SHA-512")
        return version, url, "sha512:" + digest.hex()

    if name == "basic-memory":
        data = json.loads(download("https://pypi.org/pypi/basic-memory/json"))
        version = data["info"]["version"]
        suffix = "-py3-none-any.whl" if old_url.endswith(".whl") else ".tar.gz"
        item, = [item for item in data["urls"] if not item["yanked"]
                 and item["filename"] == f"basic_memory-{version}{suffix}"]
        url = item["url"]
        if not re.fullmatch(r"https://files\.pythonhosted\.org/packages/[a-f0-9/]+/" +
                            re.escape(item["filename"]), url):
            raise ValueError("unexpected PyPI artifact")
        return version, url, "sha256:" + item["digests"]["sha256"]

    raise ValueError(f"unknown MCP package: {name}")


def computer_assets(text, version):
    repo = "agent-sh/computer-use-linux"
    release = json.loads(download(f"https://api.github.com/repos/{repo}/releases/tags/v{version}"))
    if release["draft"] or release["prerelease"] or release["tag_name"] != f"v{version}":
        raise ValueError("unexpected Computer Use release")
    for arch in ("x86_64", "aarch64"):
        for suffix in ("", "-cosmic", "-indicator"):
            name = f"computer-use-linux{suffix}-{arch}-unknown-linux-gnu"
            item, = [a for a in release["assets"] if a["name"] == name]
            url = f"https://github.com/{repo}/releases/download/v{version}/{name}"
            if item["browser_download_url"] != url or not re.fullmatch("sha256:[a-f0-9]{64}", item.get("digest") or ""):
                raise ValueError(f"unverified asset: {name}")
            digest = item["digest"].removeprefix("sha256:")
            text, count = re.subn(rf'"{name}" => "[a-f0-9]{{64}}"', f'"{name}" => "{digest}"', text)
            if count != 1:
                raise ValueError(f"unexpected pin count: {name}")
    return text


def update(path, check):
    text = path.read_text()
    current, = re.findall(r'^  version "([^"]+)"$', text, re.M)
    old_url, = re.findall(r'^  url "([^"]+)"', text, re.M)
    old_sha, = re.findall(r'^  sha256 "([a-f0-9]{64})"$', text, re.M)
    version, url, digest = latest(path.stem, old_url)
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("not a stable release")
    if path.stem == "computer-use-linux" and version_key(version) >= version_key(current):
        pinned = computer_assets(text, version)
        if current == version and pinned != text:
            raise ValueError("Computer Use asset digest changed without a new version")
        text = pinned
    if version_key(version) <= version_key(current):
        print(f"{path.stem}: current ({current})")
        return
    print(f"{path.stem}: {current} -> {version}")
    if check:
        return
    sha = checksum(url, digest)
    updated = strip_bottle(text).replace(f'  url "{old_url}"', f'  url "{url}"', 1)
    updated = re.sub(r"^  revision \d+\n", "", updated, count=1, flags=re.M)
    updated = updated.replace(f'  version "{current}"', f'  version "{version}"', 1)
    path.write_text(updated.replace(f'  sha256 "{old_sha}"', f'  sha256 "{sha}"', 1))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    failed = 0
    names = (*NPM, "basic-memory")
    for name in names:
        try:
            update(ROOT / f"{name}.rb", args.check)
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
            failed += 1
            print(f"::error::{name}: MCP update failed ({type(exc).__name__})")
    if failed:
        raise SystemExit(f"{failed} of {len(names)} MCP source checks failed")


if __name__ == "__main__":
    main()
