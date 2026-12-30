"""Coherent deform of original anatomical eye region and morph endpoints.
No separate visual patches. Usage: R4 R5."""
from pathlib import Path
import numpy as np,sys,json,struct
from author_night_cast import GL,rgb
src,out=map(Path,sys.argv[1:]);assert src.resolve()!=out.resolve()
D=Path('assets/jobs/guard')
def read(g,k):
 a=g.j['accessors'][k];q={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];dt=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']])
 def buf(k,off,count,dtype,components):
  v=g.j['bufferViews'][k];dt=np.dtype(dtype)
  return np.ndarray((count,components),dt,g.b,v.get('byteOffset',0)+off,strides=(v.get('byteStride',dt.itemsize*components),dt.itemsize))
 arr=buf(a['bufferView'],a.get('byteOffset',0),a['count'],dt,q).copy() if 'bufferView' in a else np.zeros((a['count'],q),dt)
 if 'sparse'in a:
  s=a['sparse'];idx=s['indices'];v=s['values'];ids=buf(idx['bufferView'],idx.get('byteOffset',0),s['count'],{5125:'<u4',5123:'<u2',5121:'u1'}[idx['componentType']],1).reshape(-1);arr[ids]=buf(v['bufferView'],v.get('byteOffset',0),s['count'],dt,q)
 return arr
def unit(x):
 return x/np.maximum(np.linalg.norm(x,axis=1)[:,None],1e-8)
def warp(p,n,centers,inner,outer,strength,tangent=None):
 p=p.astype(np.float64).copy();n=n.astype(np.float64).copy()
 for c in centers:
  v=p-c;r=np.linalg.norm(v,axis=1);u=np.clip((r-inner)/(outer-inner),0,1);fall=1-u*u*(3-2*u);df=-(6*u*(1-u))/(outer-inner)
  s=1+strength*fall;ds=strength*df;radial=s+r*ds
  assert radial.min()>.15,(radial.min(),inner,outer)
  oldn=n.copy();a=ds/np.maximum(r,1e-9);n=oldn/s[:,None]-(v*(a*np.sum(v*oldn,axis=1)/(s*radial))[:,None])
  if tangent is not None:tangent=tangent*s[:,None]+v*(a*np.sum(v*tangent,axis=1))[:,None]
  p=c+v*s[:,None]
 return p,unit(n),unit(tangent) if tangent is not None else None
def compact(g):
 j=g.j;used=set()
 for m in j['meshes']:
  for q in m['primitives']:
   used.update(q['attributes'].values());used.add(q['indices'])
   for t in q.get('targets',[]):used.update(t.values())
 for a in j.get('animations',[]):
  for p in a['samplers']:used.update([p['input'],p['output']])
 for sk in j.get('skins',[]):used.add(sk['inverseBindMatrices'])
 m={k:i for i,k in enumerate(sorted(used))};j['accessors']=[j['accessors'][k] for k in sorted(used)]
 for model in j['meshes']:
  for q in model['primitives']:
   q['attributes']={k:m[i] for k,i in q['attributes'].items()};q['indices']=m[q['indices']]
   for t in q.get('targets',[]):
    for k,i in t.items():t[k]=m[i]
 for a in j.get('animations',[]):
  for p in a['samplers']:
   p['input']=m[p['input']];p['output']=m[p['output']]
 for sk in j.get('skins',[]):sk['inverseBindMatrices']=m[sk['inverseBindMatrices']]
 views=set()
 for a in j['accessors']:
  if 'bufferView'in a:views.add(a['bufferView'])
  for item in a.get('sparse',{}).values():
   if isinstance(item,dict) and 'bufferView'in item:views.add(item['bufferView'])
 for im in j.get('images',[]):
  if 'bufferView'in im:views.add(im['bufferView'])
 n={k:i for i,k in enumerate(sorted(views))};j['bufferViews']=[j['bufferViews'][k] for k in sorted(views)]
 for a in j['accessors']:
  if 'bufferView'in a:a['bufferView']=n[a['bufferView']]
  for item in a.get('sparse',{}).values():
   if isinstance(item,dict) and 'bufferView'in item:item['bufferView']=n[item['bufferView']]
 for im in j.get('images',[]):
  if 'bufferView'in im:im['bufferView']=n[im['bufferView']]
def dog():
 g=GL(src/D/'zhuchka-release-face.glb');centers=[np.array(n['translation']) for n in g.j['nodes'] if n['name'] in ['GlobeL','GlobeR']]
 for node in g.j['nodes']:
  if node['name'] in ['GlobeL','GlobeR']:node['scale']=[1.45]*3
 for node in g.j['nodes']:
  if node['name'] not in ['QHead','QHeadLow']:continue
  for q in g.j['meshes'][node['mesh']]['primitives']:
   at=q['attributes'];p=read(g,at['POSITION']);n=read(g,at['NORMAL']);tan=read(g,at['TANGENT']) if 'TANGENT'in at else None
   wp,wn,wt=warp(p,n,centers,.018,.052,.45,tan[:,:3] if tan is not None else None)
   if not np.any(abs(wp-p)>.0000001):continue
   at['POSITION']=g.acc(wp,5126,True);at['NORMAL']=g.acc(wn,5126)
   if tan is not None:at['TANGENT']=g.acc(np.c_[wt,tan[:,3]],5126)
   for morph in q.get('targets',[]):
    if 'POSITION' not in morph:continue
    dp=read(g,morph['POSITION']);dn=read(g,morph['NORMAL']) if 'NORMAL'in morph else np.zeros_like(n)
    pp,nn,_=warp(p+dp,unit(n+dn),centers,.018,.052,.45)
    morph['POSITION']=g.acc(pp-wp,5126,True)
    if 'NORMAL'in morph:morph['NORMAL']=g.acc(nn-wn,5126)
 compact(g);g.save(out/D/'zhuchka-release-face.glb')
def raccoon(path):
 g=GL(src/D/path);pupil=None
 for q in g.j['meshes'][0]['primitives']:
  if 'Pupil'in g.j['materials'][q['material']]['name']:pupil=q
 assert pupil is not None
 p=read(g,pupil['attributes']['POSITION']);centers=[p[p[:,0]*side>0].mean(0) for side in (-1,1)]
 # Two contiguous existing socket neighbourhoods. The pupil and surrounding
 # coat both use the same deformation at the same spatial location.
 for q in g.j['meshes'][0]['primitives']:
  a=q['attributes'];p=read(g,a['POSITION']);n=read(g,a['NORMAL']);tan=read(g,a['TANGENT']) if 'TANGENT'in a else None
  wp,wn,wt=warp(p,n,centers,.019,.045,.24,tan[:,:3] if tan is not None else None)
  a['POSITION']=g.acc(wp,5126,True);a['NORMAL']=g.acc(wn,5126)
  if tan is not None:a['TANGENT']=g.acc(np.c_[wt,tan[:,3]],5126)
 compact(g);g.save(out/D/path)
dog();raccoon('raccoon/raccoon.glb');raccoon('raccoon/raccoon-low.glb')
