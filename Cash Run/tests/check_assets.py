"""Validate a Vent Test checkout or extracted pack using the Python standard library."""
import json
import math
import struct
import sys
from pathlib import Path

TESTS = Path(__file__).resolve().parent
COUNTS = {
    "mountainside": (14, 21, 5, 57), "riverside": (8, 12, 0, 30),
    "cliffside": (4, 1, 0, 10), "headquarters": (6, 0, 0, 9),
    "tutorial": (1, 2, 1, 8), "cleanlevel3": (0, 1, 0, 2),
}


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def require(ok, path):
    if not ok:
        raise ValueError(str(path))


def verify(pack):
    root = pack / "Intruder Maps"
    manifest = read(root / "maps.json")
    require(manifest["version"] == "1.0.7-cr7maps1120", "mismatched protocol")
    require([m["id"] for m in manifest["maps"]] == list(COUNTS), "map order")
    for key, expected in COUNTS.items():
        folder = root / "Maps" / key
        data = read(folder / "scene.json")
        probes = read(TESTS / "vents" / (key + ".json"))["tests"]
        ladders = read(folder / "ladders.json")
        lines = read(folder / "zips.json")
        pins = 2 * (len(ladders) + len(lines)) + len(data.get("vent_entries", []))
        counts = len(data.get("vent_ducts", [])), len(ladders), len(lines), pins
        require(counts == expected, (key, counts, expected))
        require(len(probes) == counts[0], (key, "probe coverage"))
        require(len({r["id"] for r in ladders}) == len(ladders), (key, "ladder ids"))
        materials = data["materials"]
        wanted = {"t%d.png" % m["texture"] for m in materials.values() if m["texture"]}
        require(wanted == {p.name for p in folder.glob("t[0-9]*.png")}, (key, "textures"))
        with (folder / "scene.bin").open("rb") as f:
            for _, material, verts, num in data["surfaces"]:
                require(str(material) in materials and verts > 0 and num % 3 == 0, (key, material))
                f.seek(32 * verts, 1)
                indices = f.read(4 * num)
                require(len(indices) == 4 * num and all(i < verts for i, in struct.iter_unpack("<I", indices)), (key, "index"))
            collision = f.read()
            require(len(collision) == 36 * data["triangles"] > 0, (key, "collision size"))
            require(all(math.isfinite(x) for x, in struct.iter_unpack("<f", collision)), (key, "collision coordinates"))
        print("PASS", key, "ducts, ladders, cables, pins", counts)


if __name__ == "__main__":
    verify(Path(sys.argv[1]) if len(sys.argv) > 1 else TESTS.parents[1])
