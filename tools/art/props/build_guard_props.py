"""Night Shift artist-authored surface recipes and non-destructive silhouette passes.
Run python build_guard_props.py --base PROJECT --materials TEXTURE_DIR --out PROJECT_OVERLAY.
No edits to joints, animations, attachment transforms, first-person anchors, surface order or UVs.
"""
import argparse, io, json, struct, hashlib, re
from pathlib import Path
import numpy as np
from PIL import Image
from audit_islands import read, array, islands

ap=argparse.ArgumentParser()
for v in ['base','materials','out']:ap.add_argument('--'+v,type=Path,required=True)
a=ap.parse_args()
p=a.base/'assets/jobs/guard'; dst=a.out
groups={
 'keeper-furnishings-r11 keeper-dressing-r12 keeper-dressing keeper-tea-counter-r11 keeper-tea-utensils-r11':'interior',
 'keeper-anglepoise-r11 keeper-caged-plafon-r11 keeper-ceiling-lamp keeper-clock keeper-switch-lever keeper-outdoor-breakers-r15':'fixtures',
 'keeper-enamel-kettle keeper-glazed-mug keeper-cup keeper-drip-filter keeper-kettle zhuchka-bed-bowl':'service',
 'battery-r29 battery-tray-r29 flashlight-r29':'portable',
 'bag cabinet-r11 cabinet drawer-r11 drawer can coffee_carton coffee_packet jug phone-r11 phone radio-r11 radio tea_carton tea_packet token portion':'supply',
 'yard-ground-sack service_van':'yard_service',
 'workshop-r13':'workshop'}
jobs={s:k for line,k in groups.items() for s in line.split()}
palette={'wood':'#a96736','trim':'#cf9251','metal':'#98adb3','darksteel':'#455966','brass':'#c99846','copper':'#b97650','ink':'#263646','rubber':'#364553','light':'#e6ce97','teal':'#44868a','red':'#b75f43','green':'#668557','leather':'#b57946','paper':'#e3ce9f','fabric':'#6d8791','earth':'#995c46'}
def recipe(name):
 s=name.lower()
 if any(k in s for k in ('printed','label','plate stage','print atlas','laminate','emiss','diode','lens','reflection','reflector','signal jewel','glass','water','milk opal','pilot insert','ink','numberplate','battered glass','bulb','etched','dial scale','grounds','specks','filter bed','iris','can cover')):return None
 rules=[
 ('polyethylene refuse bag','plastic','ink'),('weathered ochre enamel','painted_metal','#BA803E'),('molded anthracite bumper|tire radial|tire rubber','rubber','rubber'),('satin wheel','steel','metal'),('woven charcoal','fabric','ink'),
 ('end grain|timber edging|oiled edge|wood trim','lacquered_wood','trim'),
 ('oak|timber|pine|rack|wood|cork','old_wood','wood'),
 ('bronze|brass|gold|copper','brass','brass'),('beaten copper|copper|rust','copper','copper'),
 ('canvas green garden hose','rubber','green'),('rubber|elastomer|tyre|tread|thermoset|graphite|gasket','rubber','rubber'),
 ('leather|saddle','leather','leather'),('paper|parchment|kraft|folded lip|cardboard|page edges','paper','paper'),
 ('steel and spokes|aluminium highlight|aluminum highlight|satin steel|satin tool steel|stainless|satin nickel|nickel|chrome|galvan|exposed|zinc','steel','metal'),
 ('blackened|dark steel|charcoal alloy|rail|iron|machined|steel|mechanism','steel','darksteel'),
 ('cream|ivory|celadon|warm enamel|ceramic|glaze|cream','ceramic','light'),
 ('oxblood|rust|cherry|russet|stamp','painted_metal','red'),('black|ebony|bakelite|dark','plastic','ink'),
 ('olive|green|teal|lacquer|enamel|metal case|blue|anodis','painted_metal','teal'),
 ('wool card|card cloth','fabric','green'),('linen|cloth|wool|cotton|canvas|fabric|weave|rope|braid|stitch|rug|twill|felt','fabric','fabric'),
 ('polymer|plastic|tank closure','plastic','ink'),('meat|bare foot','ceramic','earth')]
 for expr,kind,key in rules:
  if re.search(expr,s):return kind,key
 return None
def palette_rgb(key):
 s=palette.get(key,key).lstrip('#');return np.array([int(s[i:i+2],16) for i in [0,2,4]],float)
def append_view(g,b,data):
 b.extend(b'\0'*(-len(b)%4));o=len(b);b.extend(data);v={'buffer':0,'byteOffset':o,'byteLength':len(data)}
 i=len(g.setdefault('bufferViews',[]));g['bufferViews'].append(v);return i
def texture(g,b,cache,kind,key):
 if (kind,key) in cache:return cache[kind,key]
 # Reuse hand-directed family marks while coloring actual products, e.g. varnish versus ivory lacquer.
 src=np.asarray(Image.open(a.materials/(kind+'_color.png')).convert('RGB').resize((96,96),Image.Resampling.LANCZOS),float)
 val=src-src.mean(axis=(0,1));color=np.clip(palette_rgb(key)+val*.97,0,255).astype('uint8')
 io_=io.BytesIO();Image.fromarray(color).save(io_,format='PNG',optimize=True)
 iv=append_view(g,b,io_.getvalue());i=len(g.setdefault('images',[]));keyname=key.lstrip('#')
 g['images'].append({'bufferView':iv,'mimeType':'image/png','name':'NSProp_'+kind+'_'+keyname})
 j=len(g.setdefault('textures',[]));g['textures'].append({'source':i})
 cache[kind,key]=j;return j
def norm_scale(v,n,ratio):
 v[:]*=ratio;n[:]/=ratio;n[:]/=np.maximum(1e-8,np.linalg.norm(n,axis=1,keepdims=True))
def compress_axis(points,normal,axis,along,across):
 ctr=points.mean(0);A=across*np.eye(3)+(along-across)*np.outer(axis,axis)
 v=(points-ctr)@A+ctr;nv=normal@np.linalg.inv(A);return v,nv/np.maximum(np.linalg.norm(nv,axis=1,keepdims=True),1e-8)
def sculpt(g,b,m,q,basename):
 pos=array(g,b,q['attributes']['POSITION']);ni=q['attributes'].get('NORMAL')
 if ni is None:return False
 n=array(g,b,ni); orig=pos.copy()
 if basename=='workshop-r13':
  mname=m['name'];ii=array(g,b,q['indices'])
  for ix in islands(pos,ii):
   points=pos[ix].copy();norm=n[ix].copy();middle=(points.min(0)+points.max(0))/2;size=np.ptp(points,axis=0)
   v0,axes=np.linalg.eigh(np.cov(points.T));axis=axes[:,-1];new=points;nn=norm
   if mname in ('blue','red') and middle[2]>.5 and max(size)>.19 and v0[-1]>8*max(v0[-2],1e-7):
    new,nn=compress_axis(points,norm,axis,1.0,1.57) # substantial frame tubes, without moving end joints
   elif mname=='steel' and middle[2]>.5 and len(ix)<=90 and .18<max(size)<.33 and v0[-1]>300*max(v0[-2],1e-8):
    new,nn=compress_axis(points,norm,axis,1.,1.72) # stronger spokes
   elif mname=='brown' and middle[2]>.5 and max(size)>.18:
    # Saddle crown: a padded loaf silhouette instead of an almost flat triangular plate.
    ratio=np.array([1.13,1.68,1.13]);new=points-middle;nn=norm.copy();norm_scale(new,nn,ratio);new+=middle
   elif mname=='glass':
    ratio=np.array([1.35,1.38,1.35]);new=points-middle;nn=norm.copy();norm_scale(new,nn,ratio);new+=middle
   elif mname=='ivory':
    # Fenders gain breadth across wheel, not radius that would move axle relative to guard.
    new,nn=compress_axis(points,norm,axes[:,0],1.55,1.)
   elif mname=='wood' and middle[2]<.47 and .80<middle[1]<.93:
    new=points-middle;nn=norm.copy();norm_scale(new,nn,np.array([1.,1.36,1.]));new+=middle
   elif mname=='blue' and -.1<middle[2]<.45:  # visually heavy cast vise base and jaws
    new=points-middle;nn=norm.copy();norm_scale(new,nn,np.array([1.06,1.14,1.06]));new+=middle
   pos[ix]=new;n[ix]=nn
 elif basename in ('keeper-glazed-mug','keeper-enamel-kettle'):
  # Unified smooth silhouette warp on ALL materials including printed marks, preserving joins.
  y=pos[:,1].copy();h=.087 if basename=='keeper-glazed-mug' else .165
  k=.10 if basename=='keeper-glazed-mug' else .13
  f=1+k*np.sin(np.pi*y/h)**2
  df=k*np.pi/h*np.sin(2*np.pi*y/h)
  x=pos[:,0].copy();z=pos[:,2].copy()
  n[:,0]/=f;n[:,2]/=f;n[:,1]-=df*(x*n[:,0]+z*n[:,2]);n[:]/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8)
  pos[:,0]*=f;pos[:,2]*=f
 elif basename=='flashlight-r29':
  # Wider optical crown, rolled collars; matching smooth warp on lens, diode & reflector.
  y=pos[:,1].copy();u=np.clip((y-.042)/.048,0,1);f=1+.22*u*u*(3-2*u);df=.22*6*u*(1-u)/.048
  x=pos[:,0].copy();z=pos[:,2].copy();n[:,0]/=f;n[:,2]/=f;n[:,1]-=df*(x*n[:,0]+z*n[:,2]);n[:]/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8);pos[:,0]*=f;pos[:,2]*=f
 else:return False
 acc=g['accessors'][q['attributes']['POSITION']];acc['min']=pos.min(0).tolist();acc['max']=pos.max(0).tolist()
 return not np.array_equal(pos,orig)
def save(g,b,p):
 # After repainting in embedded GLBs discard ONLY texture/image entries not referenced by any material.
 # Never delete a separate project file or a print, UV or normal map that remains referenced.
 if 'textures' in g and not g.get('extensionsUsed'):
  tex_indices=set()
  def textures(n,key='',rewrite=None):
   if isinstance(n,dict):
    if 'index' in n and key.lower().endswith('texture'):
     if rewrite is None:tex_indices.add(n['index'])
     else:n['index']=rewrite[n['index']]
    for k,v in n.items():textures(v,k,rewrite)
   elif isinstance(n,list):
    for o in n:textures(o,key,rewrite)
  textures(g['materials']);selected=sorted(tex_indices)
  textures(g['materials'],rewrite={old:new for new,old in enumerate(selected)})
  g['textures']=[g['textures'][i] for i in selected]
  images=sorted({t['source'] for t in g['textures']});lookup={old:new for new,old in enumerate(images)}
  g['images']=[g['images'][i] for i in images]
  for t in g['textures']:t['source']=lookup[t['source']]
 # Remove orphaned attribute views after batch geometry surgery. Keep all buffers reachable
 # through accessor & image tables, including sparse data and any extension reference.
 used=set()
 def visit(node,rewrite=None):
  if isinstance(node,dict):
   for k,v in node.items():
    if k=='bufferView' and isinstance(v,int):
     if rewrite is None:used.add(v)
     else:node[k]=rewrite[v]
    else:visit(v,rewrite)
  elif isinstance(node,list):
   for o in node:visit(o,rewrite)
 visit(g)
 newbuf=bytearray();views=[];remap={}
 for k,v in enumerate(g['bufferViews']):
  if k not in used:continue
  start=v.get('byteOffset',0);data=b[start:start+v['byteLength']]
  newbuf.extend(b'\0'*(-len(newbuf)%4));v['byteOffset']=len(newbuf);newbuf.extend(data);remap[k]=len(views);views.append(v)
 g['bufferViews']=views;visit(g,remap);b=newbuf
 b.extend(b'\0'*(-len(b)%4));g['buffers'][0]['byteLength']=len(b)
 j=json.dumps(g,separators=(',',':'),ensure_ascii=False).encode();j+=b' '*(-len(j)%4)
 p.parent.mkdir(parents=True,exist_ok=True)
 p.write_bytes(struct.pack('<III',0x46546c67,2,len(j)+len(b)+28)+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(b),0x004e4942)+b)
manifest=[]
for f in sorted(p.rglob('*.glb')):
 if f.stem not in jobs:continue
 g,b=read(f);cache={};changed=[];geom=0;skips=[]
 for m in g['meshes']:
  for q in m['primitives']:geom+=sculpt(g,b,m,q,f.stem)
 if f.stem=='workshop-r13':
  from workshop_trim import workshop_trim
  workshop_trim(g,b,append_view)
 if f.stem=='keeper-furnishings-r11':
  from furniture_trim import trims
  trims(g,b,append_view)
 for i,m in enumerate(g['materials']):
  s=m['name'];rec=recipe(s);pbr=m.setdefault('pbrMetallicRoughness',{})
  # Preserve printed UX, opacity, glass and emission contracts.
  if not rec or m.get('alphaMode','OPAQUE')!='OPAQUE' or 'emissiveTexture' in m or max(m.get('emissiveFactor',[0]))>0:continue
  kind,key=rec
  if 'baseColorTexture' in pbr and 'polyethylene refuse bag' not in s.lower() and not ('wood' in kind or kind in ['leather','fabric'] and not any(l in s.lower() for l in ['gingham','rug','twill','wool card','rolled binding','card cloth'])):continue
  if 'baseColorTexture' in pbr and any(l in s.lower() for l in ['apron','coat','felt','print','print','book','journal']):continue
  # Only sample UV on eligible material if all its primitives supply UV. Otherwise vertex tint only.
  uv=all('TEXCOORD_0' in q['attributes'] for mesh in g['meshes'] for q in mesh['primitives'] if q.get('material')==i)
  if not uv:
   rgb=palette_rgb(key)/255;pbr['baseColorFactor']=[*(((rgb+.055)/1.055)**2.4).tolist(),1.]
  else:
   pbr['baseColorTexture']={'index':texture(g,b,cache,kind,key)};pbr['baseColorFactor']=[1.,1.,1.,1.]
  if kind=='painted_metal':pbr['metallicFactor']=.24;pbr['roughnessFactor']=.47
  if kind=='steel':pbr['metallicFactor']=.65;pbr['roughnessFactor']=.43
  if kind=='rubber':pbr['roughnessFactor']=.83
  changed.append(s)
 if changed or geom:
  dest=dst/f.relative_to(a.base);save(g,b,dest)
  manifest.append({'asset':str(f.relative_to(a.base)),'materials':changed,'sculpted_primitives':int(geom),'source_bytes':f.stat().st_size,'output_bytes':dest.stat().st_size})
(dst/'qa').mkdir(exist_ok=True,parents=True);(dst/'qa/prop-art-manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=1))
print('Assets',len(manifest),'materials',sum(len(o['materials']) for o in manifest),'sculpted surfaces',sum(o['sculpted_primitives'] for o in manifest),'extra GLB bytes',sum(o['output_bytes']-o['source_bytes'] for o in manifest))
