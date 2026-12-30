"""Surface colour authored on the existing coherent beaver fur and its UVs.
Maintain distinct material slots, geometry and rig. No detached face parts."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
from author_night_cast import GL
src,original,out=map(Path,sys.argv[1:]);D=Path('assets/jobs/guard/supply')
p=D/'courier_rebound_textures/beaver_fur_original.png'
im=Image.open(original/p).convert('RGB')
L=np.asarray(im.convert('L')).astype(np.float32)/255
# Keep the existing directional fur grain, remove tiny high-frequency dust.
mid=np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(2.1))).astype(np.float32)/255
broad=np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(28))).astype(np.float32)/255
v=np.clip((mid-broad)*1.8+(L-mid)*.38+(broad-np.mean(broad))*.85,-.13,.14)
base=np.array([.78,.49,.28]);tone=np.clip(base+v[...,None]*np.array([.85,.72,.56]),0,1)
dest=out/p;dest.parent.mkdir(parents=True,exist_ok=True);Image.fromarray((tone*255).astype('uint8')).save(dest,optimize=True)
g=GL(src/D/'courier_rebound.glb')
for q in g.j['meshes'][0]['primitives']:
 m=g.j['materials'][q['material']];n=m['name'].lower();a=q['attributes']
 if 'chestnut beaver' not in n:continue
 p=g.get(a['POSITION']);c=g.get(a['COLOR_0'])
 # Existing skin color attribute is white; broad smooth values are true
 # multiplier on existing fur surface. Lighter muzzle, rusty cheek planes,
 # deep brow and ears are integrated into the single textured skin.
 factor=np.tile([.65,.53,.45],(len(p),1))
 def region(center,extent,rgb):
  v=(p-np.asarray(center))/extent;w=np.exp(-np.sum(v*v,axis=1)*1.7)
  factor[:]=factor*(1-w[:,None])+np.array(rgb)*w[:,None]
 region([.18,1.48,0],[.17,.085,.17],[1.,.94,.83])
 for side in (-1,1):
  region([.08,1.49,.12*side],[.10,.10,.08],[.94,.76,.58])
  region([.08,1.61,.10*side],[.09,.04,.075],[.40,.30,.23])
  region([-.08,1.65,.15*side],[.08,.06,.05],[.79,.62,.47])
 c[:]=np.clip(factor,0,1);m['normalTexture']['scale']=.35
g.save(out/D/'courier_rebound.glb')
