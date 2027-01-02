"""Discover cask release metadata without executing third-party packaging code."""
import gzip
import json
import re
from html.parser import HTMLParser


_AUR = {
    "epic-games-linux": ("epic-games-launcher-bin", None),
    "awesun-linux": ("sunloginclient", "https://dw.oray.com/sl/linux/awesun_{v}_amd64.deb"),
    "baidunetdisk-linux": ("baidunetdisk-bin", "https://pkg-ant.baidu.com/issue/netdisk/LinuxGuanjia/{v}/baidunetdisk_{v}_amd64.deb"),
    "wpsoffice-cn-linux": ("wps-office-cn", "https://mirrors.163.com/ubuntukylin/pool/partner/wps-office_{v}_amd64.deb"),
    "xunlei-linux": ("xunlei-bin", "https://archive2.kylinos.cn/DEB/KYLIN_DEB/pool/all/com.xunlei.download_{v}_amd64.deb"),
    "wemeet-linux": ("wemeet-bin", None),
    "wechat-linux": ("wechat-universal-bwrap", "https://dldir1v6.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb"),
}
VENDORS = frozenset(_AUR) | {"blender-linux", "qq-linux", "qq-macos", "google-chrome-linux", "vlc-linux"}


class _Links(HTMLParser):
    def __init__(self):
        super().__init__()
        self.urls = []

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            self.urls.extend(value for name, value in attrs if name == "href" and value is not None)


def _field(text, key, pattern):
    values = re.findall(rf"^[ \t]*{key} = ({pattern})[ \t]*$", text, re.M)
    if len(values) != 1:
        raise ValueError(f"missing or ambiguous {key}")
    return values[0]


def vendor_release(stem, fetch):
    """Return version, download URL, published digest and optional Cask URL template."""
    if stem == "qq-macos":
        page = fetch("https://t.me/s/qq_updatelog").decode()
        links = _Links()
        links.feed(page)
        pattern = re.compile(
            r"(https://qqdl\.gtimg\.cn/qqfile/QQNT/[0-9]+\.[0-9]+\.[0-9]+/"
            r"beta/[a-fA-F0-9]{8}/)QQ_v([0-9]+(?:\.[0-9]+){3})\.dmg"
        )
        candidates = []
        for url in links.urls:
            match = pattern.fullmatch(url)
            if match:
                base, version = match.groups()
                candidates.append((tuple(map(int, version.split("."))), version, url, base))
        if not candidates:
            raise ValueError("no QQ macOS beta release found")
        newest = max(item[0] for item in candidates)
        matches = {item[2]: item for item in candidates if item[0] == newest}
        if len(matches) != 1:
            raise ValueError("ambiguous newest QQ macOS beta release")
        _, version, url, base = next(iter(matches.values()))
        return version, url, None, base + "QQ_v#{version}.dmg"

    if stem == "blender-linux":
        base = "https://download.blender.org/release/"
        series = re.findall(r'href="Blender(\d+\.\d+)/"', fetch(base).decode())
        latest = max(series, key=lambda v: tuple(map(int, v.split("."))))
        base += f"Blender{latest}/"
        patches = re.findall(rf'href="blender-{re.escape(latest)}\.(\d+)-linux-x64\.tar\.xz"', fetch(base).decode())
        version = f"{latest}.{max(map(int, patches))}"
        filename = f"blender-{version}-linux-x64.tar.xz"
        sums = fetch(f"{base}blender-{version}.sha256").decode()
        digest, = re.findall(rf"^([a-f0-9]{{64}}) +\*?{re.escape(filename)}$", sums, re.M)
        return version, base + filename, "sha256:" + digest, None

    if stem == "vlc-linux":
        repo = "ivan-hc/VLC-appimage"
        releases = json.loads(fetch(f"https://api.github.com/repos/{repo}/releases?per_page=15"))
        # Ignore the rolling tag and development builds. Snapshot names include
        # the Arch package revision and ArchImage runtime version.
        candidates = {}
        for release in releases:
            tag = release["tag_name"]
            if release["draft"] or release["prerelease"] or not re.fullmatch(r"[0-9]{8}-[0-9]{6}", tag):
                continue
            for asset in release["assets"]:
                if re.fullmatch(r"VLC-media-player_[0-9.]+-[0-9]+-archimage[0-9.]+-x86_64\.AppImage", asset["name"]):
                    candidates[tag] = asset
        tag = max(candidates)
        item = candidates[tag]
        url = f"https://github.com/{repo}/releases/download/{tag}/{item['name']}"
        if item["browser_download_url"] != url or not re.fullmatch(r"sha256:[a-f0-9]{64}", item.get("digest") or ""):
            raise ValueError("unverified VLC snapshot")
        return tag.replace("-", "."), url, item["digest"], url

    if stem == "google-chrome-linux":
        base = "https://dl.google.com/linux/chrome/deb/"
        data = gzip.decompress(fetch(base + "dists/stable/main/binary-amd64/Packages.gz")).decode()
        entry, = [block for block in data.split("\n\n") if block.startswith("Package: google-chrome-stable\n")]
        version, = re.findall(r"^Version: ([0-9]+(?:\.[0-9]+){3}-[0-9]+)$", entry, re.M)
        digest, = re.findall(r"^SHA256: ([a-f0-9]{64})$", entry, re.M)
        filename = f"pool/main/g/google-chrome-stable/google-chrome-stable_{version}_amd64.deb"
        if f"Filename: {filename}" not in entry.splitlines():
            raise ValueError("unexpected Chrome package path")
        return version, base + filename, "sha256:" + digest, None

    if stem == "qq-linux":
        # Flathub tracks the DEB. Tencent publishes the AppImage beside it;
        # the DEB's digest does NOT apply to the AppImage.
        text = fetch("https://raw.githubusercontent.com/flathub/com.qq.QQ/master/com.qq.QQ.yaml").decode()
        matches = re.findall(
            r"^[ \t]*url: (https://qqdl\.gtimg\.cn/qqfile/QQNT/[0-9]+\.[0-9]+\.[0-9]+/beta/[a-f0-9]{8}/)"
            r"linuxqq_([0-9]+\.[0-9]+\.[0-9]+-[0-9]+)_amd64\.deb[ \t]*$", text, re.M)
        if len(matches) != 1:
            raise ValueError("expected one QQ beta amd64 release")
        base, version = matches[0]
        return version, f"{base}linuxqq_{version}_x86_64.AppImage", None, base + "#{filename}"

    package, url = _AUR[stem]
    text = fetch(f"https://aur.archlinux.org/cgit/aur.git/plain/.SRCINFO?h={package}").decode()
    version = _field(text, "pkgver", r"[0-9]+(?:\.[0-9]+){2,3}")
    if stem == "epic-games-linux":
        source = _field(text, "source", r"\S+").split("::")[-1]
        prefix = f"https://content-download-egs.distro.on.epicgames.com/Builds/EGLv2/{version}"
        if not re.fullmatch(re.escape(prefix) + r"%2Bg[a-f0-9]+/Linux/EpicGamesLauncher-x86_64\.deb", source):
            raise ValueError("unexpected Epic Games installer")
        return version, source, "sha256:" + _field(text, "sha256sums", r"[a-f0-9]{64}"), source

    if stem == "wemeet-linux":
        source = _field(text, "source_x86_64", r"\S+").split("::")[-1]
        base, _, filename = source.rpartition("/")
        if not re.fullmatch(r"https://updatecdn\.meeting\.qq\.com/cos/[a-f0-9]{32}", base) or (
            filename != f"TencentMeeting_0300000000_{version}_x86_64_default.publish.deb"
        ):
            raise ValueError("unexpected Tencent Meeting source")
        digest = _field(text, "sha512sums_x86_64", r"[a-f0-9]{128}")
        return version, source, "sha512:" + digest, base + "/#{filename}"

    digest = _field(text, "sha256sums_x86_64", r"[a-f0-9]{64}")
    return version, url.format(v=version), "sha256:" + digest, None
