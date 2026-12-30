"""Generate exact visible facade pane bounds from existing Godot GLB.
No new layout or night-window state; run from repo root.
"""
import numpy as np, json, struct, sys
from pathlib import Path
src=Path(sys.argv[1]) if len(sys.argv)>1 else Path('assets/jobs/guard/r13/keeper-neighborhood-r13.glb')
b=src.read_bytes();sz=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+sz]);dat=b[28+sz:]
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']];d={'VEC3':3,'SCALAR':1}[a['type']]
 return np.ndarray((a['count'],d),dt,buffer=dat,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',np.dtype(dt).itemsize*d),np.dtype(dt).itemsize))
out={}
for n in j['nodes']:
 label=n.get('name','')
 if 'mesh' not in n or not label.startswith('Northern continuation') or not label.endswith((' · glass',' · glass2')):continue
 p=j['meshes'][n['mesh']]['primitives'][0];v=acc(p['attributes']['POSITION']);norm=acc(p['attributes']['NORMAL']);inds=acc(p['indices']).reshape(-1,3)
 pts,ii=np.unique(np.round(v,4),axis=0,return_inverse=True)
 par=np.arange(len(pts))
 def root(i):
  while par[i]!=i:par[i]=par[par[i]];i=par[i]
  return i
 for a,b,c in ii[inds]:
  par[root(b)]=root(a);par[root(c)]=root(a)
 groups={}
 for k,o in enumerate(v):groups.setdefault(root(ii[k]),[]).append(k)
 for ids in groups.values():
  vs=v[ids];lo,hi=vs.min(0),vs.max(0);d=hi-lo;m=(lo+hi)*.5
  if abs(m[0])>30 or m[2]<-50 or m[2]>-22 or m[1]<2.0: continue
  axis=int(np.argmin(d))
  if axis==1 or d[axis]>.03 or not(.6<d[1]<2.0):continue
  # Only facade normal visible from guard courtyard, not unseen rear windows.
  normal=norm[ids].mean(0);sign=1 if normal[axis]>.1 else -1 if normal[axis]<-.1 else 0
  if not sign or sign*(0-m[axis])<0:continue
  length=d[2 if axis==0 else 0]
  if length<.65 or length>2.2:continue
  q=[axis,sign,*map(float,np.round(m,3)),float(np.round(length,3)),float(np.round(d[1],3))]
  out[tuple(q)]=q
dest=Path('tools/nightshift/district_window_survey.json')
dest.write_text(json.dumps(list(out.values()),indent=2));print(f'{dest}: {len(out)} visible panes')
