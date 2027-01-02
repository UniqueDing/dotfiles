#!/usr/bin/env python3
"""Update fcitx5 and its independently versioned, signed source resources."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

from mcp_bottles import strip_bottle
from update_casks import download, version_key

ROOT = Path(__file__).resolve().parents[1]
FORMULA = ROOT / "Formula/fcitx5.rb"
KEYRING = ROOT / "scripts/keys/fcitx.gpg"
SIGNER = "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9"
NAMES = ("fcitx5", "xcb-imdkit", "fcitx5-rime")
PLUGINS = ("fcitx5-gtk", "fcitx5-qt")
BASE = "https://download.fcitx-im.org/fcitx5"
NUMERIC = r"[0-9]+(?:\.[0-9]+)+"


def latest(name):
    versions = []
    for page in range(1, 101):
        tags = json.loads(download(f"https://api.github.com/repos/fcitx/{name}/tags?per_page=100&page={page}"))
        if not isinstance(tags, list):
            raise ValueError("invalid tags response")
        for tag in tags:
            value = tag["name"]
            if re.fullmatch(NUMERIC, value):
                versions.append(value)
        if len(tags) < 100:
            break
    else:
        raise ValueError("too many tag pages")
    if not versions:
        raise ValueError(f"no numeric tags for {name}")
    return max(versions, key=version_key)


def source_pattern(name):
    top_level = name == "fcitx5" or name in PLUGINS
    prefix = r"^  " if top_level else rf'^  resource "{re.escape(name)}" do\n    '
    version = r'\n  version "(?P<version>' + NUMERIC + r')"' if top_level else ""
    return re.compile(prefix + rf'url "{re.escape(BASE)}/{re.escape(name)}/{re.escape(name)}-'
                      rf'(?P<urlversion>{NUMERIC})\.tar\.zst"' + version +
                      (r'\n  ' if top_level else r'\n    ') +
                      r'sha256 "(?P<sha>[a-f0-9]{64})"$', re.M)


def verified_checksum(name, version):
    url = f"{BASE}/{name}/{name}-{version}.tar.zst"
    with tempfile.TemporaryDirectory() as tmp:
        archive, signature = Path(tmp) / "source", Path(tmp) / "source.sig"
        for remote, local in ((url, archive), (url + ".sig", signature)):
            status = download(remote, "-o", str(local), "-w", "%{http_code}")
            if status != b"200" or not local.stat().st_size:
                raise ValueError("invalid download")
        result = subprocess.run(
            ["gpgv", "--status-fd", "1", "--keyring", str(KEYRING), str(signature), str(archive)],
            check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
        )
        valid = [line.split() for line in result.stdout.splitlines()
                 if line.startswith("[GNUPG:] VALIDSIG ")]
        if len(valid) != 1 or len(valid[0]) < 3 or valid[0][2] != SIGNER:
            raise ValueError("unexpected signature signer")
        with archive.open("rb") as stream:
            return hashlib.file_digest(stream, "sha256").hexdigest()


def update(path=FORMULA, check=False, plugin_paths=()):
    sources = [(path, NAMES)] + [(plugin_path, (name,)) for name, plugin_path in plugin_paths]
    originals = {source_path: source_path.read_text() for source_path, _ in sources}
    matches = {}
    for source_path, names in sources:
        for name in names:
            found = list(source_pattern(name).finditer(originals[source_path]))
            if len(found) != 1:
                raise ValueError(f"unexpected formula format for {name}")
            match = found[0]
            if name in ("fcitx5", *PLUGINS) and match["version"] != match["urlversion"]:
                raise ValueError(f"formula URL/version mismatch for {name}")
            matches[name] = match
    changes = {}
    for name, match in matches.items():
        version = latest(name)
        current = match["urlversion"]
        if version_key(version) > version_key(current):
            changes[name] = version
            print(f"{name}: {current} -> {version}")
        else:
            print(f"{name}: current ({current})")
    if check or not changes:
        return
    hashes = {name: verified_checksum(name, version) for name, version in changes.items()}
    updates = {}
    for source_path, names in sources:
        changed = [name for name in names if name in changes]
        if not changed:
            continue
        text = originals[source_path]
        for name in changed:
            match = matches[name]
            replacement = match.group().replace(match["urlversion"], changes[name]).replace(match["sha"], hashes[name])
            text = text.replace(match.group(), replacement, 1)
        revision = list(re.finditer(r"^  revision (\d+)\n", text, re.M))
        if len(revision) > 1:
            raise ValueError("multiple revisions")
        if names[0] in changes:
            if revision:
                text = text[:revision[0].start()] + text[revision[0].end():]
        elif revision:
            m = revision[0]
            text = text[:m.start()] + f"  revision {int(m[1]) + 1}\n" + text[m.end():]
        else:
            m = source_pattern("fcitx5").search(text)
            text = text[:m.end()] + "\n  revision 1" + text[m.end():]
        updates[source_path] = strip_bottle(text)
    for source_path in updates:
        if source_path.read_text() != originals[source_path]:
            raise ValueError("formula changed during update")
    for source_path, text in updates.items():
        write_formula(source_path, originals[source_path], text)


def write_formula(path, original, text):
    # Write beside the formula so replacement is atomic on the same filesystem.
    temp = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as stream:
            temp = Path(stream.name)
            os.fchmod(stream.fileno(), path.stat().st_mode & 0o777)
            stream.write(text)
        if path.read_text() != original:
            raise ValueError("formula changed during update")
        os.replace(temp, path)
    finally:
        if temp is not None:
            temp.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="report updates without downloading or writing")
    args = parser.parse_args()
    try:
        update(FORMULA, args.check, [(name, ROOT / f"Formula/{name}.rb") for name in PLUGINS])
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        print(f"::error::fcitx5 update failed: {exc}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
