"""Validate a Cash Run checkout or extracted pack using the Python standard library."""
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
    "tower": (10, 35, 0, 90), "saloon": (4, 8, 0, 24),
    "house": (3, 1, 0, 8), "professional": (6, 3, 2, 22),
    "trainheist": (0, 3, 0, 6), "gas": (12, 12, 0, 34),
}


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def require(ok, path):
    if not ok:
        raise ValueError(str(path))


WORKSHOP = {"tower", "saloon", "house", "professional", "trainheist", "gas"}


def verify_mechanisms(folder, data, fixture, ladders):
    key = folder.name
    actions = read(folder / "actions.json")
    parts = read(folder / "interactive.json")
    tracks = set(actions["tracks"])
    controls = {str(i) for control in actions["controls"] for i in control["items"]}
    require(controls == tracks and tracks <= set(parts), (key, "mechanism targets"))
    sections = {str(row[0]) for row in data["surfaces"] if row[0] > 0}
    require(sections <= set(parts), (key, "moving surfaces"))
    lids = {str(r["lid"]) for r in ladders if "lid" in r}
    expected_lids = {"572", "2576", "1211", "5125", "5205"} if key == "gas" else set()
    require(lids == expected_lids and lids <= tracks, (key, "ladder covers"))
    doors = {str(i) for i in fixture.get("open_first", [])}
    require(doors <= tracks and len(doors) == (6 if key == "trainheist" else 0), (key, "walk fixtures"))
    with (folder / "interactive.bin").open("rb") as stream:
        for item in sorted(parts.values(), key=lambda part: part["offset"]):
            size = 36 * item["count"]
            require(size >= 0 and item["offset"] == stream.tell(), (key, "mechanism offset"))
            block = stream.read(size)
            require(len(block) == size and all(math.isfinite(x) for x, in struct.iter_unpack("<f", block)),
                    (key, "mechanism collision"))
        require(not stream.read(1), (key, "trailing mechanism bytes"))


def verify(pack):
    root = pack / "Intruder Maps"
    manifest = read(root / "maps.json")
    require(manifest["version"] == "1.0.7-cr13maps1130", "mismatched protocol")
    require([m["id"] for m in manifest["maps"]] == list(COUNTS), "map order")
    for key, expected in COUNTS.items():
        folder = root / "Maps" / key
        data = read(folder / "scene.json")
        fixture = read(TESTS / "vents" / (key + ".json"))
        probes = fixture["tests"]
        ladders = read(folder / "ladders.json")
        lines = read(folder / "zips.json")
        pins = 2 * (len(ladders) + len(lines)) + len(data.get("vent_entries", []))
        counts = len(data.get("vent_ducts", [])), len(ladders), len(lines), pins
        require(counts == expected, (key, counts, expected))
        # Train Heist has three car gangways in place of crawl ducts.
        require(len(probes) == (3 if key == "trainheist" else counts[0]), (key, "probe coverage"))
        if key in WORKSHOP:
            verify_mechanisms(folder, data, fixture, ladders)
        for route in list(probes.values()) + data.get("vent_ducts", []):
            require(len(route) >= 2 and all(len(p) == 3 and all(math.isfinite(x) for x in p) for p in route),
                    (key, "walk coordinates"))
            require(all(a[0] != b[0] or a[2] != b[2] for a, b in zip(route, route[1:])),
                    (key, "zero horizontal length"))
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
