#!/usr/bin/env python3
"""Plan local formula builds and verify Homebrew bottle metadata before publishing."""
import argparse
import hashlib
import json
from pathlib import Path
import re

FORMULAE = Path(__file__).resolve().parents[1] / "Formula"
COMMON = ("basic-memory", "codegraph", "firefox-mcp")
TARGETS = {
    "ubuntu-24.04": ("x86_64_linux", (*COMMON, "boxes-mcp", "computer-use-linux",
                                     "fcitx5", "fcitx5-gtk", "fcitx5-qt")),
    "macos-26": ("arm64_tahoe", (*COMMON, "peekaboo")),
}
BLOCK = re.compile(r"^  bottle do\n.*?^  end\n\n", re.M | re.S)


def strip_bottle(text):
    return BLOCK.sub("", text, count=1)


def marker(source):
    return "    # MCP source: " + hashlib.sha256(source.encode()).hexdigest()


def plan(force=False):
    jobs = []
    for runner, (tag, names) in TARGETS.items():
        pending = []
        for name in names:
            text = (FORMULAE / f"{name}.rb").read_text()
            if force or marker(strip_bottle(text)) not in text.splitlines():
                pending.append(name)
        if pending:
            jobs.append({"runner": runner, "tag": tag, "names": " ".join(pending)})
    return jobs


def package_version(source):
    version, = re.findall(r'^  version "([\d.]+)"$', source, re.M)
    revision = re.search(r"^  revision (\d+)$", source, re.M)
    return version + ("_" + revision[1] if revision else "")


def publish(directory, root_url, jobs):
    if not re.fullmatch(r"https://github\.com/[\w.-]+/[\w.-]+/releases/download/mcp-bottles-[\d-]+", root_url):
        raise ValueError("unexpected bottle release URL")
    expected = {(name, job["tag"]) for job in jobs for name in job["names"].split()}
    assets = set()
    lines = {}
    for path in sorted(directory.glob("*.bottle.json")):
        (full_name, record), = json.loads(path.read_text()).items()
        name = record["formula"]["name"]
        bottle = record["bottle"]
        (tag, item), = bottle["tags"].items()
        if (name, tag) not in expected or full_name != f"uniqueding/dotfiles/{name}":
            raise ValueError(f"unexpected or duplicate bottle: {path.name}")
        expected.remove((name, tag))
        version = package_version((FORMULAE / f"{name}.rb").read_text())
        filename = f"{name}-{version}.{tag}.bottle.tar.gz"
        if (record["formula"]["pkg_version"] != version or item["filename"] != filename
                or bottle["root_url"] != root_url or bottle["rebuild"] != 0):
            raise ValueError(f"wrong version, filename or release URL: {path.name}")
        asset = directory / filename
        with asset.open("rb") as stream:
            sha = hashlib.file_digest(stream, "sha256").hexdigest()
        if sha != item["sha256"]:
            raise ValueError(f"checksum mismatch: {filename}")
        assets.add(asset)
        # Keep Homebrew's relocation decision. Never claim a fixed-prefix
        # bottle can be used in an arbitrary cellar.
        cellar = bottle["cellar"]
        if cellar in ("any", "any_skip_relocation"):
            prefix = f"cellar: :{cellar}, "
        elif cellar == ("/home/linuxbrew/.linuxbrew/Cellar" if tag == "x86_64_linux" else "/opt/homebrew/Cellar"):
            prefix = ""
        else:
            raise ValueError(f"unexpected build cellar: {cellar}")
        lines.setdefault(name, []).append(f'    sha256 {prefix}{tag}: "{sha}"')
    if not assets or expected or assets != set(directory.glob("*.tar.gz")):
        raise ValueError(f"incomplete or unexpected release assets; missing: {sorted(expected)}")
    for name, checksums in lines.items():
        path = FORMULAE / f"{name}.rb"
        source = strip_bottle(path.read_text())
        block = "\n".join(["  bottle do", marker(source), f'    root_url "{root_url}"',
                           *sorted(checksums), "  end", "", ""])
        header, body = source.split("\n\n", 1)
        path.write_text(header + "\n\n" + block + body)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("strip").add_argument("paths", type=Path, nargs="+")
    commands.add_parser("plan").add_argument("--force", action="store_true")
    verify = commands.add_parser("prepare")
    verify.add_argument("directory", type=Path)
    verify.add_argument("root_url")
    verify.add_argument("jobs", type=json.loads)
    args = parser.parse_args()
    if args.command == "strip":
        for path in args.paths:
            path.write_text(strip_bottle(path.read_text()))
    elif args.command == "plan":
        print(json.dumps(plan(args.force)))
    else:
        publish(args.directory, args.root_url, args.jobs)
