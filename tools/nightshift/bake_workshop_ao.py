"""Approximate local geometric AO from actual GLB triangles; no baked lamp light.
Usage: python bake_workshop_ao.py workshop-r13.glb output.png
"""
import sys,json,struct
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
b=Path(sys.argv[1]).read_bytes();j=struct.unpack_from('<I',b,12)[0];g=json.loads(b[20:20+j]);buf=b[28+j:]
def arr(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];n={'VEC3':3,'SCALAR':1}[a['type']];dt=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']])
 return np.ndarray((a['count'],n),dt,buffer=buf,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',n*dt.itemsize),dt.itemsize))
tri=[]
for mesh in g['meshes']:
 for surf in mesh['primitives']:
  p=arr(surf['attributes']['POSITION']);idx=arr(surf['indices']).reshape(-1,3)
  points=p[idx];points=points[(points[:,:,1].min(axis=1)<.70)]
  tri.append(points)
tri=np.concatenate(tri).astype(float)
# Measured apron: x [-6.21,-4.23], z world [-.085,3.195], local z = world+.765
# Inset at edges, so a feathered AO patch cannot bridge across the raised slab.
low=np.array([-6.195,.695]);hi=np.array([-4.245,3.945]);W,H=256,432
scale=np.array([W-1,H-1])/(hi-low)
acc=np.zeros((H,W),np.float32)
for phase in range(13):
 slope=np.array([0.,0.]) if phase==0 else .44*np.array([np.cos(phase*np.pi/6),np.sin(phase*np.pi/6)])
 pos=tri[:,:,[0,2]]+np.maximum(0.,tri[:,:,1]-.07)[:,:,None]*slope
 px=(pos-low)*scale
 keep=(px[:,:,0].max(axis=1)>=0)&(px[:,:,0].min(axis=1)<W)&(px[:,:,1].max(axis=1)>=0)&(px[:,:,1].min(axis=1)<H)
 im=Image.new('L',(W,H));d=ImageDraw.Draw(im)
 for a in px[keep]:
  d.polygon([tuple(x) for x in a],fill=255)
 acc+=np.asarray(im,np.float32)/255.
acc/=13
# Broad soft cavity, strengthened only where nearby geometry blocks many directions.
a=np.clip(acc**.75*.69,0,1)
a=np.asarray(Image.fromarray((a*255).astype('uint8')).filter(ImageFilter.GaussianBlur(2.4)),np.float32)
xy=np.meshgrid(np.arange(W),np.arange(H))
edge=np.minimum(np.minimum(xy[0],W-1-xy[0]),np.minimum(xy[1],H-1-xy[1]))
a*=np.clip(edge/11.,0,1)
Image.fromarray(a.astype('uint8')).save(sys.argv[2],optimize=True)
print('AO baked from',len(tri),'actual low triangles, max alpha',int(a.max()),'pixels',W,H)
