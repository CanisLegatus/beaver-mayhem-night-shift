"""Static in-repo GLB rig and authored mesh regression. Usage: ... BEFORE AFTER"""
from pathlib import Path
import json,struct,sys,hashlib
import numpy as np
before,after=map(Path,sys.argv[1:]); paths=[p.relative_to(after) for p in (after/'assets/jobs/guard').rglob('*.glb') if (before/p.relative_to(after)).exists()]
def read(p):
 b=p.read_bytes();assert struct.unpack_from('<I',b,8)[0]==len(b);n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
def acc(g,k):
 j,b=g;a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];dt=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]);q={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
 return np.ndarray((a['count'],q),dt,b,v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*q),dt.itemsize))
for path in sorted(paths):
 g=read(before/path);h=read(after/path);a,b=g[0],h[0]
 if 'NightShift sculpted pigment' not in [m.get('name') for m in b.get('materials',[])]: continue
 for key in ['skins','animations']:assert a.get(key)==b.get(key),(path,key)
 for skin in a.get('skins',[]): 
  k=skin['inverseBindMatrices'];assert np.array_equal(acc(g,k),acc(h,k))
 for anim in a.get('animations',[]):
  for s in anim['samplers']:
   for k in [s['input'],s['output']]:assert np.array_equal(acc(g,k),acc(h,k))
 for i,node in enumerate(a['nodes']):
  assert {k:v for k,v in node.items() if k!='children'}=={k:v for k,v in b['nodes'][i].items() if k!='children'}
  assert node.get('children',[])==b['nodes'][i].get('children',[])[:len(node.get('children',[]))]
 ntri=0
 for m in b['meshes']:
  for q in m['primitives']:
   if b['materials'][q['material']].get('name')!='NightShift sculpted pigment':continue
   at=q['attributes'];pos=acc(h,at['POSITION']);nor=acc(h,at['NORMAL']);idx=acc(h,q['indices']).reshape(-1,3)
   assert np.all(np.isfinite(pos)) and np.allclose(np.linalg.norm(nor,axis=1),1,atol=.001) and idx.max()<len(pos)
   assert np.all(np.linalg.norm(np.cross(pos[idx[:,1]]-pos[idx[:,0]],pos[idx[:,2]]-pos[idx[:,0]]),axis=1)>0)
   if 'WEIGHTS_0'in at:assert np.allclose(acc(h,at['WEIGHTS_0']).sum(1),1) and acc(h,at['JOINTS_0']).max()<len(b['skins'][0]['joints'])
   ntri+=len(idx)
 print(path,ntri,'added triangles; original animation samples, joints, original node transforms and hierarchy retained')
