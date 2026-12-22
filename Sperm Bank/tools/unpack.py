"""Parse the supplied Workshop bundle locally. No Unity scripts are executed."""
from pathlib import Path
import sys, json
from collections import defaultdict
import numpy as np
from scipy.spatial.transform import Rotation
import UnityPy
from UnityPy.helpers.MeshHelper import MeshHandler

def xyz(v):
    return [v[k] for k in "xyz"]

def read_scene(env, out):
    records, shared, names = {}, {}, {}
    for obj in env.objects:
        t = obj.type.name
        if t == "MonoScript":
            names[obj.path_id] = obj.peek_name()
        if t in ("Mesh", "AnimationClip", "ParticleSystem", "ParticleSystemRenderer",
                 "Texture2D", "Cubemap", "Shader", "LightProbes", "PreloadData",
                 "AssetBundle", "AnimatorController", "Avatar", "Sprite"):
            continue
        a = obj.read_typetree()
        a["type"] = t
        (shared if obj.assets_file.name.endswith(".sharedAssets") else records)[obj.path_id] = a
    for table in (shared, records):
        for a in table.values():
            if a["type"] == "MonoBehaviour":
                a["type"] = names.get(a["m_Script"]["m_PathID"], "Unknown")
    def transform(k):
        if not k:
            return np.eye(4), True, ""
        t = records[k]
        if "world" in t:
            return np.array(t["world"]), t["active"], t["path"]
        parent, enabled, path = transform(t["m_Father"]["m_PathID"])
        a = records[t["m_GameObject"]["m_PathID"]]
        m = np.eye(4)
        q = t["m_LocalRotation"]
        m[:3,:3] = Rotation.from_quat([q[c] for c in "xyzw"]).as_matrix() @ np.diag(xyz(t["m_LocalScale"]))
        m[:3,3] = xyz(t["m_LocalPosition"])
        w = parent @ m
        t["world"] = w.tolist()
        t["active"] = bool(enabled and a["m_IsActive"])
        t["path"] = path + "/" + a["m_Name"]
        a["transform"] = k
        return w, t["active"], t["path"]
    for k,t in records.items():
        if t["type"] == "Transform":
            transform(k)
    for name,table in [("scene",records),("shared",shared)]:
        (out/(name+".json")).write_text(json.dumps(table,default=lambda v:list(v)),encoding="utf8")

def resources(env, out):
    meta = {}
    for o in env.objects:
        kind = o.type.name
        if kind not in ("Mesh","Texture2D","AudioClip"): continue
        item = o.read()
        key = str(o.path_id)
        info = meta[key] = {"name":item.m_Name,"type":kind}
        if kind=="Mesh":
            h = MeshHandler(item)
            h.process()
            attrs = {"v":h.m_Vertices, "n":h.m_Normals,"uv":h.m_UV0,"uv2":h.m_UV1,"color":h.m_Colors}
            arrays = {k:np.asarray(a,dtype=np.float32) for k,a in attrs.items() if a is not None and len(a)}
            groups = h.get_triangles()
            arrays.update({"i%d"%i:np.asarray(idx, dtype=np.int32) for i,idx in enumerate(groups)})
            np.savez(out/("mesh"+key+".npz"), **arrays)
            info.update(count=len(groups), size=len(arrays["v"]))
        elif kind=="Texture2D":
            info.update(w=item.m_Width,h=item.m_Height,fmt=item.m_TextureFormat)
            # Lighting is rebuilt with Godot lights, without the Unity HDR bake.
            if item.m_Name.startswith("Lightmap-") and item.m_TextureFormat == 24:
                continue
            try: item.image.save(out/("t"+key+".png"),compress_level=1)
            except Exception as e: print("Texture error",key,str(e))
        else:
            info.update(seconds=item.m_Length)
            try:
                for ext, blob in item.samples.items():
                    suffix = Path(ext).suffix
                    (out/("a"+key+suffix)).write_bytes(blob)
                    info.update(suffix=suffix)
            except Exception as e: print("Clip error",key,str(e))
    (out/"meta.json").write_text(json.dumps(meta),encoding="utf8")

if __name__ == "__main__":
    cache = Path(sys.argv[2])
    cache.mkdir(exist_ok=True, parents=True)
    bundle = UnityPy.load(sys.argv[1])
    read_scene(bundle,cache)
    print("Scene decoded",flush=True)
    resources(bundle,cache)
    print("Resources decoded", flush=True)
