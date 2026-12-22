"""Verify this Workshop revision, convert it locally and check all outputs."""
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import winreg
from importlib.metadata import PackageNotFoundError, version

ROOT = Path(__file__).resolve().parent.parent
MAP_SHA = "38D43E340A52AE3DDA514F109272788295F90A853D475467A36390B3E31E0ACD"
ITEM = Path("steamapps/workshop/content/518150/3125601941/map.ilfw")


def digest(file):
    with file.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest().upper()


def libraries():
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
            steam = Path(winreg.QueryValueEx(key, "SteamPath")[0])
        yield steam
        text = (steam / "steamapps/libraryfolders.vdf").read_text(encoding="utf-8-sig")
        for folder in re.findall(r'(?im)^\s*"path"\s+"([^"]+)"', text):
            yield Path(folder.replace("\\\\", "\\"))
    except OSError:
        return


def find_source():
    if len(sys.argv) > 2:
        raise ValueError("Drag only the subscribed map.ilfw onto Prepare Map.cmd.")
    options = [Path(sys.argv[1])] if len(sys.argv) == 2 else [d / ITEM for d in libraries()]
    found = False
    for file in options:
        if file.is_file():
            found = True
            if digest(file) == MAP_SHA:
                return file.resolve()
    if found:
        raise ValueError("The Workshop file is a different revision. This release cannot use it.")
    raise FileNotFoundError(f"Workshop map not found. Subscribe and wait for Steam, or drag {ITEM} onto Prepare Map.cmd.")


def verify(folder):
    index = json.loads((ROOT / "cache.json").read_text(encoding="utf-8-sig"))
    if len(index) != 106:
        raise ValueError("Incomplete cache index. Extract a clean copy of this release.")
    for name, expected in index.items():
        if not re.fullmatch(r"[a-zA-Z0-9_-]+\.(?:json|bin|png|wav)", name):
            raise ValueError("Unexpected cache filename.")
        path = folder / name
        if not path.is_file() or digest(path) != expected:
            raise ValueError(f"Map verification failed for {name}. See the troubleshooting section in README.md.")
    print(f"Verified all {len(index)} map files.", flush=True)


def main():
    if sys.version_info[:2] != (3, 12) or struct.calcsize("P") != 8:
        raise ValueError("Use the 64-bit version of Python 3.12.")
    target = ROOT / "Local"
    if target.exists():
        verify(target)
        return 0
    source = find_source()
    for pin in (ROOT / "requirements.txt").read_text(encoding="utf-8").splitlines():
        if not pin.strip() or pin.startswith("#"):
            continue
        name, required = pin.strip().split("==")
        try:
            if version(name) == required:
                continue
        except PackageNotFoundError:
            pass
        print("This build requires the conversion packages listed in requirements.txt.")
        return 3
    print("Building from your local Workshop file. Keep this window open.", flush=True)
    with tempfile.TemporaryDirectory(prefix=".map-build-", dir=ROOT) as tmp:
        raw = Path(tmp) / "data"
        out = Path(tmp) / "cache"
        for script, src, dst in [("unpack.py", source, raw), ("pack.py", raw, out)]:
            subprocess.run([sys.executable, "-B", "-X", "utf8", ROOT / "tools" / script, src, dst],
                           check=True, cwd=ROOT)
        verify(out)
        out.rename(target)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        print(f"Setup stopped. {error}", file=sys.stderr)
        sys.exit(1)
