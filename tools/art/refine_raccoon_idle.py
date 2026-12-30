"""Refine animation samples in the existing GLB, preserving all rig/mesh/time data.
Run with immutable R2 as first argument, separate output as second. No new animations,
no procedural gameplay or event simulation. Applies identical deltas to both LODs.
"""
import json,struct,math
from pathlib import Path
import numpy as np
import sys
src,dst=map(Path,sys.argv[1:]);assert src.resolve()!=dst.resolve()
PATHS=['assets/jobs/guard/raccoon/raccoon.glb','assets/jobs/guard/raccoon/raccoon-low.glb']
def quat(axis,angle):
 a=np.asarray(axis);rad=angle*.5
 return np.r_[a*math.sin(rad),math.cos(rad)]
def mul(a,b):
 return np.r_[a[3]*b[:3]+b[3]*a[:3]+np.cross(a[:3],b[:3]),a[3]*b[3]-np.dot(a[:3],b[:3])]
def access(j,b,k):
 a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];q={'SCALAR':1,'VEC4':4}[a['type']]
 assert a['componentType']==5126
 return np.ndarray((a['count'],q),'<f4',b,v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',4*q),4))
def animate(path):
 raw=(src/path).read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);b=bytearray(raw[20+n+8:]);old=bytes(b);report=[]
 for a in j['animations']:
  if a['name'] not in ['idle','sniff']:continue
  for c in a['channels']:
   target=c['target'];name=j['nodes'][target['node']]['name']
   if target['path']!='rotation' or name not in ['head','tail_3']:continue
   sampler=a['samplers'][c['sampler']];t=access(j,b,sampler['input']).ravel();k=sampler['output'];v=access(j,b,k)
   assert sum(s['output']==k for clip in j['animations'] for s in clip['samplers'])==1
   original=v.copy();peak=0.
   for i,phase in enumerate((t-t[0])/(t[-1]-t[0])):
    u=float(phase);s=math.sin(math.pi*u)**2
    if name=='head':
     if a['name']=='idle':
      # Look left/right and settle; small independent tilt reads as curious
      # rather than changing direction of a path. Derivative vanishes at seam.
      yaw=math.radians(11)*s*math.sin(2*math.pi*u-.47)
      tilt=math.radians(6)*s*math.sin(2*math.pi*u+.8)
      extra=mul(quat([0,1,0],yaw),quat([0,0,1],tilt))
     else:
      # Two asymmetric miniature head raises while sniffing. Nose contacts and
      # all authored leg/body tracks remain untouched.
      yaw=math.radians(8)*s*math.sin(2*math.pi*u)
      lift=math.radians(3.5)*s*math.sin(4*math.pi*u+.25)
      extra=mul(quat([0,1,0],yaw),quat([1,0,0],lift))
    else:
     extra=quat([0,0,1],math.radians(7 if a['name']=='idle' else 5)*s*math.sin(4*math.pi*u+.9))
    if i==0 or i==len(t)-1:continue # bit-for-bit endpoints, existing seam retained
    q=mul(original[i],extra);v[i]=q/np.linalg.norm(q)
    peak=max(peak,math.degrees(2*math.acos(min(1.,abs(extra[3])))))
   if 'min'in j['accessors'][k]:j['accessors'][k]['min']=v.min(0).tolist()
   if 'max'in j['accessors'][k]:j['accessors'][k]['max']=v.max(0).tolist()
   report.append((a['name'],name,len(t),peak))
 payload=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();payload+=b' '*(-len(payload)%4)
 p=dst/path;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(payload)+len(b),len(payload),0x4e4f534a)+payload+struct.pack('<II',len(b),0x004e4942)+b)
 print(path,report)
for path in PATHS:animate(path)
