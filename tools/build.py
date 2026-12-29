"""Makes the folder for the game and the zip for download in build/, from src/.

    python tools/build.py             writes to build/
    python tools/build.py --install   then also copies it into the mod folder of the game (close the game first)
"""
import json
import shutil
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC, OUT, MOD = ROOT / "src", ROOT / "build", "field-free-camera"


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    info = json.loads((SRC / "mod.json").read_text(encoding="utf-8"))
    version = info["version"]
    target = OUT / MOD
    if target.exists():
        shutil.rmtree(target)
    target.mkdir(parents=True)
    for path in sorted(SRC.iterdir()):
        (target / path.name).write_bytes(path.read_text(encoding="utf-8").replace("{VERSION}", version).encode("utf-8"))
    (target / "LICENSE.txt").write_bytes((ROOT / "LICENSE").read_text(encoding="utf-8").encode("utf-8"))
    package = OUT / f"{MOD}-{version}.zip"
    with zipfile.ZipFile(package, "w", zipfile.ZIP_DEFLATED) as z:
        for path in sorted(target.iterdir()):
            z.write(path, path.relative_to(OUT).as_posix())
    print(f"Written: build/{MOD}/ and build/{package.name}")
    if "--install" in sys.argv:
        config = ROOT / "local" / "config.local.json"
        if not config.exists():
            sys.exit('Write { "install_to": "C:/.../~mods/Infinifusion" } to local/config.local.json.')
        folder = Path(json.loads(config.read_text(encoding="utf-8"))["install_to"])
        if not folder.is_dir():
            sys.exit(f"Folder not found: {folder}")
        place = folder / MOD
        for old in place.glob("*") if place.is_dir() else []:       # does not leave files that only the version before had
            if old.is_file() and not (target / old.name).exists():
                old.unlink()
        shutil.copytree(target, place, dirs_exist_ok=True)
        print(f"Copied into the game: {place}")


main()
