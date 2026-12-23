"""Turn survey.gd floor samples into a small, reviewable candidate table.
Run spread_walk.gd before shipping. The runtime never samples arbitrary floors.
"""
import json
import math
import sys
from pathlib import Path
from functools import lru_cache

@lru_cache(None)
def moving_parts(title):
    # A physics survey only sees the scene as it was on that frame. Leave
    # space for doors to swing and breakable / animated scenery to return.
    root = Path(__file__).resolve().parents[2] / "Intruder Maps"
    maps = json.loads((root / "maps.json").read_text(encoding="utf-8"))["maps"]
    paths = [root / "Maps" / m["id"] / "interactive.json" for m in maps if m["name"] == title]
    if not paths or not paths[0].is_file():
        return []
    blocks = []
    for item in json.loads(paths[0].read_text(encoding="utf-8")).values():
        x, y, z = item["p"]
        kind = item["kind"]
        if kind == "shutter" or (kind == "door" and not item["sliding"]):
            radius = 1.25
            if "low" in item:
                radius = max(radius, *(math.hypot(a - x, b - z)
                             for a in (item["low"][0], item["high"][0])
                             for b in (item["low"][2], item["high"][2])))
            blocks.append(([x-radius, y-1.2, z-radius], [x+radius, y+1.2, z+radius]))
        elif "low" in item:
            lo, hi = item["low"], item["high"]
            if kind == "door":
                axis = 0 if hi[0]-lo[0] > hi[2]-lo[2] else 2
                width = hi[axis] - lo[axis]
                lo[axis] -= width
                hi[axis] += width
            if kind in ("security", "manhole", "blast", "liftgate"):
                lo[1] -= 2
                hi[1] += 2
            blocks.append((lo, hi))
        elif kind == "glass":
            extent = [sum(map(abs, row[:3])) * 0.5 for row in item["m"]]
            blocks.append(([a-b for a,b in zip(item["p"], extent)],
                           [a+b for a,b in zip(item["p"], extent)]))
    return blocks

def filtered(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    title = path.stem.rsplit("_", 2)[0] if path.stem.endswith("_spawnpoints") else path.stem
    parts = moving_parts(title)
    def clear(p):
        x, y, z, heading = p[:4]
        yaw = math.radians(heading)
        for low, high in parts:
            if high[1] < y - 0.15 or low[1] > y + 1.95:
                continue
            for reach in (0, 0.45, 0.9):
                if (low[0] - 0.48 < x + reach*math.sin(yaw) < high[0] + 0.48 and
                        low[2] - 0.48 < z + reach*math.cos(yaw) < high[2] + 0.48):
                    return False
        return True
    if parts:
        data["cells"] = [p for p in data["cells"] if clear(p)]
    return data

def choose(data, name):
    # Limit excursions from the playable routes. Keep the elevated freeway a
    # single choice and avoid committing more players to the one-way zipline.
    seeds = data["existing"]
    radius = 16 if name == "Train Heist" else 13  # Include the central connector.
    cells = [p for p in data["cells"]
             if min(math.dist(p[:3], a) for a in seeds) <= radius
             and not (name == "Sperm Bank" and p[1] > 8)]
    pads = []
    gaps = [min(math.dist(p[:3], a) for a in seeds) for p in cells]
    for _ in range(24):
        if not cells:
            break
        # Tutorial has two very small connected floors. Include more choices
        # in the gaps rather than exhausting its two original clusters.
        threshold = 1.25 if name == "Tutorial" else (2.8 if name in ("Cliffside", "Headquarters", "Pipes") else 4.0)
        if name in ("Train Heist", "Professional"):
            threshold = 2.0
        pool = range(len(cells))
        if name == "Train Heist":
            # Don't let a wide but already occupied aisle crowd out a
            # separate seat bay or vestibule between closed train cars.
            threshold = 1.8
            pool = [i for i in pool if gaps[i] >= threshold]
            if not pool: break
        pivot = max(pool, key=lambda i:
                    gaps[i] + 0.10 * cells[i][4] + 0.12 * cells[i][5])
        if gaps[pivot] < min(2.3, threshold) or (len(pads) >= 16 and gaps[pivot] < threshold):
            break
        x, y, z, angle, _, _ = cells[pivot]
        pads.append((x, y, z, angle))
        for i, p in enumerate(cells):
            gaps[i] = min(gaps[i], math.dist(p[:3], (x, y, z)))
    # Native forward checks found these apparently clear spots obstructed.
    rejected = {"Riverside": {5}, "Headquarters": {14}, "District": {17}, "Sperm Bank": {6}}
    return [p for i, p in enumerate(pads) if i not in rejected.get(name, set())]

def center(d):
    return [sum(axis) / len(axis) for axis in zip(*d["existing"])]

def arena_data(path, bases):
    data = filtered(path)
    # For Workshop maps, merge floor surveyed from each team's entrance
    # after setup barriers were removed. This reaches more rooms indoors.
    if moving_parts(path.stem):
        for base in sorted(bases.glob(path.stem + "_*_spawnpoints.json")):
            data["cells"].extend(filtered(base)["cells"])
    return data

def reserves(folder, arena):
    maps = {p.stem: filtered(p) for p in sorted(folder.glob("*.json"))}
    expected = {f"{p.stem}_{side}_spawnpoints" for p in arena.glob("*.json") for side in ("bandit", "police")}
    if not expected or set(maps) != expected:
        raise ValueError("Run survey.gd -- all bases before baking")
    for name, data in maps.items():
        title,side,_ = name.rsplit("_", 2)
        opposite = "police" if side == "bandit" else "bandit"
        home = center(data)
        away = center(maps[f"{title}_{opposite}_spawnpoints"])
        # On very tight maps extend the team's survey with floor locations
        # reached from the arena routes, still on this side and floor.
        extra = filtered(arena / (title + ".json"))["cells"]
        pads = []
        for candidates in (data["cells"], extra):
            legal = [p for p in candidates if abs(p[1] + 0.10 - home[1]) < 0.65
                     and 3.0 < math.dist(p[:3], home) <= 11.9
                     and (not moving_parts(title) or min(math.dist(p[:3], q) for q in data["existing"]) > 1.5)
                     and math.dist(p[:3], home) + 1.2 < math.dist(p[:3], away)]
            while legal and len(pads) < 4:
                def distance(p):
                    return min([math.dist(p[:3], q[:3]) for q in pads] + [math.dist(p[:3], home)])
                pivot = max(legal, key=lambda p: distance(p) + 0.2*p[4] + 0.25*p[5])
                if distance(pivot) < 2.6:
                    break
                pads.append(pivot[:4])
        print(name, len(pads), round(max([math.dist(home,p[:3]) for p in pads] or [0]), 1))
        yield name, pads

def main(folder, bases):
    result = ["extends RefCounted", "", "# Surveyed floor X/Y/Z and heading in degrees. Recheck with spread_walk.gd.",
              "const PADS := {"]
    for path in sorted(folder.glob("*.json")):
        data = arena_data(path, bases)
        pads = choose(data, path.stem)
        print(path.stem, len(pads))
        result.append('\t"' + path.stem + '": [')
        for x, y, z, angle in pads:
            result.append(f"\t\tVector4({x:.3f}, {y:.3f}, {z:.3f}, {angle}),")
        result.append("\t],")
    result.append("}")
    result.extend(["", "# Reinforcements by physical base. Hostage rescue swaps the groups.", "const RESERVES := {"])
    for name, pads in reserves(bases, folder):
        result.append('\t"' + name + '": [')
        for x, y, z, angle in pads:
            result.append(f"\t\tVector4({x:.3f}, {y:.3f}, {z:.3f}, {angle}),")
        result.append("\t],")
    result.append("}")
    out = Path(__file__).resolve().parents[1] / "mod" / "spread_starts.gd"
    out.write_text("\n".join(result) + "\n", encoding="utf-8", newline="\n")

if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
