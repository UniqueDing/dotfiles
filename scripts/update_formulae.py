#!/usr/bin/env python3
"""Refresh the three non-MCP binary formulae from stable upstream releases."""
import argparse
import json
from pathlib import Path
import re
import subprocess

from update_casks import checksum, download, version_key

ROOT = Path(__file__).resolve().parents[1] / "Formula"
NAMES = ("clash-party-linux", "racket-linux", "kanata-controller")
VERSION = r"[0-9]+(?:\.[0-9]+)+"
REPOS = {"clash-party-linux": "mihomo-party-org/clash-party",
         "kanata-controller": "UniqueDing/dotfiles"}


def urls(name, version):
    if not re.fullmatch(VERSION, version):
        raise ValueError("invalid stable version")
    if name == "racket-linux":
        return [f"https://download.racket-lang.org/releases/{version}/installers/racket-{version}-x86_64-linux-buster-cs.sh"]
    repo = REPOS[name]
    tag = ("v" if name == "clash-party-linux" else "kanata-controller-v") + version
    base = f"https://github.com/{repo}/releases/download/{tag}/"
    if name == "clash-party-linux":
        return [base + f"clash-party-linux-{version}-{arch}.deb" for arch in ("amd64", "arm64")]
    return [base + f"kanata-controller-{version}-{arch}.tar.gz"
            for arch in ("x86_64-unknown-linux-gnu", "aarch64-apple-darwin")] + [base + "LICENSE"]


def latest(name):
    if name == "racket-linux":
        data = download("https://download.racket-lang.org/version.txt").decode()
        matches = re.findall(r'\(stable "(' + VERSION + r')"\)', data)
        version, = matches
        filename = urls(name, version)[0].rsplit("/", 1)[1]
        page = download(f"https://download.racket-lang.org/releases/{version}/").decode()
        rows = re.findall(r"<tr(?:\s[^>]*)?>.*?</tr>", page, re.S)
        row, = [row for row in rows if f'href="installers/{filename}"' in row]
        digest, = re.findall(r'<span class="checksum">([a-f0-9]{64})</span>', row)
        return version, [(urls(name, version)[0], "sha256:" + digest)]

    repo = REPOS[name]
    if name == "clash-party-linux":
        releases = [json.loads(download(f"https://api.github.com/repos/{repo}/releases/latest"))]
        prefix = "v"
    else:
        releases = []
        for page in range(1, 21):
            batch = json.loads(download(f"https://api.github.com/repos/{repo}/releases?per_page=100&page={page}"))
            if not isinstance(batch, list):
                raise ValueError("invalid release list")
            releases.extend(batch)
            if len(batch) < 100:
                break
        else:
            raise ValueError("release pagination limit exceeded")
        prefix = "kanata-controller-v"
    candidates = []
    for release in releases:
        match = re.fullmatch(re.escape(prefix) + "(" + VERSION + ")", release["tag_name"])
        if match and release["draft"] is False and release["prerelease"] is False:
            candidates.append((version_key(match[1]), match[1], release))
    if not candidates:
        raise ValueError("no stable release")
    _, version, release = max(candidates, key=lambda item: item[0])
    artifacts = []
    for url in urls(name, version):
        filename = url.rsplit("/", 1)[1]
        item, = [item for item in release["assets"] if item["name"] == filename]
        digest = item["digest"]
        if item["browser_download_url"] != url or not isinstance(digest, str) or not re.fullmatch(r"sha256:[a-f0-9]{64}", digest):
            raise ValueError("invalid release asset")
        artifacts.append((url, digest))
    return version, artifacts


def update(path, check):
    name = path.stem
    text = path.read_text()
    # Match only URL/sha pairs, including the optional nounzip continuation.
    pattern = r'(?m)^([ \t]*url ")([^"\n]+)("[^\n]*\n(?:[ \t]+using: :nounzip\n)?(?:  version "[0-9.]+"\n)?[ \t]*sha256 ")([a-f0-9]{64})(")'
    matches = list(re.finditer(pattern, text))
    expected_count = 1 if name == "racket-linux" else (2 if name == "clash-party-linux" else 3)
    if len(matches) != expected_count or len(re.findall(r'(?m)^[ \t]*sha256 "', text)) != expected_count:
        raise ValueError("unexpected formula source layout")
    old_urls = [m[2] for m in matches]
    if name == "racket-linux":
        current, = re.findall(r'(?m)^  version "(' + VERSION + r')"$', text)
    else:
        prefix = "v" if name == "clash-party-linux" else "kanata-controller-v"
        current, = re.findall(r"/releases/download/" + prefix + "(" + VERSION + r")/", old_urls[0])
    if old_urls != urls(name, current):
        raise ValueError("unexpected or inconsistent formula URLs")
    version, artifacts = latest(name)
    if version_key(version) <= version_key(current):
        if version_key(version) == version_key(current) and any(
            m[4] != digest.removeprefix("sha256:") for m, (_, digest) in zip(matches, artifacts)
        ):
            raise ValueError("published digest differs from pinned digest")
        print(f"{name}: current ({current})")
        return
    print(f"{name}: {current} -> {version}")
    if check:
        return
    shas = [checksum(url, digest) for url, digest in artifacts]
    updated = text
    for match, (url, _), sha in reversed(list(zip(matches, artifacts, shas))):
        updated = updated[:match.start()] + match[1] + url + match[3] + sha + match[5] + updated[match.end():]
    if name == "racket-linux":
        updated = updated.replace(f'  version "{current}"', f'  version "{version}"', 1)
    path.write_text(updated)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    failed = 0
    for name in NAMES:
        try:
            update(ROOT / f"{name}.rb", args.check)
        except (OSError, ValueError, KeyError, TypeError, IndexError, subprocess.SubprocessError) as exc:
            failed += 1
            print(f"::error::{name}: formula update failed ({type(exc).__name__}: {exc})")
    if failed:
        raise SystemExit(f"{failed} of {len(NAMES)} formula source checks failed")


if __name__ == "__main__":
    main()
