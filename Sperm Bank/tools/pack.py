"""Build a local runtime cache from the decoded, user-supplied scene."""
from pathlib import Path
from collections import defaultdict
from functools import lru_cache
import sys, math, shutil, json, re
import numpy as np
from PIL import Image

raw, out = map(Path,sys.argv[1:3])
out.mkdir(parents=True,exist_ok=True)
def load(name):
    return {int(k):v for k,v in json.loads((raw/(name+".json")).read_text("utf8")).items()}
D,S,M = map(load, ("scene","shared","meta"))
def xyz(p): return np.array([p[k] for k in "xyz"])
def go(c): return c["m_GameObject"]["m_PathID"]
def tr(i): return D[D[i]["transform"]]
def components(t): return (c for c in D.values() if c['type']==t)
mirror = np.diag([1.,1.,-1.,1.])
def world(i): return mirror @ np.array(tr(i)["world"])
def pos(i): return world(i)[:3,3].round(5).tolist()
def norm(a): return a/np.maximum(1e-9,np.linalg.norm(a,axis=-1,keepdims=True))

def primitive(key):
    # Unity built-in quad, plane, box and simple round proxies.
    if key in (10202,10206,10208):
        corners=[]
        for axis in range(3):
            for sign in [-1,1]:
                face=np.zeros((4,3))
                face[:,axis]=sign
                face[:,(axis+1)%3]=[-1,1,1,-1]
                face[:,(axis+2)%3]=np.array([-1,-1,1,1])*sign
                corners.append(face*.5)
        v=np.vstack(corners)
        n=np.repeat(np.eye(3),8,axis=0)*np.tile([-1]*4+[1]*4,3)[:,None]
        uv=np.tile([[0,0],[1,0],[1,1],[0,1]],(6,1))
        ids=np.vstack([np.array([[0,1,2],[2,3,0]])+i*4 for i in range(6)])
    else:
        v=np.array([[-.5,-.5,0],[.5,-.5,0],[.5,.5,0],[-.5,.5,0]])
        n=np.tile([0.,0.,-1.],(4,1))
        if key==10209:
            v=v[:,[0,2,1]]*10
            n=np.tile([0.,1.,0.],(4,1))
        uv=np.array([[0.,0.],[1.,0.],[1.,1.],[0.,1.]])
        ids=np.array([[0,2,1],[2,0,3]])
    return dict(v=v,n=n,uv=uv,i0=ids)

@lru_cache(None)
def mesh(i):
    if i>=10000: return primitive(i)
    with np.load(raw/f"mesh{i}.npz") as f: return dict(f)
def points(a,m): return a[:,:3]@m[:3,:3].T + m[:3,3]
def aligned(c):
    i=go(c)
    mat=world(i)
    if 'm_Center' in c: mat[:3,3]=points(xyz(c["m_Center"])[None,:],mat)[0]
    if c['type']=='BoxCollider': mat[:3,:3] *= xyz(c["m_Size"])
    if c['type']=='CapsuleCollider':
        size=np.full(3,c['m_Radius']*2);size[c['m_Direction']]=c['m_Height']
        mat[:3,:3] *= size
    return mat

def materials(used):
    result={}
    for k in sorted(used):
        m=S.get(k,S[11]); props=m['m_SavedProperties']
        texs=dict(props['m_TexEnvs'])
        tex=texs.get('_MainTex') or texs.get('_Tex1')
        colors=dict(props['m_Colors'])
        color=colors.get('_Color',dict(r=1,g=1,b=1,a=1))
        emission=colors.get('_EmissionColor',dict(r=0,g=0,b=0,a=0))
        tid=tex['m_Texture']['m_PathID'] if tex else 0
        if tid and (raw/f't{tid}.png').exists(): texture(tid)
        else: tid=0
        result[k]=dict(name=m['m_Name'],texture=tid,color=[color[x] for x in 'rgba'],
            glow=[emission[x] for x in 'rgb'],alpha=dict(m['stringTagMap']).get('RenderType',''),
            scale=[tex['m_Scale'][a] for a in 'xy'] if tex else [1,1],
            offset=[tex['m_Offset'][a] for a in 'xy'] if tex else [0,0])
    return result

@lru_cache(None)
def texture(tid):
    f=f't{tid}.png'
    if (out/f).is_file():return
    with Image.open(raw/f) as im:
        if max(im.size)>1536:
            im.thumbnail((1536,1536),Image.Resampling.LANCZOS)
            im.save(out/f,compress_level=2)
        else: shutil.copyfile(raw/f,out/f)

def panorama():
    if (out/'sky-v2.png').exists(): return
    # Reproject the six faces of the supplied Unity sky into a Godot panorama.
    faces = {k:np.asarray(Image.open(raw/f't{k}.png').convert("RGB")) for k in (315,220,250,319,316,226)}
    w,h=3072,1536
    pixels=np.zeros((h,w,3),np.uint8)
    for row in range(0,h,128):
        latitude=np.pi*(.5-(np.arange(row,row+128)+.5)/h)[:,None]
        longitude=2*np.pi*(np.arange(w)+.5)/w
        x=np.cos(latitude)*np.sin(longitude)
        z=np.cos(latitude)*np.cos(longitude)
        y=np.broadcast_to(np.sin(latitude),x.shape)
        peak=np.maximum(np.maximum(abs(x),abs(y)),abs(z))
        for k,s,u,v in [(250,z,x,-y),(315,-z,-x,-y),(319,x,-z,-y),(316,-x,z,-y),(226,y,x,z),(220,-y,x,-z)]:
            mask=s==peak
            f=faces[k]
            def idx(a,n): return np.clip(((a[mask]/peak[mask]+1)*n/2).astype(int),0,n-1)
            pixels[row:row+128][mask]=f[idx(v,len(f)),idx(u,f.shape[1])]
    Image.fromarray(pixels).save(out/'sky-v2.png',compress_level=1)

def build():
    result={}
    import doors
    result['doors'],exclude=doors.build(D,S)
    fan=go(D[3490])
    movable=set(map(int,result['doors'].get('moving',[])))|{fan,1422,1314}
    result['fan']=fan
    for tag in ('PickupProxy','LadderVolume','BriefcaseProxy','GoalPointProxy','DamageZone','HideOnStart','NoteProxy'):
        exclude.update(go(c) for c in components(tag))
    def visible(i):
        t=tr(i)
        return t['active'] and i not in exclude and not re.search(r'/(Start|End)$|/Random(Item|Gun)Pickup|/!!_INVISIBLE_WALLS|/!!!level_settings|/boxAntiClipPlane|/fan_hitbocx',t['path'])
    filters={go(c):c['m_Mesh']['m_PathID'] for c in components('MeshFilter')}
    grouped=defaultdict(list)
    for c in components('MeshRenderer'):
        i=go(c)
        if i not in movable and (not visible(i) or not c['m_Enabled']):continue
        if i not in filters or not filters[i]:continue
        a=mesh(filters[i])
        b=c['m_StaticBatchInfo']; batch=b['subMeshCount']>0
        mat=mirror if batch else world(i)
        if abs(np.linalg.det(mat[:3,:3]))<1e-14:continue
        v=points(a['v'],mat)
        n=norm(a['n'][:,:3] @ np.linalg.inv(mat[:3,:3])) if 'n' in a else np.tile([0.,1.,0.],(len(v),1))
        uv=a.get('uv',np.zeros((len(v),2)))[:,:2].copy()
        uv[:,1]=1-uv[:,1]
        keys=[p['m_PathID'] for p in c['m_Materials']]
        if not keys: keys=[11]
        for j in range(b['subMeshCount'] if batch else M.get(filters[i],{}).get('count',1)):
            idx=a.get('i'+str(j+(b['firstSubMesh'] if batch else 0)))
            if idx is None or len(idx)==0:continue
            mid=keys[min(j,len(keys)-1)]
            if mid in (13,15,16,17,18,19):continue
            if np.linalg.det(mat[:3,:3])>0:idx=idx[:,::-1]
            selected,inverse=np.unique(idx.reshape(-1),return_inverse=True)
            grouped[(i if i in movable else 0,mid)].append((v[selected],n[selected],uv[selected],inverse.reshape(-1)))
    surfaces=[]
    with (out/'scene.bin').open("wb") as f:
        for (i,mid),sets in sorted(grouped.items()):
            size=0; indices=[]
            for v,n,uv,idx in sets: indices.append(idx+size);size+=len(v)
            for col in range(3):
                f.write(np.vstack([s[col] for s in sets]).astype('<f4').tobytes())
            idx=np.concatenate(indices)
            f.write(idx.astype('<i4').tobytes())
            surfaces.append([i,mid,size,len(idx)])
        ranges=[];triangles=[]
        for c in D.values():
            if c['type'] not in ('MeshCollider','BoxCollider','CapsuleCollider'):continue
            i=go(c)
            if i in movable or i in exclude or not tr(i)['active'] or c['m_IsTrigger'] or not c['m_Enabled']:continue
            if re.search(r'/Random(Item|Gun)Pickup|/boxAntiClipPlane|/fan_hitbocx|/ZipLine[^/]*/(Start|End)$',tr(i)['path']):continue
            # Rope belts are only two centimetres thick. Their collision
            # catches a physical torso even when crouched under the belt.
            if re.search(r'/linepost(?: \(\d+\))?/Cube$',tr(i)['path']):continue
            if tr(i)['path']=='/props/vault_inv_wall':continue
            key=c['m_Mesh']['m_PathID'] if c['type']=='MeshCollider' else 10202
            if not key: continue
            a=mesh(key)
            inds=np.vstack([v for k,v in a.items() if k.startswith('i')])
            v=points(a['v'],aligned(c))[inds]
            if tr(i)['path']=='/level_arc/bank_roof_2_detail':
                # The SP ragdoll is taller than the gap under the skylight.
                # Give the ladder landing a clear 2.15 m overhead.
                v[:,:,1]=np.where(v[:,:,1]>4.3,np.maximum(v[:,:,1]+0.42,5.45),v[:,:,1])
            v=v[np.linalg.norm(np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0]),axis=1)>1e-8]
            if not len(v):continue
            ranges.append([i,len(v),tr(i)['path']])
            triangles.append(v)
        # Lead the feet smoothly over the round safe threshold. Keep its
        # actual rim geometry and replace only the invisible blocking step.
        for z0,z1,y0,y1 in [(22.84,23.96,0,.245),(23.96,24.58,.245,.245),(24.58,25.70,.245,0)]:
            v=np.array([[-11.85,y0,z0],[-9.15,y0,z0],[-9.15,y1,z1],[-11.85,y1,z1]])
            triangles.append(v[[[0,1,2],[2,3,0]]])
            ranges.append([0,2,"/vault threshold"])
        collision=np.vstack(triangles).astype('<f4')
        f.write(collision.tobytes())
        collision.tofile(raw/'collision.f32')
        (raw/'ranges.json').write_text(json.dumps(ranges))
    result.update(surfaces=surfaces,materials=materials({m for i,m in grouped}),triangles=len(collision))
    result['lights']=[dict(point=pos(go(c)),direction=norm(world(go(c))[:3,2]).tolist(),kind=c['m_Type'],
        color=[c['m_Color'][a] for a in 'rgb'],power=c['m_Intensity'],radius=c['m_Range'],spot=c['m_SpotAngle'])
        for c in components("Light") if c['m_Enabled'] and tr(go(c))['active']]
    result['clips']=[[c['m_audioClip']['m_PathID'],pos(go(c)),c['m_Volume']] for c in components('AudioSource') if c['Loop'] and tr(go(c))['active']]
    for clip in raw.glob("a*.wav"):shutil.copyfile(clip,out/clip.name)
    result['loot']=[[S[c['pickupItem']['m_PathID']]['idName'],pos(go(c)),tr(go(c))['path']] for c in components('PickupProxy') if tr(go(c))['active']]
    for tid in (286,259,322,190): texture(tid)
    result['zips']=[[pos(c['startPoint']['m_PathID']),pos(c['endPoint']['m_PathID']),round(c['zipSpeed'],2)] for c in components('ZiplineProxy') if tr(go(c))['active']]
    result['note']=D[7925]['message']
    result['cases']=[pos(go(c)) for c in components('BriefcaseProxy')]
    result['exit']=pos(go(next(components('GoalPointProxy'))))
    (out/'scene.json').write_text(json.dumps(result,default=lambda x:x.tolist()),encoding="utf8")
    print("surfaces",len(surfaces),"render tris",sum(s[3] for s in surfaces)//3,"collision",len(collision),"moving",len(movable),flush=True)
    panorama()

if __name__=='__main__': build()
