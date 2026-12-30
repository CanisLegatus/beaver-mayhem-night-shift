"""R6 from actual R5 captures. Reveal original cornea from overlapping coat
shell and paint iris/sclera on that existing spherical skin. No extra eyes.
Use R5, R6 directories. Preserve rig/animation and original geometry."""
from pathlib import Path
import numpy as np,sys
from author_night_cast import GL,rgb
src,out=map(Path,sys.argv[1:]);assert src.resolve()!=out.resolve()
D=Path('assets/jobs/guard')
def uni(v):return v/np.maximum(np.linalg.norm(v,axis=-1)[...,None],1e-8)
def smooth(lo,hi,x):
 t=np.clip((x-lo)/(hi-lo),0.,1.);return t*t*(3-2*t)
def orbits(c,p,center,axis,sclera,iris):
 # Anatomical continuous radial pigment on original globe. Warm off-white
 # rim, copper/amber iris, charcoal pupil. Small non-emissive glint.
 axis=uni(np.array(axis,dtype=float));v=uni(p-center);cosang=v@axis
 r=np.sqrt(np.clip(1-cosang*cosang,0,1))
 back=cosang<0;r[back]=1.
 pupil=rgb('302521');rim=rgb('564137');cream=rgb(sclera);amber=rgb(iris)
 # Broad golden inner iris and darker outer annulus; no opaque marker disks.
 a=smooth(.20,.29,r);b=smooth(.48,.60,r);d=smooth(.59,.68,r)
 ink=(1-a[:,None])*pupil+a[:,None]*amber
 ink=ink*(1-b[:,None])+b[:,None]*rim
 ink=ink*(1-d[:,None])+d[:,None]*cream
 # Highlight at upper outer iris, diffuse pigment only. PBR specular also
 # responds to actual light. White doesn't appear on a disconnected mesh.
 up=np.array([0.,1.,0.]);right=uni(np.cross(axis,up))
 h=uni(axis+up*.20+right*.13)
 sparkle=smooth(.995,.9995,v@h)*.82
 ink=ink*(1-sparkle[:,None])+rgb('F8E4B7')*sparkle[:,None]
 c[:]=ink
def beaver():
 g=GL(src/D/'supply/courier_rebound.glb')
 info=[]
 for q in g.j['meshes'][0]['primitives']:
  m=g.j['materials'][q['material']];a=q['attributes'];n=m['name'].lower()
  if 'natural dark amber cornea' not in n:continue
  p=g.get(a['POSITION']);c=g.get(a['COLOR_0']);center=p.mean(0);side=np.sign(center[2]);axis=uni(np.array([.94,0,.342*side]));info.append((center.copy(),axis.copy()))
  orbits(c,p,center,axis,'D5BD94','B87737')
  m['pbrMetallicRoughness'].update(baseColorFactor=[1,1,1,1],roughnessFactor=.22,metallicFactor=0)
  print('existing beaver eye',center,axis,'rgb max',c.max(0))
 for q in g.j['meshes'][0]['primitives']:
  m=g.j['materials'][q['material']];a=q['attributes']
  if 'chestnut beaver' not in m['name'].lower():continue
  p=g.get(a['POSITION']);idx=g.get(q['indices']).reshape(-1,3).copy();xyz=p[idx];center=xyz.mean(1);cut=np.zeros(len(idx),bool)
  for c,d in info:
   v=xyz-c;r=np.linalg.norm(v,axis=2);v0=center-c;r0=np.linalg.norm(v0,axis=1);polar=(v0@d)/np.maximum(r0,1e-8)
   # Existing skin contains a duplicate sphere over the cornea. Remove
   # the cap inside its measured 33.6mm shell only. Do not cut cheek,
   # brow, eyelid rim or other arbitrary surface.
   cut|=(r.max(1)<.0353)&(r.min(1)>.030)&(polar>.49)
  print('revealed original cornea, trim',cut.sum(),'triangles from occluding shell')
  assert cut.sum()>100
  q['indices']=g.acc(idx[~cut].ravel(),5123 if idx.max()<65536 else 5125)
 g.save(out/D/'supply/courier_rebound.glb')
def raccoon(path):
 g=GL(src/D/path)
 for q in g.j['meshes'][0]['primitives']:
  m=g.j['materials'][q['material']];a=q['attributes']
  if 'Pupil'not in m['name']:continue
  p=g.get(a['POSITION']);c=g.get(a['COLOR_0'])
  for side in (-1,1):
   mask=p[:,0]*side>0;px=p[mask];center=px.mean(0);buf=c[mask].copy()
   orbits(buf,px,center,[.69*side,0.,-.724],'C8B89A','A66730');c[mask]=buf
  m['pbrMetallicRoughness'].update(baseColorFactor=[1,1,1,1],roughnessFactor=.23,metallicFactor=0)
  print(path,'painted existing pupil/iris RGB span',c.min(0),c.max(0))
 g.save(out/D/path)
beaver();raccoon('raccoon/raccoon.glb');raccoon('raccoon/raccoon-low.glb')
