#!/usr/bin/env python3
"""Run against the disposable dotfiles/ci tap, never the user's installed casks."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile

from vendor_casks import VENDORS, vendor_release

ROOT = Path(__file__).resolve().parents[1] / "Casks"
TAP = "dotfiles/ci"


def brew(*args):
    return subprocess.check_output(["brew", *args], text=True, timeout=600)


def download(url, *options):
    return subprocess.check_output([
        "curl", "-fsSL", "--proto", "=https", "--retry", "2", "--retry-all-errors", "--max-time", "300",
        "--max-filesize", str(2**31 if options else 20 * 1024**2), *options, url,
    ], timeout=930)


def version_key(version, name=None):
    if name == "jellyfin-desktop-linux":
        match = re.fullmatch(r"([0-9]+\.[0-9]+\.[0-9]+)(?:-pre([0-9]+))?", version)
        if not match:
            raise ValueError("unexpected Jellyfin version")
        return (*map(int, match[1].split(".")), match[2] is None, int(match[2] or 0))
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+(?:-[0-9]+)?", version):
        raise ValueError("unexpected version")
    return tuple(map(int, re.split(r"[.-]", version)))


def published_digest(url):
    if url.startswith("https://github.com/"):
        repo, asset = url.removeprefix("https://github.com/").split("/releases/download/")
        tag, filename = asset.split("/")
        release = json.loads(download(f"https://api.github.com/repos/{repo}/releases/tags/{tag}"))
        jellyfin_preview = repo == "jellyfin/jellyfin-desktop" and re.fullmatch(r"v\d+\.\d+\.\d+-pre\d+", tag)
        if release["draft"] or (release["prerelease"] and not jellyfin_preview):
            raise ValueError("not a stable release")
        item, = [a for a in release["assets"] if a["name"] == filename and a["browser_download_url"] == url]
        return item.get("digest")
    if url.startswith("https://download-installer.cdn.mozilla.net/pub/"):
        base, path = url.split("/linux-x86_64/")
        lines = download(base + "/SHA512SUMS").decode().splitlines()
        digest, = [line.split()[0] for line in lines if line.split()[1:] == ["linux-x86_64/" + path]]
        return "sha512:" + digest
    raise ValueError("unrecognized download host")


def checksum(url, expected):
    with tempfile.TemporaryDirectory() as temp:
        file = Path(temp) / "payload"
        status = download(url, "-o", str(file), "-w", "%{http_code}")
        with file.open("rb") as stream:
            prefix = stream.read(512).lstrip().lower()
            if status != b"200" or not prefix or prefix.startswith((b"<html", b"<!doctype")):
                raise ValueError("invalid payload")
            stream.seek(0)
            sha = hashlib.file_digest(stream, "sha256").hexdigest()
            if expected and expected != "sha256:" + sha:
                stream.seek(0)
                if expected != "sha512:" + hashlib.file_digest(stream, "sha512").hexdigest():
                    raise ValueError("published checksum mismatch")
            return sha


def linux_copy(text):
    # Brew 7 defaults to macOS for a top-level version, even with depends_on :linux.
    return re.sub(r'^  (version "[^"]+")\n  (sha256 "[a-f0-9]{64}")$',
                  r'  on_linux do\n    \1\n    \2\n  end', text, count=1, flags=re.M)


def update(path, check):
    name = path.stem
    token = f"{TAP}/{name}"
    original = path.read_text()
    if original != (ROOT / path.name).read_text():
        raise ValueError("tap copy differs from checkout")
    current, = re.findall(r'^  version "([^"]+)"$', original, re.M)
    template = None
    if name in VENDORS:
        version, expected_url, digest, template = vendor_release(name, download)
    else:
        result, = json.loads(brew("livecheck", "--cask", "--json", token))
        if result.get("status") or not result.get("version"):
            raise ValueError("livecheck returned no version")
        version = result["version"]["latest"]
    if version_key(version, name) <= version_key(current, name):
        print(f"{name}: current ({current})")
        return
    print(f"{name}: {current} -> {version}")
    if check:
        return

    # Ask Brew to expand Ruby interpolation in the scratch copy only.
    base = original
    if template:
        base = re.sub(r'^  url ".*"$', f'  url "{template}"', base, count=1, flags=re.M)
    candidate = base.replace(f'  version "{current}"', f'  version "{version}"', 1)
    if name == "qq-macos":
        # Discovery runs on Linux. The macOS install job checks the signed app.
        if template.replace("#{version}", version) != expected_url:
            raise ValueError("QQ macOS URL mismatch")
        old_sha, = re.findall(r'^  sha256 "([a-f0-9]{64})"$', original, re.M)
        sha = checksum(expected_url, digest)
        (ROOT / path.name).write_text(candidate.replace(old_sha, sha, 1))
        return
    path.write_text(candidate)
    info, = json.loads(brew("info", "--cask", "--json=v2", token))["casks"]
    url = info["url"]
    if name in VENDORS:
        if url != expected_url:
            raise ValueError("vendor URL mismatch")
    else:
        digest = published_digest(url)
    sha = checksum(url, digest)
    path.write_text(linux_copy(base))
    brew("bump-cask-pr", "--write-only", "--no-style", "--no-audit",
         f"--version-linux-intel={version}", f"--sha256={sha}", token)
    expected = candidate.replace(f'  sha256 "{info["sha256"]}"', f'  sha256 "{sha}"', 1)
    if path.read_text() != linux_copy(expected) or not re.search(rf'^  sha256 "{sha}"$', expected, re.M):
        raise ValueError("unexpected bump output")
    (ROOT / path.name).write_text(expected)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("casks", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.casks.resolve() == ROOT.resolve() or args.casks.resolve() != (
        Path(brew("--repository", TAP).strip()) / "Casks"
    ).resolve():
        parser.error("expected a disposable dotfiles/ci tap")
    failed = []
    for cask in sorted(ROOT.glob("*.rb")):
        try:
            update(args.casks / cask.name, args.check)
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
            failed.append(cask.stem)
            print(f"::error::{cask.stem}: update failed ({type(exc).__name__})")
    if failed:
        print("Incomplete cask check: " + ", ".join(failed))
    return int(bool(failed))


if __name__ == "__main__":
    raise SystemExit(main())
