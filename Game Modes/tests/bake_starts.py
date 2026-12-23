"""Turn survey.gd floor samples into a small, reviewable candidate table.
Run spread_walk.gd before shipping. The runtime never samples arbitrary floors.
"""
import json
import math
import sys
from pathlib import Path

def choose(data, name):
    # Limit excursions from the playable routes. Keep the elevated freeway a
    # single choice and avoid committing more players to the one-way zipline.
    seeds = data["existing"]
    cells = [p for p in data["cells"]
             if min(math.dist(p[:3], a) for a in seeds) <= 13
             and not (name == "Sperm Bank" and p[1] > 8)]
    pads = []
    gaps = [min(math.dist(p[:3], a) for a in seeds) for p in cells]
    for _ in range(24):
        if not cells:
            break
        pivot = max(range(len(cells)), key=lambda i:
                    gaps[i] + 0.10 * cells[i][4] + 0.12 * cells[i][5])
        # Tutorial has two very small connected floors. Include more choices
        # in the gaps rather than exhausting its two original clusters.
        threshold = 1.25 if name == "Tutorial" else (2.8 if name in ("Cliffside", "Headquarters", "Pipes") else 4.0)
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

def reserves(folder, arena):
    maps = {p.stem: json.loads(p.read_text()) for p in sorted(folder.glob("*.json"))}
    if len(maps) != 22:
        raise ValueError("Run survey.gd -- all bases before baking")
    for name, data in maps.items():
        title,side,_ = name.rsplit("_", 2)
        opposite = "police" if side == "bandit" else "bandit"
        home = center(data)
        away = center(maps[f"{title}_{opposite}_spawnpoints"])
        # On very tight maps extend the team's survey with floor locations
        # reached from the arena routes, still on this side and floor.
        extra = json.loads((arena / (title + ".json")).read_text())["cells"]
        pads = []
        for candidates in (data["cells"], extra):
            legal = [p for p in candidates if abs(p[1] + 0.10 - home[1]) < 0.65
                     and 3.0 < math.dist(p[:3], home) <= 11.9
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
        data = json.loads(path.read_text(encoding="utf-8"))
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
