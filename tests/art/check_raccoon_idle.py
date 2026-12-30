"""Audit exactly four rotation curves changed in each asset and not one other
binary byte; endpoints and key times retained. Run R2 R3.
"""
import json,struct,sys,numpy as np
from pathlib import Path
src,dst=map(Path,sys.argv[1:])
def read(f):
 b=f.read_bytes();n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
for p in (dst/'assets').rglob('*.glb'):
 f=p.relative_to(dst);a,x=read(src/f);b,y=read(p)
 assert a['nodes']==b['nodes'] and a['skins']==b['skins'] and a['meshes']==b['meshes'] and a['materials']==b['materials']
 assert a['animations']==b['animations'] and a['bufferViews']==b['bufferViews']
 allow=np.zeros(len(x),dtype=bool)
 for clip in a['animations']:
  for ch in clip['channels']:
   name=a['nodes'][ch['target']['node']]['name']
   if not (clip['name'] in ['idle','sniff'] and name in ['head','tail_3'] and ch['target']['path']=='rotation'):continue
   sampler=clip['samplers'][ch['sampler']];k=sampler['output'];acc=a['accessors'][k];view=a['bufferViews'][acc['bufferView']]
   offset=acc.get('byteOffset',0)+view.get('byteOffset',0);stride=view.get('byteStride',16);count=acc['count']
   for i in range(1,count-1):allow[offset+i*stride:offset+i*stride+16]=True
   q=np.ndarray((count,4),'<f4',buffer=y,offset=offset,strides=(stride,4));orig=np.ndarray(q.shape,q.dtype,buffer=x,offset=offset,strides=(stride,4))
   assert np.array_equal(q[[0,-1]],orig[[0,-1]]) and np.max(np.abs(np.linalg.norm(q,axis=1)-1))<.00001
   assert not np.array_equal(q,orig)
   turns=2*np.rad2deg(np.arccos(np.clip(np.abs(np.sum(q[1:]*q[:-1],axis=1)),-1.,1.)))
   oldturns=2*np.rad2deg(np.arccos(np.clip(np.abs(np.sum(orig[1:]*orig[:-1],axis=1)),-1.,1.)))
   assert turns.max() < oldturns.max()+3.
   print(f.name,clip['name'],name,"max_adjacent_deg",float(turns.max()),"baseline",float(oldturns.max()))
 delta=np.frombuffer(x,'uint8')!=np.frombuffer(y,'uint8');assert not np.any(delta&~allow)
 print(f.name,'PASS: only expected rotation values, untouched meshes/rig/skins and exact animation times')
