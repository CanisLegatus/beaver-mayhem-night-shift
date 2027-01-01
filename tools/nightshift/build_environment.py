"""Rebuild Night Shift's painterly joinery and yard kit in original Godot metre-space.
Source only; generated GLBs ship. Run from repository root with numpy/scipy installed.
"""
from pathlib import Path
import json, struct, itertools, math
from collections import defaultdict
import numpy as np
from scipy.spatial import ConvexHull
ROOT=Path('assets/nightshift/art/environment');ROOT.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(42)
# Chamfered faces, true planar mitres and eight corner facets. One hull computed offline.
v=np.array([np.array(p)*s for p in set(itertools.permutations([1.,.80,.80])) for s in itertools.product([-1,1],repeat=3)])
h=ConvexHull(v); faces=[]
for ids,e in zip(h.simplices,h.equations):
 a,b,c=v[ids]
 if np.dot(np.cross(b-a,c-a),e[:3])<0:ids=ids[[0,2,1]]
 faces.append((ids,e[:3]))
pal={'teal':('315e66',.68,.04),'enamel':('395b69',.47,.34),'blue':('274857',.51,.35),'ivory':('cbb688',.69,.06),'iron':('384450',.54,.50),'wood':('925735',.78,.03),'stone':('777d80',.87,.02),'paver':('606c72',.77,.04),'roof':('40586a',.58,.22),'brick':('a46248',.88,.0),'brass':('b88b4a',.41,.63),'dark':('394149',.81,.08)}
def lin(a):return ((a+.055)/1.055)**2.4
SECTOR_STATES=[{'bit_generator': 'PCG64', 'state': {'state': 274674114334540486603088602300644985544, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 45342206775459714514805635519735197061, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 153855226693314024343079078081769089374, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 6346570022620071177072324996926321510, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 99407547563180858370380769157114142680, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 99407547563180858370380769157114142680, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 99407547563180858370380769157114142680, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 99407547563180858370380769157114142680, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 90569379902975527457604128738405919126, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 223933867171894658726408991503750578244, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 223933867171894658726408991503750578244, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 223933867171894658726408991503750578244, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 223933867171894658726408991503750578244, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 223933867171894658726408991503750578244, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 223933867171894658726408991503750578244, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 3906502653825831485749613239869481206, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}, {'bit_generator': 'PCG64', 'state': {'state': 93287614750275092378389891511336410184, 'inc': 332724090758049132448979897138935081983}, 'has_uint32': 0, 'uinteger': 0}]
SECTOR_INDEX=0
class Sector:
 def __init__(self):
  global SECTOR_INDEX
  if SECTOR_INDEX<len(SECTOR_STATES):rng.bit_generator.state=SECTOR_STATES[SECTOR_INDEX]
  SECTOR_INDEX+=1
  self.geo=defaultdict(list)
 def box(self,p,size,r,mat,roll=0,yaw=0,tone=1):
  size=np.array(size);r=min(r,min(size)*.48)
  pts=np.sign(v)*(size/2-(abs(v)<.95)*r)
  cr,sr=np.cos(roll),np.sin(roll);cy,sy=np.cos(yaw),np.sin(yaw)
  R=np.array([[cy,-sy*sr,sy*cr],[0,cr,sr],[-sy,-cy*sr,cy*cr]]) # horizontal pitch is around x
  pts=pts@R.T+np.array(p)
  for ids,n in faces:
   n=n@R.T
   # Matte wear around mitres/edges, continuous gradient per piece rather than per triangle.
   chamfer=0.1 if sum(abs(n)>.01)>1 else 0
   self.poly(pts[ids],n,mat,tone+chamfer)
 def poly(self,pts,n,mat,tone):
  n=np.array(n); pts=np.array(pts);k=np.argmax(abs(n)); axes=[[2,1],[0,2],[0,1]][k]
  for p in pts:
   c=np.clip((.87+.04*np.sin(np.dot(p,[.44,.72,.26]))+.04*min(1.7,max(-1,p[1]))) *tone,.6,1.25)
   self.geo[mat].append((p,n,p[axes],min(1,c)))
 def panel(self,p,length,height,normal='x',m='teal',tilt=0):
  # Boards have mass, seams, individual tint and a controlled stagger of plank ends.
  x,y,z=p; row=0; step=.195
  while row*step<height-.05:
   hh=min(step,height-row*step); yr=y+(row*step)+hh*.5
   a=-length/2; stops=[-length/2+length*(.31 if row%3==0 else .58 if row%3==1 else .79),length/2]
   for b in stops:
    if normal=='x':at=(x,yr,z+(a+b)*.5);dims=(.065,hh-.007,b-a-.009)
    else:at=(x+(a+b)*.5,yr,z);dims=(b-a-.009,hh-.007,.065)
    self.box(at,dims,.009,m,tone=rng.uniform(.89,1.07));a=b
   row+=1
 def export(self,name):
  blob=bytearray();j={'asset':{'version':'2.0','generator':'Night Shift joinery workshop'},'buffers':[{}],'bufferViews':[],'accessors':[],'meshes':[],'nodes':[],'scenes':[{'nodes':[]}],'scene':0,'materials':[]}
  def acc(val,dtype,ctype,typ):
   a=np.ascontiguousarray(val,dtype=dtype);off=len(blob);blob.extend(a.tobytes());blob.extend(b'\0'*(-len(blob)%4))
   ix=len(j['bufferViews']);j['bufferViews'].append(dict(buffer=0,byteOffset=off,byteLength=a.nbytes))
   d=dict(bufferView=ix,componentType=ctype,count=len(a),type=typ)
   if typ=='VEC3':d.update(min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist())
   j['accessors'].append(d);return len(j['accessors'])-1
  for mat,verts in self.geo.items():
   P,N,U,C=zip(*verts)
   # Indexed normals preserve flat faces, keep geometry compact.
   dat=np.round(np.column_stack((P,N,U,C)),5);dat,ind=np.unique(dat,axis=0,return_inverse=True)
   c0,r,m=pal[mat];c=lin(np.array(bytes.fromhex(c0).hex() and list(bytes.fromhex(c0)))/255)
   j['materials'].append({'name':'NightShift '+mat,'pbrMetallicRoughness':{'baseColorFactor':[*c,1],'roughnessFactor':r,'metallicFactor':m}})
   attr=dict(POSITION=acc(dat[:,:3],'<f4',5126,'VEC3'),NORMAL=acc(dat[:,3:6],'<f4',5126,'VEC3'),TEXCOORD_0=acc(dat[:,6:8],'<f4',5126,'VEC2'),COLOR_0=acc(np.tile(dat[:,8,None],(1,3)),'<f4',5126,'VEC3'))
   i=len(j['meshes']);j['meshes'].append(dict(name=name+' '+mat,primitives=[dict(attributes=attr,indices=acc(ind,'<u2' if len(dat)<65536 else '<u4',5123 if len(dat)<65536 else 5125,'SCALAR'),material=i)]));j['nodes'].append(dict(name=name+' '+mat,mesh=i));j['scenes'][0]['nodes'].append(i)
  j['buffers'][0]['byteLength']=len(blob);x=json.dumps(j,separators=(',',':')).encode();x+=b' '*(-len(x)%4)
  f=ROOT/(name+'.glb');f.write_bytes(struct.pack('<III',0x46546c67,2,28+len(x)+len(blob))+struct.pack('<I4s',len(x),b'JSON')+x+struct.pack('<I4s',len(blob),b'BIN\0')+blob);print(f,len(blob),sum(len(q) for q in self.geo.values())//3)
def bolts(s,x,y,z,yaw=0):
 s.box((x,y,z),(.036,.039,.037),.013,'brass',yaw=yaw)
def pier(s,x,z):
 # Rounded cast column on a substantial rounded concrete shoe. A modest
 # 10-sided lathe, shared per palette, avoids aliasing and square primitive
 # silhouettes without expensive closeup-specific subdivisions.
 s.box((x,.16,z),(.31,.33,.31),.039,'stone')
 def lathe(profile,mat):
  n=10
  for k in range(len(profile)-1):
   r0,y0=profile[k];r1,y1=profile[k+1]
   for i in range(n):
    a=math.tau*i/n;b=math.tau*(i+1)/n
    q=[np.array([x+r0*math.cos(a),y0,z+r0*math.sin(a)]),np.array([x+r0*math.cos(b),y0,z+r0*math.sin(b)]),np.array([x+r1*math.cos(b),y1,z+r1*math.sin(b)]),np.array([x+r1*math.cos(a),y1,z+r1*math.sin(a)])]
    if abs(r0-r1)<1.e-6 and abs(y0-y1)<1.e-6:continue
    for tri in [[q[0],q[1],q[2]],[q[0],q[2],q[3]]]:
     normal=np.cross(tri[1]-tri[0],tri[2]-tri[0]);ln=np.linalg.norm(normal)
     if ln<1.e-7:continue
     normal/=ln
     if np.dot(normal,np.array([(y1-y0)*math.cos((a+b)*.5),r0-r1,(y1-y0)*math.sin((a+b)*.5)]))<0:normal=-normal;tri=tri[::-1]
     s.poly(tri,normal,mat,1.015)
 lathe([(.115,.302),(.134,.335),(.119,.42),(.119,1.75),(.116,1.93)],'blue')
 lathe([(.120,.405),(.138,.440),(.120,.480)],'iron')
 lathe([(.120,1.615),(.137,1.65),(.120,1.69)],'iron')
 lathe([(.116,1.91),(.142,1.941),(.142,1.994),(.105,2.033),(0.,2.057)],'enamel')
def fence(s,x,z0,z1):
 d=1 if x<0 else -1
 for z in np.linspace(z0,z1,max(2,round(abs(z1-z0)/2.05)+1)):pier(s,x,z)
 for y in (.40,1.67):
  s.box((x+.064*d,y,(z0+z1)/2),(.07,.105,z1-z0),.012,'blue')
def tiles(s,x,z,w,l,yt=.067):
 # Staggered cast pavers, interrupted joints, low curb with separate raised arrises.
 rows=math.ceil(l/.83);cols=math.ceil(w/.91)
 for iz in range(rows):
  a=-w/2; step=w/cols
  for b in list(np.arange(a+step*(.5 if iz%2 else 1), w/2-.01,step))+[w/2]:
   if b<=a:continue
   s.box((x+(a+b)*.5,yt-.018,z-l/2+(iz+.5)*l/rows),(b-a-.014,.036,l/rows-.015),.012,'paver',tone=rng.uniform(.86,1.12));a=b
def roofedge(s,x,z0,z1):
 for z in np.linspace(z0,z1,8):
  s.box((x,2.32,z),(.23,.18,.12),.018,'wood')
  s.box((x,2.245,z),(.15,.16,.13),.016,'teal')
for side in [-1,1]:
 s=Sector();fence(s,side*8.01,-16.88,3.04 if side>0 else 5.55)
 for a,b in [(-7.75,-2.36),(2.36,7.75)]:
  if np.sign(a)!=side:continue
  for x in np.linspace(a,b,4):pier(s,x,5.63)
  for y in [.4,1.67]:s.box(((a+b)/2,y,5.569),(b-a,.105,.07),.011,'blue')
 # Original twin service pipes are measured, not arbitrary bench decorations:
 # steel axis x=side*4.57, y=.140/.270, z=-5.85..-2.16; three existing
 # concrete footings x=side*4.37..4.77, top=.113. Put a small support
 # riser on each actual concrete block, behind the upper pipe clamp.
 for z in [-5.62,-4.05,-2.45]:
  x=side*4.68
  s.box((x,.123,z),(.120,.028,.155),.009,'stone')
  s.box((x,.210,z),(.052,.182,.056),.010,'iron')
  s.box((side*4.625,.275,z),(.135,.047,.061),.009,'blue')
  for dz in [-.050,.050]:s.box((x,.145,z+dz),(.029,.031,.030),.006,'brass')
 # The access route around both sides, not across the vehicle or pedestrian gates.
 # Existing beveled flagstone route retained; overlay caused crossing edge artifacts.
 s.export('perimeter_'+('west' if side<0 else 'east'))
s=Sector()
# Workshop clapboard revision. The source inner wall/doors remain physical;
# the new relief consists exclusively of continuous thick canted timber.
def clapboard(s,x,y,z,span,height):
 rows=math.ceil(height/.195)
 for row in range(rows):
  hh=min(.195,height-row*.195)
  if hh<.055:continue
  yr=y+row*.195+hh*.5
  lo=z-span*.5; end=z+span*.5
  cuts=[lo,lo+span*(.33 if row%3==0 else .60 if row%3==1 else .76),end]
  for a,b in zip(cuts,cuts[1:]):
   # Thin shadow line at upper overlap and a rounded lower outer shoulder.
   # The back remains flush to the source face; no protrusion beyond .055 m.
   top=hh*.5-.004; bot=-hh*.5+.002
   profile=np.array([[-.034,bot+.006],[-.034,top-.006],[-.024,top],[.020,top],[.027,top-.011],[.049,bot+.019],[.043,bot+.005],[.029,bot],[-.024,bot]])
   ring0=np.array([[x+dx,yr+dy,a+.006] for dx,dy in profile])
   ring1=np.array([[x+dx,yr+dy,b-.006] for dx,dy in profile])
   tone=rng.uniform(.91,1.08)
   for i in range(len(profile)):
    j=(i+1)%len(profile)
    v0,v1,v2,v3=ring0[i],ring0[j],ring1[j],ring1[i]
    n=np.cross(v1-v0,v2-v0);n/=np.linalg.norm(n)
    # Outward test against the ring centroid.
    if np.dot(n,(v0+v1)*.5-ring0.mean(0))<0:n=-n;inds=[[v0,v2,v1],[v0,v3,v2]]
    else:inds=[[v0,v1,v2],[v0,v2,v3]]
    bright=1.11 if n[0]>.05 and abs(n[1])>.1 else 1.
    for tri in inds:s.poly(tri,n,'teal',tone*bright)
   for verts,normal in [(ring0,(0,0,-1)),(ring1,(0,0,1))]:
    for k in range(1,len(profile)-1):
     tri=verts[[0,k,k+1]]
     if np.dot(np.cross(tri[1]-tri[0],tri[2]-tri[0]),normal)<0:tri=tri[::-1]
     s.poly(tri,normal,'teal',tone*.93)
clapboard(s,-6.51,.13,-.018,3.144,2.40)
clapboard(s,-6.51,.13,2.262,1.416,1.26)
for z in [-1.62,.45,1.555]:
 s.box((-6.455,1.30,z),(.105,2.30,.115),.018,'teal')
 for y in [.31,1.22,2.27]:bolts(s,-6.394,y,z)
# One surveyed continuous foundation plinth, not two overlapping strips.
s.box((-6.48,.174,.69),(.18,.32,4.68),.027,'stone')
# Continuous structural beam fully above the real pendant light's low lens.
# Source small cover y2.46..2.56 and x-6.52..-6.24; tie the upper added awning
# into that profile with solid coloured fascia rather than open duplicate slats.
s.box((-6.388,2.637,.69),(.29,.145,4.64),.027,'wood')
s.box((-6.318,2.696,.69),(.34,.078,4.68),.017,'enamel')
# A narrow continuous drip edge on the front, with no massive hanging blocks.
s.box((-6.137,2.705,.69),(.063,.082,4.71),.018,'blue')
# R4 surveyed four original curb blocks: same x envelope [-4.935,-4.765],
# common crest .120 and z extent -2.05..5.12. Their 30 mm open joints read
# as broken floating strips. This single cast coping hugs the same curb;
# +5 mm in height and +3 mm each side are appearance only (old colliders stay).
s.box((-4.85,.06,2.435),(.176,.13,8.97),.018,'paver',tone=.98)
s.export('workshop_bay')
s=Sector()
# R7 cabin siding: thick long-length weatherboards rather than the short
# alternating brick-pattern pieces in previous pass. All spans terminate
# at physical door/window/vent reveals; a continuous wood backing makes
# the narrow real lap-shadow lines opaque and prevents sky/light holes.
def wall_span(s,axis,coord,lo,hi,y0,y1,sign,mat='teal'):
 if hi-lo<.08 or y1-y0<.04:return
 mids=(lo+hi)*.5
 # Depth is defined in outward face normal; no collision or wall anchor moves.
 def pos(depth,y,t):
  return np.array([coord+sign*depth,y,t] if axis=='x' else [t,y,coord+sign*depth])
 # Concealed body behind the boards, not a second visible material shell.
 center=pos(-.025,(y0+y1)*.5,mids)
 dims=(.034,y1-y0,hi-lo) if axis=='x' else (hi-lo,y1-y0,.034)
 s.box(center,dims,.004,'wood',tone=.87)
 step=.211; count=math.ceil((y1-y0)/step)
 for row in range(count):
  y=y0+row*step; hh=min(step,y1-y)
  if hh<.035:continue
  # Soft profile: broad subtly curved face with a pronounced rounded lower
  # lip, tight top lap and backed end-grain. One board per real structural bay.
  bot=y+.0015;top=y+hh-.0015
  profile=[(-.034,bot+.007),(-.034,top-.007),(-.025,top),(.020,top),(.030,top-.012),(.047,bot+.025),(.044,bot+.012),(.035,bot+.003),(.019,bot),(-.024,bot)]
  rings=[np.array([pos(d,yy,t) for d,yy in profile]) for t in (lo+.003,hi-.003)]
  tone=rng.uniform(.94,1.055)
  for i in range(len(profile)):
   j=(i+1)%len(profile);a,b,c,d=rings[0][i],rings[0][j],rings[1][j],rings[1][i]
   normal=np.cross(b-a,c-a);normal/=np.linalg.norm(normal)
   if np.dot(normal,(a+b)*.5-rings[0].mean(0))<0:normal=-normal;triangles=[[a,c,b],[a,d,c]]
   else:triangles=[[a,b,c],[a,c,d]]
   accent=1.055 if abs(normal[1])>.10 else 1.
   for tri in triangles:s.poly(tri,normal,mat,tone*accent)
  for q,polarity in [(rings[0],-1),(rings[1],1)]:
   n=np.array([0,0,polarity] if axis=='x' else [polarity,0,0])
   for k in range(1,len(profile)-1):
    tri=q[[0,k,k+1]]
    if np.dot(np.cross(tri[1]-tri[0],tri[2]-tri[0]),n)<0:tri=tri[::-1]
    s.poly(tri,n,mat,tone*.94)
# Geometry aperture and vent cut coordinates from the baseline shell.
for z,door,win in [(-4.51,(-2.44,-1.56),(-.95,.95)),(-.82,(-.49,.56),None)]:
 sign=-1 if z<-2 else 1
 cuts=sorted([(-2.72,-2.72),(2.72,2.72),door]+([win] if win else []))
 for (_,a),(b,_) in zip(cuts,cuts[1:]):
  if b>a+.10:
   if win and a<1.53 and b>2.05:
    for l,r in [(a,1.53),(2.05,b)]:wall_span(s,'z',z,l,r,.16,2.33,sign)
    wall_span(s,'z',z,1.53,2.05,.16,1.73,sign)
    wall_span(s,'z',z,1.53,2.05,2.075,2.33,sign)
   else:wall_span(s,'z',z,a,b,.16,2.33,sign)
 a,b=door;wall_span(s,'z',z,a,b,2.14,2.34,sign)
 if win:
  a,b=win;wall_span(s,'z',z,a,b,.16,1.05,sign);wall_span(s,'z',z,a,b,2.01,2.33,sign)
  # Thick separate lintel, sill and upright timber casing. This frames the
  # active sash and does not cover its hinge or transparent opening.
  for xx in [-1.005,1.005]:
   s.box((xx,1.53,z+sign*.058),(.110,.91,.155),.018,'wood')
  s.box((0,2.035,z+sign*.052),(2.12,.115,.175),.021,'wood')
  s.box((0,1.098,z+sign*.065),(2.10,.110,.205),.024,'ivory')
  s.box((0,1.025,z+sign*.050),(2.01,.050,.16),.012,'wood')
 # Warm casings against broad low-contrast siding, substantial plinth.
 for x in [door[0]-.050,door[1]+.050]:
  s.box((x,1.07,z+sign*.038),(.108,2.11,.144),.015,'wood')
 s.box(((door[0]+door[1])/2,2.147,z+sign*.046),(door[1]-door[0]+.22,.136,.16),.018,'wood')
 # Single warm corner cap and grounded stone base, preserving exact openings.
 for x in [-2.68,2.68]:
  s.box((x,1.235,z+sign*.037),(.183,2.39,.157),.025,'wood')
  s.box((x,.123,z+sign*.041),(.245,.224,.205),.027,'stone')
 for lo,hi in [(-2.72,door[0]-.08),(door[1]+.08,2.72)]:
  if hi-lo>.15:s.box(((lo+hi)*.5,.126,z+sign*.019),(hi-lo,.230,.137),.026,'stone')
 # Connected eave timber rather than dangling isolated cubes.
 s.box((0,2.355,z+sign*.033),(5.50,.123,.175),.018,'wood')
s.export('lodge_joinery')
def member(s,a,b,w,h,r,mat):
 a,b=np.array(a),np.array(b);d=b-a;length=np.linalg.norm(d)
 s.box((a+b)*.5,(w,h,length),r,mat,yaw=math.atan2(d[0],d[2]),roll=math.asin(d[1]/length))
s=Sector()
# Folded standing seams and ridge mitres sit on the existing R11 dual-pitch roof.
for z in np.linspace(-4.72,-.62,9):
 for sign in (-1,1):
  member(s,(0,3.686,z),(sign*2.91,2.573,z),.052,.049,.008,'roof')
for i in range(7):
 z=-4.80+(i+.5)*4.26/7
 s.box((0,3.702,z),(.165,.09,4.26/7-.009),.029,'enamel')
# Deep bargeboards, cornice and two brackets beneath the weather side.
for z in [-4.805,-.535]:
 for sign in (-1,1):
  member(s,(0,3.635,z),(sign*2.91,2.521,z),.131,.144,.012,'teal')
  member(s,(0,3.683,z),(sign*2.94,2.557,z),.154,.043,.008,'enamel')
 s.box((0,2.423,z), (5.66,.135,.156),.025,'wood')
# Window shutter ears and sill kept away from operational glazing.
for x in [-.415,.415]:
 s.box((x,3.016,-4.547),(.085,.633,.096),.012,'ivory')
s.box((0,2.695,-4.56),(.98,.085,.19),.018,'wood')
s.export('lodge_roofwork')
s=Sector()
# Front boundary never bridges the playable staff gate or the blind return.
for a,b in [(-7.93,4.31),(5.89,7.93)]:
 for x in np.linspace(a,b,round((b-a)/2.3)+1):
  pier(s,x,-18.635)
 for y in [.365,1.738]:
  s.box(((a+b)/2,y,-18.60),(b-a,.09,.07),.016,'blue')
# Original live fence corrugation is nearly flat at the player's usual
# viewing range. Folded cover seams and coping caps add readable sectional
# depth without changing the fence obstacle or spanning the staff gate.
for a,b in [(-7.93,4.31),(5.89,7.93)]:
 section_count=max(1,round((b-a)/.86));pitch=(b-a)/section_count
 s.box(((a+b)/2,1.852,-18.657),(b-a,.077,.115),.022,'enamel')
 for i in range(section_count):
  x=a+(i+.50)*pitch
  # Hemmed seam with a second shallow fold, not full duplicate shadow slabs.
  s.box((x,1.025,-18.625),(.062,1.57,.039),.012,'blue')
  for y in [.302,1.735]:bolts(s,x,y,-18.59)
# Cast drain beside the central sack pad; recessed joints in an otherwise open surface.
for i in range(8):
 x=-2.56+i*.69
 s.box((x,.056,-13.1),(.678,.023,.24),.009,'stone')
 for j in range(5):s.box((x+(j-2)*.108,.066,-13.1),(.066,.012,.159),.005,'iron')
s.export('front_ironwork')
s=Sector()
# Opposing workshop skylines are outside the street/sidewalk and not in the shop windows.
for x,roofy in [(-11.9,3.57),(11.3,4.48)]:
 for i in range(4):
  xx=x+(i-1.5)*.81;z=-27.32
  s.box((xx,roofy+.14,z),(.45,.43,.65),.027,'brick',tone=.90+i*.029)
  s.box((xx,roofy+.38,z),(.52,.059,.71),.014,'stone')
  for j in [-1,1]:
   s.box((xx+j*.156,roofy+.57,z),(.054,.33,.075),.012,'iron')
  s.box((xx,roofy+.75,z),(.58,.095,.73),.035,'enamel')
# Tall corner pilasters wrap the real garages, not freestanding in the van lane.
for sign,x,z0,z1,top in [(-1,-6.50,-1.11,4.27,3.11),(1,6.60,-4.06,2.80,3.54)]:
 for z in [z0+.05,z1-.05]:
  s.box((x,.21,z),(.20,.42,.25),.025,'stone')
  s.box((x,top*.50+.13,z),(.15,top-.24,.17),.018,'teal')
  s.box((x,top-.06,z),(.22,.125,.23),.019,'blue')
 s.box((x,top+.015,(z0+z1)/2),(.235,.162,z1-z0+.13),.022,'roof')
# Low factory roof cornice raised against actual front walls: dark blue folded
# roof fascia, continuous brick soldier course, readable pilasters. Preserve
# lower glazing, service lanes and factory footprint.
for lo,hi,z,y in [(-14.52,-7.68,-24.95,3.54),(6.53,14.27,-25.20,4.23)]:
 s.box(((lo+hi)*.5,y+.105,z+.025),(hi-lo,.14,.16),.025,'roof')
 s.box(((lo+hi)*.5,y-.08,z+.016),(hi-lo,.19,.09),.017,'brick')
 for x in [lo+.15,hi-.15]:
  s.box((x,y*.61,z+.02),(.31,y*.70,.14),.029,'brick')
  s.box((x,y-.35,z+.055),(.40,.16,.17),.025,'stone')
 # Heavy narrow roof parapet, with capped end corners, breaks the rigid blank silhouette.
 for x in [lo+.20,hi-.20]:
  s.box((x,y+.24,z-.15),(.39,.46,.39),.045,'brick')
  s.box((x,y+.48,z-.15),(.46,.065,.46),.026,'stone')
# R8 survey of precisely visible existing Northern district glazing.
# All pieces sit on the outward side of the pane; only thin solid frames
# cross it. Existing occupancy-controlled emission shader remains visible
# in the resulting separate panes, with no new emissive materials/lights.
def low_box(s,center,extent,mat,tone=1.):
 # distant opaque straight trim: 12 triangles, no high-cost small bevels.
 center=np.array(center);extent=np.array(extent)*.5
 for axis in range(3):
  axes=[i for i in range(3) if i!=axis]
  for sign in [-1,1]:
   normal=np.zeros(3);normal[axis]=sign
   pts=[]
   for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]:
    q=center.copy();q[axis]+=extent[axis]*sign;q[axes[0]]+=extent[axes[0]]*a;q[axes[1]]+=extent[axes[1]]*b;pts.append(q)
   for tri in [[pts[0],pts[1],pts[2]],[pts[0],pts[2],pts[3]]]:
    if np.dot(np.cross(tri[1]-tri[0],tri[2]-tri[0]),normal)<0:tri=tri[::-1]
    s.poly(tri,normal,mat,tone)
survey=Path('tools/nightshift/district_window_survey.json')
for axis,sg,x,y,z,w,h in json.loads(survey.read_text()):
 # Survey stores exact original pane centers/extents and source normal.
 coord=x if axis==0 else z;u=z if axis==0 else x
 def trim(u0,y0,dep,du,dy,depth,mat,tone=1.,bevel=0):
  at=(coord+sg*dep,y0,u0) if axis==0 else (u0,y0,coord+sg*dep)
  size=(depth,dy,du) if axis==0 else (du,dy,depth)
  if bevel:s.box(at,size,bevel,mat,tone=tone)
  else:low_box(s,at,size,mat,tone)
 # Older industrial windows use dark steel mullions; painted residential
 # joinery has warm ivory/dusted wood. Sill projects beyond the reveal.
 frame='wood' if (round(coord)%3==0) else 'ivory'
 for t in [-1,1]:
  trim(u+t*(w*.5+.045),y,.065,.09,h+.14,.12,'stone',.98)
 trim(u,y+h*.5+.045,.065,w+.17,.115,.12,'stone',1.045)
 trim(u,y-h*.5-.045,.098,w+.24,.105,.19,'ivory',.97,.016)
 # Deliberately readable two-by-two glass divisions, opening perimeter
 # maintained. They cover only a few percent of the original pane area.
 trim(u,y,.075,.075,h,.095,frame,1.05)
 trim(u,y+h*.075,.076,w,.060,.095,frame,1.00)
s.export('district_roofline')
# Joinery moves with the original physics-authoritative hinge, never as an independent leaf.
for name,w,y0,y1,zout,zin in [('front_door_leaf',.765,.045,2.053,-.111,.055),('rear_door_leaf',.594,.006,1.773,.059,-.042)]:
 s=Sector(); xm=w*.5
 for y in (y0+.17,(y0+y1)/2+.13,y1-.16):
  s.box((xm,y,zout),(w-.055,.092,.032),.012,'teal')
 for x in [.047,w-.047]:
  s.box((x,(y0+y1)/2,zout),(.064,y1-y0-.036,.034),.011,'teal')
 # Recessed lower and upper field; no plate crosses the handle or latch.
 for y,h in [(y0+.45,.41),(y1-.48,.41)]:
  for x in [w*.23,w*.51,w*.78]:
   s.box((x,y,zout*.97),(.20*w,h,.022),.008,'wood',tone=rng.uniform(.96,1.04))
 # Hinge-side iron straps with flared tips; relief only, original collision is unchanged.
 for y in [y0+.28,y1-.27]:
  s.box((w*.20,y,zin),(w*.38,.070,.027),.011,'iron')
  for x in [.036,w*.32]:bolts(s,x,y,zin+math.copysign(.012,zin))
 s.export(name)
for side in [-1,1]:
 s=Sector()
 # Each sash's actual clear pane is 747 × 530 mm; metalwork fits the existing frame.
 for x in [side*.024,side*.803]:
  s.box((x,0,-.021),(.036,.592,.023),.006,'ivory')
 for y in [-.291,.291]:
  s.box((side*.413,y,-.021),(.78,.029,.023),.005,'teal')
 for y in [-.22,.22]:
  s.box((side*.033,y,-.028),(.057,.062,.025),.006,'brass')
 s.export('sash_'+('left' if side>0 else 'right'))
for sign in [1,-1]:
 s=Sector()
 for y in [.31,1.70]:
  s.box((-.075,y,sign*.59),(.025,.076,1.15),.009,'blue')
 for z in [.10,.40,.77,1.12]:
  for y in [.31,1.70]:bolts(s,-.091,y,sign*z)
 member(s,(-.075,.45,sign*.13),(-.075,1.59,sign*1.10),.038,.052,.007,'enamel')
 s.export('vehicle_leaf_'+('north' if sign==1 else 'south'))
s=Sector()
for y in [.27,1.75]:
 s.box((-.605,y,-.057),(1.15,.095,.037),.013,'blue')
 for x in [-1.12,-.86,-.37,-.093]:bolts(s,x,y,-.078)
# Pressed metal corner plates and gate latch rosette, riveted in place.
for x in [-1.13,-.09]:
 for y in [.34,1.68]:s.box((x,y,-.069),(.113,.125,.027),.016,'enamel')
s.export('staff_leaf')
s=Sector()
# Same long timber overlap language on the two side elevations, with
# coherent lower footing and outer corner return. Preserve downspout collar.
for side in [-1,1]:
 x=side*2.744
 # Source side walls have no walk-through opening. Keep the small pipe
 # collar where measured, avoiding a long course across it.
 if side<0:
  wall_span(s,'x',x,-4.42,-.915,.22,1.25,side)
  wall_span(s,'x',x,-4.42,-2.82,1.25,1.73,side)
  wall_span(s,'x',x,-2.58,-.915,1.25,1.73,side)
  wall_span(s,'x',x,-4.42,-.915,1.73,2.31,side)
 else:wall_span(s,'x',x,-4.42,-.915,.22,2.31,side)
 # Narrow timber corner/cornice and cast stone continuous foundation.
 for cz in [-4.315,-.98]:
  s.box((x+side*.025,1.235,cz),(.143,2.23,.186),.021,'wood')
  s.box((x+side*.035,.123,cz),(.205,.220,.247),.026,'stone')
 s.box((x+side*.025,.126,-2.668),(.170,.230,3.54),.028,'stone')
 s.box((x+side*.018,2.325,-2.668),(.151,.128,3.56),.018,'wood')
s.export('lodge_flanks')
s=Sector()
# Depot canopy: sculpted rolled-edge gutter and cast swept brackets, attached
# only overhead. Existing lamp and play-clearance remain untouched.
def bracket(s,x,z,y,sgn):
 # Curved filigree brace, intentionally substantial like the reference's beams.
 # closed cross-section with smoothly tapered sculpted silhouette.
 outer=np.array([(0,-.46),(.10,-.44),(.22,-.28),(.35,-.18),(.51,-.115),(.56,-.075),(.56,-.015),(0,-.015)])
 inner=np.array([(0,-.33),(.08,-.32),(.205,-.207),(.335,-.108),(.445,-.070),(.46,-.050),(.46,-.043),(0,-.043)])
 def v(q,zz):return np.array([x+sgn*q[0],y+q[1],z+zz])
 for wall,zz,nn in [(1,.038,(0,0,1)),(-1,-.038,(0,0,-1))]:
  for i in range(len(outer)):
   j=(i+1)%len(outer)
   for tri in [[v(outer[i],zz),v(outer[j],zz),v(inner[i],zz)],[v(outer[j],zz),v(inner[j],zz),v(inner[i],zz)]]:
    aa,bb,cc=tri
    if np.dot(np.cross(bb-aa,cc-aa),nn)<0:tri=tri[::-1]
    s.poly(tri,nn,'blue',.99)
 for profile in [outer,inner]:
  for i in range(len(profile)):
   j=(i+1)%len(profile)
   a,b,c,d=[v(profile[i],.038),v(profile[j],.038),v(profile[j],-.038),v(profile[i],-.038)]
   normal=np.cross(b-a,c-a);length=np.linalg.norm(normal)
   if length<1.e-6:continue
   normal/=length
   for tri in [[a,b,c],[a,c,d]]:
    if profile is inner:tri=tri[::-1]
    s.poly(tri,normal*(-1 if profile is inner else 1),'blue',1.06)
 s.box((x+sgn*.018,y-.24,z),(.054,.43,.128),.014,'enamel')
 for yy in [y-.075,y-.39]:bolts(s,x+sgn*.052,yy,z)
def gutter(s,x,y,z0,z1):
 # True hollow semicircular trough, rolled lip with physically distinct rim.
 r=.075;th=.010;cs=12
 for i in range(cs):
  a=-math.pi*i/cs;b=-math.pi*(i+1)/cs
  for rad,inward in [(r,False),(r-th,True)]:
   def at(angle,z):return np.array([x+rad*math.cos(angle),y+rad*math.sin(angle),z])
   n=np.array([math.cos((a+b)*.5),math.sin((a+b)*.5),0])*(-1 if inward else 1)
   verts=[at(a,z0),at(b,z0),at(b,z1),at(a,z1)]
   for tri in [[verts[0],verts[1],verts[2]],[verts[0],verts[2],verts[3]]]:
    if np.dot(np.cross(tri[1]-tri[0],tri[2]-tri[0]),n)<0:tri=tri[::-1]
    s.poly(tri,n,'enamel',1.08)
 for dx in [-r,r]:s.box((x+dx,y,(z0+z1)/2),(.023,.026,z1-z0),.010,'iron')
 for z in [z0,z1]:
  # Fitted closed end, shallow caps cut round in silhouette.
  for i in range(cs):
   a=-math.pi*i/cs;b=-math.pi*(i+1)/cs
   tri=[[x,y,z],[x+r*math.cos(a),y+r*math.sin(a),z],[x+r*math.cos(b),y+r*math.sin(b),z]]
   n=(0,0,1 if z==z1 else -1)
   if np.dot(np.cross(np.subtract(tri[1],tri[0]),np.subtract(tri[2],tri[0])),n)<0:tri=tri[::-1]
   s.poly(tri,n,'iron',.95)
for x,zmin,zmax,level,sgn in [(-6.48,-1.12,2.05,2.74,1),(6.60,-3.26,-.64,2.86,-1)]:
 for z in [zmin+.12,zmin+(zmax-zmin)*.62,zmax-.12]:
  bracket(s,x,z,level-.015,sgn)
 s.box((x+sgn*.29,level+.026,(zmin+zmax)/2),(.69,.065,zmax-zmin+.055),.020,'roof')
 for cz in np.linspace(zmin+.035,zmax-.035,5):
  s.box((x+sgn*.29,level+.065,cz),(.64,.035,.034),.010,'enamel')
 s.box((x+sgn*.625,level-.003,(zmin+zmax)/2),(.07,.091,zmax-zmin+.10),.018,'enamel')
 gutter(s,x+sgn*.675,level-.026,zmin-.025,zmax+.025)
# Eliminate zero-area bridge triangles where the curved inner and outer
# profiles meet the flat wall flange; these are corners, not visible faces.
for key,verts in list(s.geo.items()):
 valid=[]
 for i in range(0,len(verts),3):
  a,b,c=[np.array(verts[j][0]) for j in range(i,i+3)]
  if np.linalg.norm(np.cross(b-a,c-a))>1.e-7:valid.extend(verts[i:i+3])
 s.geo[key]=valid
s.export('depot_canopies')
s=Sector()
# Shallow visible bevelled upper slab faces, not a second walking floor or a costly solid per slab.
def slab(s,x,z,w,l,yt,c,chipped):
 b=min(.035,w*.07,l*.07)
 ring=[(-w/2+b,-l/2),(w/2-b,-l/2),(w/2,-l/2+b),(w/2,l/2-b),(w/2-b,l/2),(-w/2+b,l/2),(-w/2,l/2-b),(-w/2,-l/2+b)]
 if chipped:ring[3]=(ring[3][0],ring[3][1]-.072);ring[4]=(ring[4][0]-.081,ring[4][1])
 q=np.array([[x+dx,yt,z+dz] for dx,dz in ring])[::-1]
 r=q.copy();r[:,0]=x+(r[:,0]-x)*(1+.012/w);r[:,2]=z+(r[:,2]-z)*(1+.012/l);r[:,1]-=.008
 for k in range(1,7):s.poly(q[[0,k,k+1]],(0,1,0),'paver',c)
 for k in range(8):
  j=(k+1)%8
  for a,bb,cc in [(q[k],r[k],q[j]),(q[j],r[k],r[j])]:
   n=np.cross(bb-a,cc-a);n/=np.linalg.norm(n);s.poly([a,bb,cc],n,'stone',c)
 if not chipped:return
 # Tapered mineral fissure branches. Laid on the same slab, not hovering decals.
 for a,bb in [((w*.47,l*.26),(w*.25,l*.04)),((w*.25,l*.04),(w*.16,-l*.02)),((w*.16,-l*.02),(w*.034,-l*.20)),((w*.16,-l*.02),(-w*.03,l*.03))]:
  a=np.array([x+a[0],yt+.0005,z+a[1]]);bb=np.array([x+bb[0],yt+.0005,z+bb[1]]);d=bb-a;off=np.array([-d[2],0,d[0]])/np.linalg.norm(d)*.006
  s.poly([a+off,bb+off*.65,a-off],(0,1,0),'dark',.9);s.poly([a-off,bb+off*.65,bb-off*.65],(0,1,0),'dark',.9)
# Original terrain mesh presents actual slab seams and planting beds, at varying
# surveyed heights. Remove the speculative R1 paver patches, which intersected
# those seams. Courtyard slab content relocated to a small vertical cast-stone
# panel on the real foundation (contact geometry, no visual floor changes).
for x in [-2.46,2.46]:
 for z in [-4.56,-.77]:
  # The front-left panel used to span x [-2.65,-2.27], intruding
  # 112.5 mm into the hinged door leaf [-2.3825,-1.6175]. The actual
  # mineral footing and joinery plinth already cover this short wall.
  # Omit only this redundant veneer; don't change the hinge or collider.
  if x<0 and z<-2:continue
  s.box((x,.104,z),(.38,.185,.10),.018,'stone')
s.export('courtyard_slabs')

# Local coordinates of the two authored street tenements. Their 14.4 m
# front faces are z=+2; active pane geometry ends at y=7.03. All decorative
# masses stay on the upper solid spandrel or extreme corner returns.
s=Sector()
for sg in [-1,1]:
 x=sg*7.205
 # Narrow corner masonry returns, visibly distinct from repeat window modules.
 s.box((x,4.0,2.035),(.34,7.92,.34),.043,'stone')
 for y in [2.28,4.48,6.70]:
  s.box((x,y,2.05),(.39,.17,.39),.035,'ivory')
 # Cap capitals and short raised brick corner pediments on the actual roof.
 s.box((x,7.79,2.035),(.49,.27,.46),.055,'stone')
 for z in [1.745,2.10]:
  s.box((x,8.05,z),(.32,.33,.32),.041,'brick')
# Two moulded spandrel stringcourses, no overlay across a single glass pane.
s.box((0,7.44,2.06),(14.26,.17,.22),.031,'stone')
s.box((0,7.62,2.08),(14.24,.11,.26),.023,'ivory')
for x in np.linspace(-6.43,6.43,10):
 s.box((x,7.865,2.075),(.17,.17,.19),.021,'wood')
s.export('tenement_cornice')
