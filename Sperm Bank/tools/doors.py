"""Collect the uploaded bank's interactive parts, in Godot world coordinates."""
import math

import numpy as np


def build(D, S):
    """Return interaction data and the GameObjects removed from static geometry.

    'moving' is the subset whose render meshes are still needed, grouped by
    GameObject and with vertices in map space. The runtime adds colliders.
    """
    excluded, moving = set(), set()
    leaves, glass, cover = [], [], []
    go = {i: obj for i, obj in D.items() if obj["type"] == "GameObject"}
    tr = {i: D[obj["transform"]] for i, obj in go.items()}

    def oid(comp):
        return comp["m_GameObject"]["m_PathID"]

    def objects(kind):
        return [(oid(c), c) for c in D.values() if c["type"] == kind and
                c.get("m_Enabled", True) and tr[oid(c)]["active"]]

    def components(i, kind):
        return [c for r in go[i]["m_Component"] if
                (c := D.get(r["component"]["m_PathID"], {})).get("type") == kind
                and c.get("m_Enabled", True)]

    def walk(i):
        yield i
        for ref in tr[i]["m_Children"]:
            yield from walk(oid(D[ref["m_PathID"]]))

    def xyz(v):
        return np.array([v[k] for k in "xyz"])

    def vec(v):
        return np.round(v, 6).tolist()

    def basis(i):
        # Reflect world Z only. Keep Unity's local X, Y and Z so collider
        # offsets and hinges stay on the authored side of each door.
        return np.diag([1, 1, -1]) @ np.array(tr[i]["world"])[:3, :]

    def pos(i):
        return vec(basis(i)[:, 3])

    def shape(i, offset, size):
        m = basis(i)
        lengths = np.linalg.norm(m[:, :3], axis=0)
        axes = m[:, :3] / lengths
        return dict(at=vec(m[:, 3] + m[:, :3] @ offset), size=vec(lengths * size),
                    x=vec(axes[:, 0]), y=vec(axes[:, 1]))

    def colliders(i):
        return [shape(i, xyz(c["m_Center"]), xyz(c["m_Size"]))
                for c in components(i, "BoxCollider") if not c["m_IsTrigger"]]

    panes = {i for i, _ in objects("GlassProxy")}
    attached = {}
    for i, door in objects("CustomDoorProxy"):
        hinge = door["doorHinge"]["m_PathID"]
        is_box = "BoxFlap" in go[i]["m_Name"]
        is_vent = "Vent Cover" in go[i]["m_Name"]
        kind = "box" if is_box else "vent" if is_vent else "door"
        excluded.add(i)  # Broad interaction trigger, not a solid door!
        shapes, visuals = [], []
        for j in walk(hinge):
            excluded.add(j)
            if j in panes:
                attached[j] = i
            elif tr[j]["active"]:
                shapes.extend(colliders(j))
                if components(j, "MeshRenderer"):
                    visuals.append(j)
        moving.update(visuals)
        pivot = basis(hinge)[:, 3]
        axis = basis(hinge)[:, 1]
        axis /= np.linalg.norm(axis)
        angle = math.radians(door["maxDoorAngle"]) * (1 if door["reverse"] else -1)
        if is_box:
            # Box hinges run horizontally. Swing up and over the lip.
            grip = np.array(shapes[0]["at"])
            angle = math.copysign(abs(angle), np.cross(axis, grip - pivot)[1])
            normal = np.array([0, 1, 0])
        elif is_vent:
            # The two grille meshes occupy a common .64 m square.
            shapes.append(shape(hinge, [.32, .32, .005], [.64, .64, .024]))
            grip = np.array(shapes[0]["at"])
            normal = np.cross(shapes[0]["x"], shapes[0]["y"])
        else:
            normal = np.cross(shapes[0]["x"], shapes[0]["y"])
            grip = pivot + .80 * np.array(shapes[0]["x"]) - .16 * axis
            grip += normal * np.dot(normal, np.array(shapes[0]["at"]) - pivot)
        delta = xyz(door["slideDistance"]) * [1, 1, -1] if door["slidingDoor"] else np.zeros(3)
        leaves.append(dict(id=i, kind=kind, pair=door["partnerDoor"]["m_PathID"],
                           pivot=vec(pivot), axis=vec(axis), angle=angle, slide=vec(delta),
                           start=door["startOpenPercent"], locked=bool(door["alwaysLock"]),
                           pick=bool(door["canLockPick"]), grip=vec(grip), normal=vec(normal),
                           boxes=shapes, meshes=visuals))

    for i, pane in objects("GlassProxy"):
        excluded.add(i)
        glass.append(dict(shape(i, [0, 0, 0], [1, 1, 1]), id=i, hp=pane["hp"],
                          leaf=attached.get(i, 0)))

    for i, act in objects("Activator"):
        path = tr[i]["path"]
        if "ConcreteBarrier" in path and act["hp"] > 0:
            # IgnoreBullet twins are explosion sensors, not a second slab.
            excluded.add(i)
            if not components(i, "MeshRenderer"):
                continue
            pieces = [j for r in act["objectsToEnable"] if r["m_PathID"]
                      for j in walk(r["m_PathID"]) if components(j, "MeshRenderer")]
            excluded.update(pieces)
            moving.update([i, *pieces])
            cover.append(dict(id=i, boxes=colliders(i), hp=act["hp"], pieces=pieces,
                              remove=[r["m_PathID"] for r in act["objectsToDisable"]]))
        elif "Box/" in path or "TallPlayerBox (" in path:
            # The editor serializes all ten digits in the same place. Choose a
            # repeatable label per carton so they do not flicker over each other.
            options = [r["m_PathID"] for r in act["randomObjectsToEnable"]]
            if options:
                excluded.update(set(options) - {options[(i * 13 + 7) % len(options)]})

    keypad, proxy = objects("KeypadProxy")[0]
    note = D[proxy["myNote"]["m_PathID"]]
    control = D[proxy["myActivator"]["m_PathID"]]
    on = [r["m_PathID"] for r in control["objectsToEnable"]]
    off = [r["m_PathID"] for r in control["objectsToDisable"]]
    panel = next(i for i in on if components(i, "BoxCollider"))
    sound = next(c for obj in on for j in walk(obj) for c in components(j, "AudioSource"))
    green = next(i for i in on if go[i]["m_Name"] == "Green")
    white = next(i for i in off if go[i]["m_Name"] == "White")
    excluded.update(on + off)
    moving.update([panel, green, white])
    garage = dict(panel=panel, shape=colliders(panel)[0], light=pos(on[-1]),
                  alarm=sound["m_audioClip"]["m_PathID"], green=green, white=white,
                  keypad=pos(keypad), note=pos(oid(note)), text=note["message"])
    return dict(moving=sorted(moving), leaves=leaves, glass=glass, cover=cover,
                garage=garage), excluded
