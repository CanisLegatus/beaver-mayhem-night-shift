"""R4 visual reject correction: no added geometry on live characters. Source
original approved rig/skin surfaces, apply only coherent surface paint.
Output separate from base; hand retains R1 shaped existing mesh, uses explicit
PBR materials instead of failed imported per-vertex hand colours.
"""
import sys,math,io
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter
from author_night_cast import GL,rgb,pigments
base,out=map(Path,sys.argv[1:3])
assert base.resolve()!=out.resolve()
D=Path('assets/jobs/guard')
def tone(g,asset):
 done=set()
 for m in g.j['materials']:
  p=m.get('pbrMetallicRoughness',{});n=m['name'].lower()
  if not any(w in n for w in ['coat','fibre','raincoatiitextured','canvas']):continue
  if 'normalTexture'in m:
   # retain the geometry and shader requirements, just soften busy fibre.
   m['normalTexture']['scale']=.48
  if 'baseColorTexture'not in p:continue
  image=g.j['images'][g.j['textures'][p['baseColorTexture']['index']]['source']]
  vi=image.get('bufferView')
  if vi is None or vi in done:continue
  done.add(vi);v=g.j['bufferViews'][vi]
  a=v.get('byteOffset',0);im=Image.open(io.BytesIO(g.b[a:a+v['byteLength']])).convert('RGBA')
  # Three broad values in the existing UVs. Keep alpha unchanged, keep
  # all actual dark nose/eyes, texture-specific detail and authored coverage.
  old=np.asarray(im).copy();smooth=np.asarray(im.filter(ImageFilter.MedianFilter(3))).astype(np.float32)
  col=(old[...,:3].astype(np.float32)*.32+smooth[...,:3]*.68)/255.
  warm=np.clip((col[...,0]-col[...,2])/.22,0,1)*np.clip((col[...,0]-.10)/.32,0,1)
  luminance=col@np.array([.2126,.7152,.0722]);lift=np.clip((luminance-.11)/.34,0,1)*(1-np.clip((luminance-.65)/.30,0,1))
  if 'raincoat'not in n and 'canvas'not in n:
   col+=warm[...,None]*lift[...,None]*np.array([.063,.012,-.018])
  col=(col-luminance[...,None])*(1.06 if 'raincoat'not in n else 1.03)+luminance[...,None]
  old[...,:3]=np.clip(col*255,0,255).astype('uint8');z=io.BytesIO();Image.fromarray(old).save(z,format='PNG');data=z.getvalue()
  g.b.extend(b'\0'*(-len(g.b)%4));v.update(byteOffset=len(g.b),byteLength=len(data));g.b.extend(data);image['mimeType']='image/png'
def blend_zone(pos,c,center,extent,color,amount):
 u=(pos-np.asarray(center))/extent;w=np.exp(-np.sum(u*u,axis=1)*2.)*amount
 c[:]=c*(1-w[:,None])+rgb(color)*w[:,None]
def raccoon(g):
 q=g.j['meshes'][0]['primitives'][0];a=q['attributes'];p=g.get(a['POSITION']);c=g.get(a['COLOR_0'])
 # Paint only vertices already present in the skin. Broad restrained silver
 # facial mask, cheek, chin; no face components or raised pieces.
 for side in (-1,1):
  blend_zone(p,c,(.10*side,.306,-.342),(.034,.034,.054),'3D4650',.38)
  blend_zone(p,c,(.096*side,.355,-.325),(.042,.023,.05),'B3AEA1',.48)
  blend_zone(p,c,(.064*side,.273,-.412),(.05,.032,.048),'D0B99A',.48)
 blend_zone(p,c,(0,.27,-.45),(.053,.039,.037),'DCC4A0',.35)
 g.j['materials'][0]['pbrMetallicRoughness']['roughnessFactor']=.85
def courier(g):
 # Use existing real skin/material slots, preserve pupil and lip geometry.
 for m in g.j['materials']:
  n=m['name'].lower();p=m['pbrMetallicRoughness']
  if 'damp nose' in n:p.update(baseColorFactor=[*rgb('49383A'),1.],roughnessFactor=.39)
  if 'warm eyelid' in n:p.update(baseColorFactor=[*rgb('80452D'),1.],roughnessFactor=.76)
  if 'incisors' in n:p['roughnessFactor']=.53
def hand():
 src=out.parent/'characters/assets/nightshift/art/characters/flashlight_paw.glb'
 g=GL(src);q=g.j['meshes'][0]['primitives'][0];a=q['attributes'];c=g.get(a['COLOR_0']);indices=g.get(q['indices']).reshape(-1,3)
 # Original geometry, assign real PBR material slots by authored color class.
 # Classify with linear colour distance, no vertex tint required.
 palette=[('Chestnut palm','B77946',.78),('Warm gold fingers','C58A51',.81),('Chocolate claw','6A4D3D',.67),('Navy cloth','263B55',.92),('Blue woven cuff','52697F',.83)]
 ref=np.array([rgb(h) for _,h,_ in palette]);centers=c[indices].mean(1)
 # Class separation: blue cloth vs warm pigment vs dark claw. Colours have
 # broad smooth original gradients, but entire draw surface uses same tint.
 kind=np.argmin(((centers[:,None,:]-ref[None,:,:])**2).sum(2),axis=1)
 shared={k:v for k,v in a.items() if k!='COLOR_0'};pieces=[]
 for i,(name,col,rough) in enumerate(palette):
  sub=indices[kind==i].ravel()
  if not len(sub):continue
  mat=len(g.j['materials']);g.j['materials'].append({'name':name,'pbrMetallicRoughness':{'baseColorFactor':[*rgb(col),1.0],'metallicFactor':0,'roughnessFactor':rough}})
  pieces.append({'attributes':shared,'indices':g.acc(sub,5123),'material':mat})
 g.j['meshes'][0]['primitives']=pieces
 g.save(out/'assets/nightshift/art/characters/flashlight_paw.glb')
for name in ['zhuchka-release-face.glb','zhuchka-rigged.glb','zhuchka-rigged-low.glb','supply/courier_rebound.glb','raccoon/raccoon.glb','raccoon/raccoon-low.glb','yard-raincoat.glb']:
 g=GL(base/D/name);tone(g,name)
 if name.startswith('raccoon'):raccoon(g)
 if 'courier' in name:courier(g);pigments(g,name)
 g.save(out/D/name)
hand()
