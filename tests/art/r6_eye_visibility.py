"""Numerical ray check of actual original cornea exposure. Not a substitute
for Godot screenshots, but catches a second skin still blocking the iris."""
import json,struct,sys,numpy as np
from pathlib import Path
src,dst=map(Path,sys.argv[1:]);D=Path('assets/jobs/guard/supply/courier_rebound.glb')
def read(f):
 b=f.read_bytes();n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
def acc(g,k):
 j,b=g;a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];q={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];dt=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']])
 return np.ndarray((a['count'],q),dt,b,v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*q),dt.itemsize))
def norm(x):return x/np.linalg.norm(x)
def ray(tris,origin,direction):
 p0=tris[:,0];e1=tris[:,1]-p0;e2=tris[:,2]-p0
 h=np.cross(np.broadcast_to(direction,e2.shape),e2);a=np.sum(h*e1,1)
 inv=np.zeros_like(a);ok=np.abs(a)>1e-8;inv[ok]=1/a[ok]
 s=origin-p0;u=inv*np.sum(s*h,1);q=np.cross(s,e1);v=inv*np.sum(q*direction,1);t=inv*np.sum(e2*q,1)
 ok&=(u>=0)&(v>=0)&(u+v<=1)&(t>0)
 return np.min(t[ok]) if ok.any() else np.inf
def count(path):
 g=read(path);j=g[0];alltri=[];eyes=[]
 for q in j['meshes'][0]['primitives']:
  p=acc(g,q['attributes']['POSITION']);i=acc(g,q['indices']).reshape(-1,3)
  m=j['materials'][q['material']]['name'];t=p[i]
  # Nearby triangles evaluated from full real head mesh, not a simplified
  # preview. All noncornea pieces can occlude the iris.
  if 'Natural dark amber cornea' in m:eyes.append((p.mean(0),t))
  else:alltri.append(t)
 other=np.concatenate(alltri);res=[]
 for center,lens in eyes:
  other_local=other[np.linalg.norm(other.mean(1)-center,axis=1)<.20]
  axis=norm(np.array([.94,0,.342*np.sign(center[2])]))
  right=norm(np.cross(axis,[0.,1.,0.]))
  scores=[]
  for camera_axis in [axis,np.array([1.,0,0])]:
   hits=0;total=0
   for x in np.linspace(-.018,.018,9):
    for y in np.linspace(-.018,.018,9):
     if x*x+y*y>.000324:continue
     origin=center+right*x+np.array([0,y,0])+camera_axis*.25
     eye=ray(lens,origin,-camera_axis);occ=ray(other_local,origin,-camera_axis)
     total+=1;hits+=int(eye<occ)
   scores.append((hits,total))
  res.append(scores)
 return res
old=count(src/D);new=count(dst/D);print("R5 front/side rays through existing cornea",old);print("R6 front/side rays through existing cornea",new)
for a,b in zip(old,new):
 assert sum(x[0] for x in b)>sum(x[0] for x in a), (a,b)
