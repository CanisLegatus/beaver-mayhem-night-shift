"""Non-destructive Night Shift character sculpt pass. glTF +Y up, metres.
Usage: python tools/art/author_night_cast.py BASE OUTPUT. Base remains untouched.
Preserves original skeletons, animations, morph names, scene and gameplay paths.
"""
from pathlib import Path
import numpy as np, math, json, struct, sys, io
from PIL import Image,ImageFilter,ImageEnhance
base,out=map(Path,sys.argv[1:3])
if base.resolve()==out.resolve():raise ValueError("use a separate output directory")
DT={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}
TYP={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4'}
def rgb(h):
 a=np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
 return np.where(a<.04045,a/12.92,((a+.055)/1.055)**2.4)
class GL:
 def __init__(s,file):
  b=file.read_bytes();n=struct.unpack_from('<I',b,12)[0];s.j=json.loads(b[20:20+n]);s.b=bytearray(b[28+n:]);s.added=0
 def get(s,i):
  a=s.j['accessors'][i];v=s.j['bufferViews'][a['bufferView']];d=np.dtype(DT[a['componentType']]);q={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
  return np.ndarray((a['count'],q),d,s.b,v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',d.itemsize*q),d.itemsize))
 def data(s,raw):
  s.b.extend(b'\0'*(-len(s.b)%4));v={'buffer':0,'byteOffset':len(s.b),'byteLength':len(raw)};s.b.extend(raw);s.j['bufferViews'].append(v);return len(s.j['bufferViews'])-1
 def acc(s,array,typ,bounds=False):
  a=np.array(array,dtype=DT[typ]);n=len(a);a=a.reshape(n,-1);q={'bufferView':s.data(a.tobytes()),'componentType':typ,'type':TYP[a.shape[1]],'count':n}
  if bounds:q.update(min=a.min(0).tolist(),max=a.max(0).tolist())
  s.j['accessors'].append(q);return len(s.j['accessors'])-1
 def save(s,p):
  # Compact replaced image buffers: no duplicated or stale image bytes in APK.
  buf=s.b;new=bytearray()
  for v in s.j['bufferViews']:
   a=v.get('byteOffset',0);new.extend(b'\0'*(-len(new)%4));v['byteOffset']=len(new);new.extend(buf[a:a+v['byteLength']])
  s.b=new;s.j['buffers'][0]['byteLength']=len(new);s.b.extend(b'\0'*(-len(s.b)%4));j=json.dumps(s.j,separators=(',',':'),ensure_ascii=False).encode();j+=b' '*(-len(j)%4)
  p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(s.b),len(j),0x4e4f534a)+j+struct.pack('<II',len(s.b),0x004e4942)+s.b)
 def paint(s):
  for m in s.j['materials']:
   p=m.setdefault('pbrMetallicRoughness',{});n=m['name'].lower()
   if nt:=m.get('normalTexture'):nt['scale']=.25
   if 'baseColorTexture' not in p:continue
   im=s.j['images'][s.j['textures'][p['baseColorTexture']['index']]['source']]
   if 'bufferView'not in im:continue
   vi=im['bufferView'];v=s.j['bufferViews'][vi]
   if v.get('painted'):continue
   a=v.get('byteOffset',0);img=Image.open(io.BytesIO(s.b[a:a+v['byteLength']])).convert('RGBA');img.thumbnail((768,768));alpha=img.getchannel('A');img=img.convert('RGB')
   img=img.filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.SMOOTH);img=ImageEnhance.Color(img).enhance(1.13)
   if alpha.getextrema()!=(255,255):img.putalpha(alpha)
   data=io.BytesIO();img.save(data,format='PNG');s.b.extend(b'\0'*(-len(s.b)%4));v.update(byteOffset=len(s.b),byteLength=len(data.getvalue()),painted=True);s.b.extend(data.getvalue());im['mimeType']='image/png'
  for v in s.j['bufferViews']:v.pop('painted',None)
class Sculpt:
 def __init__(s):s.pos=[];s.n=[];s.c=[];s.i=[];s.j=[]
 def form(s,o,r,col,bone=3,shear=(0,0),point=0,tilt=0,roll=0,res=14,rows=9):
  # Closed lathed asymmetric organic lobes. Welded poles, smooth area-weighted normals.
  o=np.array(o);r=np.array(r);p=[];f=[];pig=[];cr,sr=np.cos(roll),np.sin(roll);ct,st=np.cos(tilt),np.sin(tilt)
  for j in range(rows+1):
   t=1-j*2/rows;radius=(1-t*t)**.5*(1+point*t);count=1 if j in (0,rows) else res
   for k in range(count):
    ang=2*math.pi*k/res;x=r[0]*radius*np.cos(ang)+shear[0]*t;y=r[1]*t;z=r[2]*radius*np.sin(ang)+shear[1]*t
    x,y=x*ct-y*st,x*st+y*ct;y,z=y*cr-z*sr,y*sr+z*cr;p.append([x+o[0],y+o[1],z+o[2]])
    pig.append(rgb(col)*(.86+.14*(t+1)/2+.035*radius*np.cos(ang+.7)))
  for k in range(res):
   h=(k+1)%res;f.append([0,1+h,1+k])
   for j in range(rows-2):
    a=1+j*res+k;b=1+j*res+h;f.extend([[a,b,a+res],[b,b+res,a+res]])
   a=1+(rows-2)*res;f.append([a+k,a+h,len(p)-1])
  p=np.array(p);f=np.array(f);norm=np.zeros_like(p)
  for tri in f:
   a,b,c=p[tri];norm[tri]+=np.cross(b-a,c-a)
  norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-10)
  s.i.extend((f+len(s.pos)).ravel());s.pos.extend(p);s.n.extend(norm);s.c.extend(np.clip(pig,0,1));s.j.extend([bone]*len(p))
 def add(s,g,mesh=0,skin=True,node=False):
  j=g.j;attrs={'POSITION':g.acc(s.pos,5126,True),'NORMAL':g.acc(s.n,5126),'COLOR_0':g.acc(s.c,5126)}
  if skin:
   attrs.update(JOINTS_0=g.acc([[k,0,0,0] for k in s.j],5121),WEIGHTS_0=g.acc([[1.,0,0,0]]*len(s.j),5126))
  j['materials'].append({'name':'NightShift sculpted pigment','pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':.72}})
  q={'attributes':attrs,'indices':g.acc(s.i,5123),'material':len(j['materials'])-1}
  if node:
   j['meshes'].append({'name':'AuthoredCharacterPlanes','primitives':[q]});j['nodes'].append({'name':'SculptedCoatPlanes','mesh':len(j['meshes'])-1});j['scenes'][0]['nodes'].append(len(j['nodes'])-1)
  else:j['meshes'][mesh]['primitives'].append(q)
  g.added+=len(s.i)//3

def beaver(a,thief=False):
 # Original head axis is +X. Cheek tufts flare behind the nose; no large whisker cards.
 y=1.53
 for side in [-1,1]:
  def F(x,h,z,w,t,d,c,**kw):a.form((x,h,z*side),(w,t,d),c,**kw)
  if not thief:
   for i in range(3):F(.04-i*.037,y-.032-i*.012,.141-i*.006,.063,.071-i*.006,.052,'A7512B' if i%2 else 'BC6935',point=.46,shear=(.025,.012*side),roll=.20*side)
   F(.218,y-.058,.059,.093,.069,.076,'DE9756',point=.26,tilt=-.22)
   F(.292,y-.039,.008,.030,.025,.042,'382934')
   F(.248,y-.108,.023,.023,.031,.018,'F1D294',point=.1)
  # Film-style eyes are layered inclined volumes inset into the native orbit, with strong brows.
  xc=.105 if not thief else .202;zc=.115 if not thief else .094
  F(xc,y+.038,zc,.044,.040,.048,'F2D299')
  F(xc+.033,y+.037,zc+.012,.023,.028,.027,'88532D')
  F(xc+.048,y+.037,zc+.015,.014,.023,.018,'262536')
  F(xc+.059,y+.049,zc+.020,.006,.007,.006,'FAE9BA',res=8,rows=5)
  F(xc-.003,y+.074,zc,.053,.019,.052,'502E29',point=.37,tilt=.20,roll=.26*side)
  # Thick top lid, draped over the orbital volume rather than a floating ring.
  F(xc+.033,y+.057,zc+.012,.031,.012,.030,'A65D38' if not thief else '39433D',point=.25,tilt=.16,roll=.18*side)
  if not thief:
   F(.176,y-.025,.135,.06,.053,.045,'C67B46',point=.49,shear=(.019,.009*side),tilt=-.58,roll=.20*side)
   F(.099,y-.073,.166,.057,.058,.041,'AE6036',point=.35,shear=(.018,.013*side),tilt=-.43)
   F(.095,y-.116,.133,.067,.041,.046,'BE6E3A',point=.38,shear=(.022,.008*side),tilt=-.35)
  if not thief:
   F(-.014,1.676,.159,.024,.053,.039,'B46944',roll=.25*side)
   F(.177,1.18,.081,.013,.046,.017,'C58438',bone=2,tilt=-.13)
   for i in range(2):F(.138-i*.014,1.048-i*.026,.167,.022,.009,.040,'456579',bone=2,tilt=.14)

def raccoon(a):
 for side in [-1,1]:
  def F(x,y,z,rx,ry,rz,c,**kw):a.form((x*side,y,z),(rx,ry,rz),c,**kw)
  F(.086,.311,-.356,.054,.044,.051,'34414B',roll=-.3*side)
  F(.082,.316,-.394,.027,.027,.013,'E8C898')
  F(.081,.315,-.402,.022,.024,.014,'976837')
  F(.079,.316,-.414,.012,.017,.007,'1D2734')
  F(.074,.325,-.420,.004,.005,.003,'FFE7BA',res=8,rows=5)
  F(.091,.350,-.376,.043,.014,.025,'B2A991',point=.24,tilt=-.24*side)
  F(.086,.337,-.408,.030,.010,.015,'454C53',tilt=-.10*side)
  F(.105,.273,-.355,.049,.043,.036,'C2B89C',point=.53,shear=(-side*.030,.003),tilt=-.57*side)
  for i in range(3):F(.114+i*.006,.293+i*.011,-.327+i*.021,.046,.040,.035,['C4BC9F','9D9F95','879299'][i],point=.50,shear=(-side*.018,0),tilt=-.35*side)
  F(.036,.278,-.438,.037,.034,.035,'E2CDA5');F(.111,.384,-.304,.027,.036,.027,'B68D78',point=-.34)
 a.form((0,.292,-.478),(.032,.024,.022),'252B35')
def dogface(a):
 for side in [-1,1]:
  for i in range(3):
   a.form((-.026-i*.016,.008+i*.014,side*(.061+i*.006)),(.035,.044,.029),['A85D35','BB7543','AB6737'][i],0,point=.55,shear=(.013,-side*.006),roll=side*.19)
  a.form((.053,.089,.040*side),(.025,.010,.025),'985732',0,point=.32,shear=(.006,.003*side),roll=.20*side)
  a.form((-.069,.026,.097*side),(.042,.030,.030),'CB864F',0,point=.52,tilt=-.38,roll=.28*side)
  a.form((.116,.028,.025*side),(.029,.020,.023),'DC9B64',0,point=.15)
def chest(a):
 for s in [-1,1]:
  for i in range(3):
   a.form((.183-i*.012,.390+i*.019,.069*s),(.036,.059,.032),['BB7849','BD7B49','CF9256'][i],4,point=.56,roll=s*.28,shear=(.010,-s*.005))

def protective_gear(a,helmet):
 # Die-struck paw-service seal. Physical embossed form; follows the existing garment.
 x,y,z=(.170,.385,0.) if helmet else (.044,.028,0.)
 k=.78 if helmet else 1.
 def tab(dx,dy,dz,rx,ry,rz,col):a.form((x+dx*k,y+dy*k,z+dz*k),(rx*k,ry*k,rz*k),col,0,res=10,rows=7)
 tab(0,0,0,.009,.038,.045,'AF7E42');tab(.006,.001,0,.007,.033,.040,'334E63')
 tab(.011,-.005,0,.004,.012,.014,'E0AD60')
 for dy,dz in [(.008,-.017),(.016,-.006),(.016,.006),(.008,.017)]:tab(.011,dy,dz,.004,.005,.0045,'E0AD60')

def pigments(g,fn):
 # Preserve unique material binding/texture names used by the live scripts.
 for mat in g.j["materials"]:
  n=mat["name"].lower();p=mat.setdefault("pbrMetallicRoughness",{})
  for key,col,rough in [("response textile navy","263C58",.86),("graphite textile reinforcement","26323D",.82),("hazard yellow","DCA94B",.64),("muted edge trim","54757B",.76),("vulcanized rubber","293443",.81),("blackened brass","A57940",.48),("nostril","332A30",.69)]:
   if key in n and "baseColorTexture" not in p:p.update(baseColorFactor=[*rgb(col),1.],roughnessFactor=rough)
  if "weathered olive canvas" in n:
   # Dye the existing detail atlas, without altering zips, leather or body.
   p["baseColorFactor"]=[.38,.68,.85,1.]
  if "baked vertex pigment" in n:p["roughnessFactor"]=.86

def finger(a,points,radii,pigment):
 # Welded ring sweep, tapered claws and padded knuckles; one closed draw surface.
 t=np.asarray(points);rr=np.asarray(radii);start=len(a.pos);n=10;pts=[];ids=[]
 for k,o in enumerate(t):
  d=t[min(k+1,len(t)-1)]-t[max(k-1,0)];d=d/np.linalg.norm(d)
  side=np.cross(d,[0,0,1.]);side/=np.linalg.norm(side);up=np.cross(d,side)
  for j in range(n):
   alpha=2*np.pi*j/n;normal=side*np.cos(alpha)+up*np.sin(alpha);pts.append(o+rr[k]*normal);a.n.append(normal);a.c.append(rgb(pigment)*(.92+.06*np.sin(alpha)));a.j.append(0)
 for k in range(len(t)-1):
  for j in range(n):
   u=k*n+j;v=k*n+(j+1)%n;ids.extend([u,v,u+n,v,v+n,u+n])
 for j in range(1,n-1):ids.extend([0,j+1,j,(len(t)-1)*n,(len(t)-1)*n+j,(len(t)-1)*n+j+1])
 a.i.extend(start+np.array(ids));a.pos.extend(pts)

def make_paw():
 a=Sculpt()
 a.form((.035,-.011,.010),(.030,.024,.044),'A65F35',0,roll=-.20,shear=(.011,.001))
 a.form((.068,-.046,.043),(.044,.045,.055),'253C58',0,tilt=-.58)
 a.form((.055,-.032,.034),(.033,.027,.049),'53697A',0,tilt=-.67)
 for i in range(4):
  z=-.025+i*.017;short=1.-i*.065;pts=[(.033,-.006,z),(.028,-.016,z),(.011,-.022,z),(-.003,-.021,z),(-.015*short,-.015,z),(-.019*short,-.005,z)]
  finger(a,pts,[.009,.010,.009,.009,.007,.0045],['C57A45','B56938','BD7142','AB6339'][i])
  a.form((-.018*short,-.004,z),(.0032,.005,.0032),'6A4D3D',0,tilt=.25,res=8,rows=4)
 finger(a,[(.041,.002,-.004),(.033,.012,-.019),(.018,.019,-.026),(.001,.022,-.027),(-.006,.019,-.027)],[.012,.013,.012,.008,.004],'CF8950')
 g=GL.__new__(GL);g.b=bytearray();g.added=0;g.j={'asset':{'version':'2.0','generator':'Night Shift character workshop'},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'materials':[],'accessors':[],'bufferViews':[],'buffers':[{}]}
 a.add(g,skin=False,node=True);g.j['nodes'][0]['name']='KeeperPaw';g.save(out/'assets/nightshift/art/characters/flashlight_paw.glb')

def main():
 d=Path("assets/jobs/guard")
 make_paw()
 records=[]
 for fn,artist,mode in [
 ("raccoon/raccoon.glb",raccoon,"rig"),("raccoon/raccoon-low.glb",raccoon,"rig"),
 ("zhuchka-rigged.glb",chest,"rig"),("zhuchka-rigged-low.glb",chest,"rig"),
 ("zhuchka-release-face.glb",dogface,"static"),
 ("raccoon/response/response-helmet.glb",lambda a:protective_gear(a,True),"static"),("raccoon/response/response-vest.glb",lambda a:protective_gear(a,False),"static"),
 ("supply/courier_rebound.glb",beaver,"rig"),("yard-raincoat.glb",lambda a:beaver(a,True),"rig")]:
  p=d/fn;g=GL(base/p);g.paint();pigments(g,fn);a=Sculpt()
  if 'low' in fn:
   original=a.form
   def low(*args,**kwargs):
    kwargs['res']=8;kwargs['rows']=5; return original(*args,**kwargs)
   a.form=low
  artist(a)
  if "zhuchka-rigged" in fn:
   # Avoid the existing runtime head-trimmer rebuilding the authored coat LOD.
   from copy import deepcopy
   mi=len(g.j['meshes']);g.j['meshes'].append({'name':'Stylized Ruff','primitives':[]});src=next(n for n in g.j['nodes'] if n.get('mesh')==0)
   nd=deepcopy(src);nd.update(name='NightShiftRuff',mesh=mi);nd.pop('children',None);ix=len(g.j['nodes']);g.j['nodes'].append(nd);srcix=g.j['nodes'].index(src)
   parent=next((n for n in g.j['nodes'] if srcix in n.get('children',[])),None)
   if parent is not None:parent['children'].append(ix)
   else:g.j['scenes'][0]['nodes'].append(ix)
   a.add(g,mesh=mi)
  else:a.add(g,skin=mode=='rig',node=mode=='static')
  g.save(out/p)
  records.append((str(p),g.added))
 print(records)
if __name__=='__main__':main()
