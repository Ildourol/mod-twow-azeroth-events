"""Create and verify local Azeroth Events source and addon release candidates."""

import hashlib
import json
import re
import tempfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "release"
ADDON = ROOT / "addon/AzerothEvents"
CORE_REVISIONS = {
    "1181dev": "a4972d9a8e4e6a6233cf7292becb6997e3335aa5",
    "origin/main": "48cb227f2cb698920dc2f60eeadd6546243eb75e",
}


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def archive(path, files):
    with ZipFile(path, "w") as bundle:
        for name, source in sorted(files.items()):
            data = source.read_bytes()
            if data.startswith(b"\xef\xbb\xbf"):
                raise ValueError(f"Unexpected UTF-8 BOM in {source.relative_to(ROOT)}")
            data.decode("utf-8")
            info = ZipInfo(name, (1980, 1, 1, 0, 0, 0))
            info.external_attr = 0o100644 << 16
            bundle.writestr(info, data, compress_type=ZIP_DEFLATED)
    with ZipFile(path) as bundle, tempfile.TemporaryDirectory(dir=OUTPUT) as scratch:
        if bundle.testzip() is not None or bundle.namelist() != sorted(files):
            raise ValueError(f"Bad archive structure in {path.name}")
        bundle.extractall(scratch)
        for name, source in files.items():
            if sha256(Path(scratch) / name) != sha256(source):
                raise ValueError(f"Extracted file mismatch: {name}")


def main():
    toc = ADDON / "AzerothEvents.toc"
    text = toc.read_text(encoding="utf-8")
    version = re.search(r"^## Version: (\d+\.\d+\.\d+)$", text, re.M)[1]
    candidate = version + "-rc.1"
    names = [line.strip() for line in text.splitlines() if line.strip() and not line.startswith("#")]
    if not names or any(not re.fullmatch(r"[A-Za-z0-9_]+\.lua", name) for name in names):
        raise ValueError("The TOC contains an unexpected component")
    addon_files = {f"AzerothEvents/{file.name}": file for file in [toc, *(ADDON / name for name in names)]}
    addon_files["AzerothEvents/LICENSE"] = ROOT / "LICENSE"
    docs = [path for path in (ROOT / "docs").glob("*.md")]
    server_sources = [
        *(ROOT / name for name in ("README.md", "CHANGELOG.md", "SECURITY.md", "LICENSE")),
        ROOT / "conf/mod-twow-azeroth-events.conf.dist",
        *(ROOT / "src").glob("*.cpp"), *(ROOT / "src").glob("*.h"), *docs,
        ROOT / "docs/event_catalogue_data.json", ROOT / "scripts/audit_events.py",
        *(source for source in addon_files.values() if source.parent == ADDON),
    ]
    module_files = {f"mod-twow-azeroth-events/{source.relative_to(ROOT).as_posix()}": source for source in server_sources}
    OUTPUT.mkdir(exist_ok=True)
    paths = [OUTPUT / f"mod-twow-azeroth-events-{candidate}-source.zip", OUTPUT / f"AzerothEvents-{candidate}.zip"]
    archive(paths[0], module_files)
    archive(paths[1], addon_files)
    checksums = {path.name: sha256(path) for path in paths}
    manifest = {
        "version": candidate, "addonTocVersion": version, "protocol": 2, "legacyProtocol": 1,
        "clientInterface": 11200, "coreRevisions": CORE_REVISIONS, "artifacts": checksums,
        "distribution": "Local source and addon candidates. See release notes for validation status.",
    }
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    checksums["manifest.json"] = sha256(OUTPUT / "manifest.json")
    (OUTPUT / "SHA256SUMS.txt").write_text("".join(f"{digest}  {name}\n" for name, digest in checksums.items()),
                                          encoding="utf-8")
    for path in paths:
        print(f"Verified {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
