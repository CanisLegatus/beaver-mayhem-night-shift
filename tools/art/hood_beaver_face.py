"""Fit the authored beaver facial shell (same studio head mesh as courier) into
existing thief's hood. Reuse sculpted coherent eyes/jaw/muzzle UV/materials.
No new independent eye or cheek objects; one existing anatomical mesh.
SOURCE R4, DEST R5."""
from pathlib import Path
import copy,sys,numpy as np
from author_night_cast import GL
src,out=map(Path,sys.argv[1:]);assert src!=out
D=Path('assets/jobs/guard')
g=GL(src/D/'yard-raincoat.glb');c=GL((out if (out/D/'supply/courier_rebound.glb').exists() else src)/D/'supply/courier_rebound.glb')
target=g.j['meshes'][0]['primitives'][0];attrs=target['attributes']
# Recess the old muddy generic human oval within the original hood. Only the
# central face area has its triangles masked; never edit hood edge geometry,
# head skeleton, skin weights or body. Beveled hood rim remains original.
p=g.get(attrs['POSITION']).copy();j=g.get(attrs['JOINTS_0']);w=g.get(attrs['WEIGHTS_0']);i=g.get(target['indices']).reshape(-1,3).copy()
head=(w*(j==3)).sum(1)>.85;pos=p[i].mean(1)
ell=((pos[:,1]-1.567)/.105)**2+(pos[:,2]/.071)**2
cut=head[i].all(1)&(pos[:,0]>.090)&(ell<1)
print('human oval masked',cut.sum(),'tri')
target['indices']=g.acc(i[~cut].ravel(),5123 if i.max()<65536 else 5125)
sampler_map={};image_map={};texture_map={}
def texture(k):
 if k in texture_map:return texture_map[k]
 t=copy.deepcopy(c.j['textures'][k])
 im=t.get('source')
 if im is not None:
  if im not in image_map:
   obj=copy.deepcopy(c.j['images'][im])
   if 'uri' in obj:obj['uri']='supply/'+obj['uri']
   else:
    v=c.j['bufferViews'][obj['bufferView']];a=v.get('byteOffset',0);obj['bufferView']=g.data(c.b[a:a+v['byteLength']])
   image_map[im]=len(g.j.setdefault('images',[]));g.j['images'].append(obj)
  t['source']=image_map[im]
 if 'sampler'in t:
  s=t['sampler']
  if s not in sampler_map:sampler_map[s]=len(g.j.setdefault('samplers',[]));g.j['samplers'].append(copy.deepcopy(c.j['samplers'][s]))
  t['sampler']=sampler_map[s]
 texture_map[k]=len(g.j.setdefault('textures',[]));g.j['textures'].append(t);return texture_map[k]
def material(m):
 m=copy.deepcopy(m)
 def recurse(a):
  if isinstance(a,dict):
   if 'index'in a:a['index']=texture(a['index'])
   for v in a.values():
    if isinstance(v,dict):recurse(v)
 recurse(m);m['name']='Hood / '+m['name'];g.j['materials'].append(m)
 return len(g.j['materials'])-1
scale=np.array([.78,.74,.72]);origin=np.array([.05,1.53,0]);dest=np.array([.089,1.565,0])
total=0
for q in c.j['meshes'][0]['primitives']:
 m=c.j['materials'][q['material']];n=m['name'].lower()
 if not any(k in n for k in ['chestnut beaver','damp nose','natural dark amber cornea','warm eyelid','incisors','orbital','nostril']):continue
 a=q['attributes'];p=c.get(a['POSITION']);weights=c.get(a['WEIGHTS_0']);joints=c.get(a['JOINTS_0']);head=(weights*(joints==3)).sum(1)>.65
 inds=c.get(q['indices']).reshape(-1,3);center=p[inds].mean(1)
 # The face is a continuous sculpted shell: omit only unseen back/neck.
 keep=head[inds].all(1)&(center[:,0]>-.06)&(center[:,1]>1.35)
 tris=inds[keep]
 if not len(tris):continue
 unique,inv=np.unique(tris,return_inverse=True)
 p0=(p[unique]-origin)*scale+dest
 normal=c.get(a['NORMAL'])[unique]/scale;normal/=np.linalg.norm(normal,axis=1)[:,None]
 attrs={'POSITION':g.acc(p0,5126,True),'NORMAL':g.acc(normal,5126)}
 for key in ['TEXCOORD_0','TEXCOORD_1','COLOR_0']:
  if key in a:attrs[key]=g.acc(c.get(a[key])[unique],5126)
 if 'TANGENT'in a:
  tan=c.get(a['TANGENT'])[unique].copy();tan[:,:3]*=scale;tan[:,:3]/=np.maximum(np.linalg.norm(tan[:,:3],axis=1)[:,None],1e-8)
  attrs['TANGENT']=g.acc(tan,5126)
 attrs['JOINTS_0']=g.acc([[3,0,0,0]]*len(unique),5121);attrs['WEIGHTS_0']=g.acc([[1,0,0,0]]*len(unique),5126)
 g.j['meshes'][0]['primitives'].append({'attributes':attrs,'indices':g.acc(inv.ravel(),5123),'material':material(m)});total+=len(tris)
 print(m['name'],len(tris))
print('borrowed original face shell triangles',total)
g.save(out/D/'yard-raincoat.glb')
