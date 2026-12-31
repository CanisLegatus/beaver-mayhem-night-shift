"""Reproducible bespoke appliance set. World units exactly match the old kitchen.
Run blender -b -t 2 -P build_apartment_appliances.py -- /output
"""
import sys,os,math,bpy
sys.path.insert(0,os.path.dirname(__file__))
from build_tea import *
from mathutils import Vector
def ellipsoid(name,at,scale,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,location=b(at));o=bpy.context.object;o.name=name;o.scale=(scale[0],scale[2],scale[1])
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 for pp in o.data.polygons:pp.use_smooth=True
 return o
def box(name,at,dim,m,bevel=.012,rot=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=b(at));o=bpy.context.object;o.name=name;o.scale=(dim[0],dim[2],dim[1]);o.rotation_euler[2]=rot
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 o.data.materials.append(m)
 mod=o.modifiers.new('Rolled radius','BEVEL');mod.width=min(bevel,min(dim)*.45);mod.segments=3 if max(dim)>.45 else (2 if max(dim)>.12 else 1)
 mod.affect='EDGES';bpy.ops.object.modifier_apply(modifier=mod.name)
 for p in o.data.polygons:p.use_smooth=True
 mod=o.modifiers.new('Panel weighted normals','WEIGHTED_NORMAL');mod.keep_sharp=True;bpy.ops.object.modifier_apply(modifier=mod.name)
 return o
def curve_tube(name,points,radii,m,N=16,aspect=1):
 pts,rad=smooth_path(points,radii,3);return tube(name,pts,rad,m,min(N,18),aspect)
def knob(name,p,r,h,m,axis='y'):
 o=lathe(name,[(0,0),(r*.85,0),(r,.003),(r,h-.003),(r*.84,h),(0,h)],m,24)
 if axis=='z':o.rotation_euler.x=-math.pi/2
 elif axis=='x':o.rotation_euler.y=-math.pi/2
 o.location=b(p);return o
def front_disc(name,p,r,h,m):
 # front-facing along negative Godot Z.
 return knob(name,p,r,h,m,'z')
def yz_disc(name,p,r,h,m):
 return knob(name,p,r,h,m,'x')
def offset(p,x,y,z):return (p[0]+x,p[1]+y,p[2]+z)
def text_badge(name,value,at,size,m,side):
 f=bpy.data.curves.new(name,'FONT');f.body=value;f.align_x='CENTER';f.align_y='CENTER';f.size=size;f.extrude=.0001;f.bevel_depth=0.;f.resolution_u=2;f.bevel_resolution=0
 font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
 if os.path.exists(font):f.font=bpy.data.fonts.load(font)
 o=bpy.data.objects.new(name,f);bpy.context.collection.objects.link(o);o.location=b(at)
 # Blender text faces +Z, set outward surface direction in godot coords.
 if side=='west':o.rotation_euler=(math.pi/2,0,-math.pi/2)
 else:o.rotation_euler=(math.pi/2,0,math.pi)
 o.data.materials.append(m);bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False)
 return o
clear()
ivory=mat('Ivory stove enamel',(.81,.75,.60),.40,.07)
fridgepaint=mat('Ivory fridge baked lacquer',(.87,.86,.72),.42,.09)
sage=mat('Faded sage trim',(.33,.48,.39),.45,.08)
steel=mat('Satin nickel',(.67,.68,.64),.33,.68)
cast=mat('Dark cast iron',(.14,.14,.12),.65,.35)
rubber=mat('Warm graphite bakelite',(.085,.077,.061),.54)
glass=mat('Oven smoked glass',(.055,.078,.073),.22,.16)
brass=mat('Aged brass badge',(.61,.43,.21),.48,.55)
red=mat('Terracotta enamel',(.69,.30,.21),.38,.08)
blue=mat('Celadon enamel',(.18,.39,.39),.35,.08)
hot=mat('Warm indicator red',(.49,.095,.075),.42)
# SOVIET REFRIGERATOR: no changes in extents, static door as before.
f=(4.70,.02,2.59)
box('Rounded pressed fridge cabinet',offset(f,0,.84,0),(.75,1.59,.80),fridgepaint,.073)
box('Recessed compressor plinth',offset(f,0,.12,0),(.753,.112,.786),cast,.026)
for dx in [-.27,.27]:
 for dz in [-.27,.27]:knob('Rubber refrigerator foot',offset(f,dx,.005,dz),.040,.085,rubber)
box('Compressed door gasket',offset(f,-.381,.855,0),(.05,1.455,.754),rubber,.026)
box('Curved insulated door panel',offset(f,-.427,.855,0),(.093,1.437,.734),fridgepaint,.041)
box('Top enamel inset trim',offset(f,-.477,1.429,0),(.015,.092,.62),sage,.006)
box('Stamped name plaque',offset(f,-.491,1.429,0),(.015,.071,.32),steel,.008)
text_badge('Fridge name casting','СЕВЕР',offset(f,-.500,1.429,0),.044,cast,'west')
# A substantial chrome latch, mounting casting and tubular loop.
box('Chrome lever mount',offset(f,-.484,.956,-.237),(.038,.226,.103),steel,.019)
curve_tube('Rounded fridge lever',[
 offset(f,-.492,.895,-.237),offset(f,-.531,.89,-.237),offset(f,-.560,.909,-.237),
 offset(f,-.566,.995,-.237),offset(f,-.553,1.044,-.237),offset(f,-.497,1.053,-.237)],
 [.019,.020,.023,.024,.021,.019],steel,20)
for y in [.863,1.078]:yz_disc('Mounting screw',offset(f,-.501,y,-.237),.009,.005,cast)
# hinge caps and service vents on inward-facing fascia
for y in [.24,1.47]:box('Upper/lower hinge cap',offset(f,-.440,y,.349),(.10,.093,.047),sage,.013)
for i in range(6):
 box('Pressed ventilation slot',offset(f,-.380,.166+.019*i,.251),(.007,.009,.16),rubber,.002)
box('Bread box lower',offset(f,.025,1.70,.008),(.51,.175,.64),sage,.034)
box('Bread box curved roll lid',offset(f,-.232,1.727,.008),(.034,.12,.58),ivory,.015)
curve_tube('Bread tin handle',[offset(f,-.245,1.736,-.10),offset(f,-.282,1.745,-.10),offset(f,-.287,1.745,.10),offset(f,-.245,1.736,.10)],[.011]*4,brass)
# STOVE: exposed physical metal panel, enamel surround, oven glass & relief controls.
p=(4.695,.02,5.30)
box('Enamel stove carcass',offset(p,0,.405,0),(.73,.79,.64),ivory,.039)
for dx in [-.28,.28]:
 for dz in [-.24,.24]:knob('Stove foot',offset(p,dx,0,dz),.036,.095,rubber)
box('Deep stove top tray',offset(p,0,.827,0),(.75,.085,.67),ivory,.018)
box('Rear protective enamel panel',offset(p,0,.848,.29),(.73,.15,.06),ivory,.018)
for dx in [-.18,.18]:
 for dz in [-.15,.15]:
  r=.115 if dx*dz<0 else .084;q=offset(p,dx,.864,dz)
  lathe('Stamped burner drip pan',[(0,0),(r*.83,0),(r,.008),(r,.022),(r*.88,.028),(r*.82,.013),(0,.013)],steel,32,offset=q)
  lathe('Cast spiral hotplate',[(0,.010),(r*.73,.010),(r*.79,.016),(r*.81,.025),(r*.78,.030),(0,.030)],cast,28,offset=q)
  for n in range(3):
   rr=r*(.26+.2*n);lathe('Cast burner recessed rings',[(rr-.003,.030),(rr,.034),(rr+.003,.030)],rubber,28,offset=q)
box('Face control panel',offset(p,0,.743,-.334),(.70,.12,.038),sage,.015)
for i in range(5):
 q=offset(p,-.26+i*.13,.741,-.363)
 front_disc('Control nickel escutcheon',q,.043,.012,steel)
 front_disc('Bakelite dial',offset(q,0,0,-.013),.033,.025,rubber)
 box('Ivory dial pointer',offset(q,0,.014,-.040),(.009,.021,.004),ivory,.002)
 for j in range(5):
  a=-.8*pi+j*.4*pi
  box('Recessed dial tick',offset(q,.043*math.sin(a),.043*math.cos(a),-.014),(.006,.009,.003),cast,.001)
box('Oven inner seal',offset(p,0,.381,-.329),(.67,.58,.055),rubber,.025)
box('Oven enamel door',offset(p,0,.381,-.364),(.623,.534,.029),ivory,.017)
box('Oven rolled outer glass trim',offset(p,0,.381,-.387),(.478,.326,.022),steel,.016)
box('Smoked glass observation window',offset(p,0,.381,-.403),(.435,.285,.015),glass,.012)
# Thin warm stove brand type printed onto physical badge.
box('Oven model badge',offset(p,0,.177,-.387),(.22,.038,.007),sage,.004)
text_badge('Oven brand', 'ЛУЧ', offset(p,0,.177,-.392),.026,ivory,'front')
curve_tube('Wide tubular oven handle',[offset(p,-.242,.594,-.397),offset(p,-.242,.594,-.441),offset(p,-.214,.594,-.456),offset(p,.214,.594,-.456),offset(p,.242,.594,-.441),offset(p,.242,.594,-.397)],[.012,.013,.019,.019,.013,.012],rubber,20)
box('Lower enamel plinth',offset(p,0,.087,-.33),(.65,.077,.046),ivory,.010)
# Actual continuous pressed sink bowl, not textured cubes; smooth rounded outline.
def round_rect(w,d,rad,N=10):
 pts=[]
 for cx,cz,start in [(w/2-rad,d/2-rad,0),(-w/2+rad,d/2-rad,90),(-w/2+rad,-d/2+rad,180),(w/2-rad,-d/2+rad,270)]:
  for i in range(N+1):
   a=math.radians(start+90*i/N)
   pts.append((cx+rad*math.cos(a),cz+rad*math.sin(a)))
 return pts
def basin_mesh(at):
 # bottom, radius to walls, upper rolled lip with true wall thickness.
 prof=[(.42,.30,.030,-.163),(.445,.325,.043,-.154),(.48,.36,.049,-.129),(.51,.41,.054,-.082),(.55,.45,.055,-.015),(.567,.465,.06,.012),(.584,.493,.063,.023),(.605,.515,.066,.023),(.613,.53,.065,.016),(.609,.522,.065,.003),(.582,.49,.063,-.008),(.557,.466,.056,-.03)]
 v=[];f=[];uv=[]
 for w,d,r,y in prof:
  for x,z in round_rect(w,d,r):v.append(offset(at,x,y,z))
 n=len(round_rect(.42,.30,.03))
 # Face normal outward on ring depends on wound path; underside & inside smooth.
 for i in range(len(prof)-1):
  for j in range(n):
   a=i*n+j;k=i*n+(j+1)%n;f.append((a,k,k+n,a+n));uv.append(((j/n,i/(len(prof)-1)),((j+1)/n,i/(len(prof)-1)),((j+1)/n,(i+1)/(len(prof)-1)),(j/n,(i+1)/(len(prof)-1))))
 f.insert(0,tuple(reversed(range(n))));uv.insert(0,tuple((.5+.5*math.cos(i*2*pi/n),.5+.5*math.sin(i*2*pi/n)) for i in range(n)))
 o=mesh('Deep draw stamped sink with rolled radius',v,f,steel,uv)
 # Set face normals consistently (surface material double-sided, actual geometry).
 
 return o
s=(3.855,.913,5.30);basin_mesh(s)
knob('Sink drain brushed plate',offset(s,0,-.158,0),.040,.008,cast)
lathe('Sink drain bevel',[(.028,0),(.039,0),(.041,.004),(.033,.007),(.028,.004)],steel,32,offset=offset(s,0,-.150,0))
for i in range(6):
 a=2*pi*i/6;knob('Drain apertures',offset(s,.023*math.cos(a),-.148,.023*math.sin(a)),.006,.002,rubber)
tap=(3.855,.943,5.563)
lathe('Tap foot and escutcheon',[(0,0),(.060,0),(.065,.008),(.064,.017),(.036,.024),(.028,.034),(.027,.047),(0,.047)],steel,32,offset=tap)
path=[offset(tap,0,.03,0),offset(tap,0,.10,0),offset(tap,0,.18,0),offset(tap,0,.239,-.035),offset(tap,0,.248,-.086),offset(tap,0,.220,-.143),offset(tap,0,.168,-.174),offset(tap,0,.139,-.174)]
curve_tube('Continuous goose-neck chrome faucet',path,[.024,.022,.021,.020,.020,.020,.021,.022],steel,24)
knob('Aerator textured lip',offset(tap,0,.127,-.174),.026,.018,cast)
for dx,c in [(-.115,hot),(.115,blue)]:
 valve=offset(tap,dx,.008,0)
 knob('Tap valve pedestal',valve,.045,.038,steel)
 knob('Ceramic tap wheel',offset(valve,0,.037,0),.034,.026,ivory)
 for i in range(4):
  a=i*math.pi/2
  ellipsoid('Valve ergonomic lobe',offset(valve,.028*cos(a),.050,.028*sin(a)),(.029,.020,.028),ivory)
 knob('Hot/cold indicator disc',offset(valve,0,.063,0),.015,.004,c)
# STOVETOP pot and stovetop kettle: enameled shapes, smooth curves.
def openpot(name,p,r,h,m):
 profile=[(0,0),(r*.70,0),(r*.89,.009),(r,.037),(r,h-.009),(r,h),(r*.94,h+.003),(r*.90,h-.003),(r*.86,.019),(0,.017)]
 lathe(name,profile,m,36,offset=p)
 lathe('Rolled polished rim',[(r*.93,h-.004),(r,h-.004),(r+.002,h+.002),(r*.94,h+.005)],steel,36,offset=p)
pot=offset(p,-.18,.902,.15)
openpot('Celadon cooking pot',pot,.092,.128,blue)
for side in [-1,1]:
 pts=[offset(pot,side*.084,.090,-.018),offset(pot,side*.115,.105,-.018),offset(pot,side*.131,.102,0),offset(pot,side*.115,.094,.018),offset(pot,side*.084,.09,.018)]
 curve_tube('Pot rolled loop grip',pts,[.009]*5,rubber,16)
lathe('Convex pot lid',[(0,.150),(.025,.150),(.053,.146),(.078,.141),(.094,.133),(.094,.129),(0,.129)],blue,36,offset=pot)
knob('Pot lid knob',offset(pot,0,.15,0),.026,.026,rubber)
k=(4.74,.91,3.40)
lathe('Terracotta full kettle reservoir',[(0,0),(.076,0),(.102,.013),(.114,.042),(.116,.082),(.109,.119),(.094,.148),(.077,.165),(.070,.168),(.067,.162),(.075,.150),(.089,.12),(.102,.04),(.09,.018),(0,.017)],red,36,offset=k)
lathe('Kettle lid and rolled ferrule',[(0,.163),(.07,.163),(.082,.166),(.082,.171),(.076,.176),(0,.182)],red,36,offset=k)
knob('Kettle lid knob',offset(k,0,.181,0),.024,.024,rubber)
grip=[offset(k,-.102,.115,0),offset(k,-.115,.172,0),offset(k,-.088,.236,0),offset(k,0,.265,0),offset(k,.088,.236,0),offset(k,.115,.172,0),offset(k,.102,.115,0)]
curve_tube('Kettle smooth loop grip',grip,[.010,.012,.017,.018,.017,.012,.010],rubber,20)
for side in [-1,1]:ellipsoid('Kettle grip brass root',offset(k,side*.1,.118,0),(.025,.026,.034),brass)
curve_tube('Kettle tapered spout',[offset(k,.051,.081,.075),offset(k,.061,.10,.123),offset(k,.065,.147,.175),offset(k,.067,.201,.203)],[.034,.028,.022,.017],red,24)
# Porcelain lip with black opening, closed by dark cavity only.
curve_tube('Kettle tip chrome lip',[offset(k,.067,.200,.203),offset(k,.067,.204,.205)],[.018,.017],steel,24)
# blend geometry under cap; rim dark end was not a floating plate.
# Pans hanging with curved bowl silhouette and physically mounted handles.
for dx in [-.14,.14]:
 q=(3.44+dx,1.382,5.548)
 # profile rotated around X so the back of pan faces camera.
 o=lathe('Cast skillet',[(0,0),(.075,0),(.088,.012),(.094,.032),(.092,.036),(.086,.033),(.077,.017),(0,.015)],cast,28)
 o.rotation_euler.x=math.pi/2;o.location=b(q)
 ring=lathe('Brushed raised skillet contact ring',[(.052,0),(.063,0),(.066,.003),(.064,.007),(.052,.006)],steel,28)
 ring.rotation_euler.x=-math.pi/2;ring.location=b(offset(q,0,0,-.002))
 curve_tube('Skillet smooth tapered handle',[offset(q,0,.074,0),offset(q,0,.111,-.002),offset(q,0,.149,-.005),offset(q,0,.180,-.007)],[.013,.018,.017,.010],rubber,16)
 box('Skillet hook',offset(q,0,.182,.052),(.033,.062,.025),steel,.006)
# Hand-shaped bread with actual depressed diagonal scoring in the crust.
bread=mat('Baked golden bread crust',(.69,.38,.16),.84)
scoremat=mat('Bread scored crumb',(.89,.64,.34),.83)
bp=(4.693,.946,4.182)
v=[];f=[];marks=[];N=44;R=24
for i in range(R+1):
 ph=math.pi*i/R
 for j in range(N):
  a=2*pi*j/N
  x=.122*sin(ph)*cos(a)*(1+.035*sin(a*3+ph))
  z=.151*sin(ph)*sin(a)*(1+.03*cos(a*3))
  y=max(.009,.065+.067*cos(ph))
  mark=max([math.exp(-((z-.25*x-q)/.012)**2) for q in [-.064,0,.064]]) if y>.077 else 0
  mark*=max(0,min(1,(y-.077)/.035))
  y-=.012*mark
  v.append(offset(bp,x,y,z));marks.append(mark)
for i in range(R):
 for j in range(N):
  a=i*N+j;k=i*N+(j+1)%N;f.append((a,k,k+N,a+N))
loaf=mesh('Hand shaped oval loaf with carved scores',v,f,bread)
loaf.data.materials.append(scoremat)
for poly in loaf.data.polygons:
 if sum(marks[i] for i in poly.vertices)/len(poly.vertices)>.47:poly.material_index=1
# Two real kitchen enamel canisters with flush printed ID plates and rolled lids.
for x,m,label in [(3.04,ivory,'САХАР'),(3.23,sage,'ЧАЙ')]:
 q=(x,.91,5.40)
 box('Pressed storage tin',offset(q,0,.084,0),(.148,.168,.146),m,.019)
 box('Snug lid gasket',offset(q,0,.164,0),(.153,.016,.149),rubber,.008)
 box('Rounded enamel removal lid',offset(q,0,.179,0),(.159,.022,.154),brass,.009)
 knob('Canister small lid pull',offset(q,0,.19,0),.014,.016,steel)
 box('Recessed label plate',offset(q,0,.095,-.074),(.105,.043,.005),ivory if m!=ivory else sage,.006)
 text_badge('Canister ink',label,offset(q,0,.095,-.078),.019,cast,'front')
# Single baked mesh with surfaces per shared material; host gives layer 8.
for ob in sorted([o for o in bpy.context.scene.objects if o.type=='MESH'],key=lambda o:sum(len(p.vertices)-2 for p in o.data.polygons),reverse=True)[:30]:
 print('GEOMETRY',ob.name,sum(len(p.vertices)-2 for p in ob.data.polygons))
merge('Apartment kitchen appliances')
export('apartment_kitchen_appliances.glb')
