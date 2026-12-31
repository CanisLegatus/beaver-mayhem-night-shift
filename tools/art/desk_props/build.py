"""Rebuild Night Shift desk props. Blender 4.x. Coordinates are physical Godot metres."""
import bpy, math, sys
from mathutils import Vector
from pathlib import Path
from math import sin,cos,pi
P=Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else Path(__file__).parent
def xyz(p):return (p[0],-p[2],p[1])
def vector(p):return Vector(xyz(p))
def clear():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for m in bpy.data.materials[:]:bpy.data.materials.remove(m)
def mat(name,color,rough=.45,met=0,tex=None,print_tex=None):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*color,1)
 nodes=m.node_tree.nodes;bs=nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=met
 def image(name,non=False):
  t=nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(P/name),check_existing=True)
  if non:t.image.colorspace_settings.name='Non-Color'
  return t
 if tex:
  t=image(tex+'_color.png');m.node_tree.links.new(t.outputs['Color'],bs.inputs['Base Color'])
  t=image(tex+'_normal.png',True);n=nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.20;m.node_tree.links.new(t.outputs['Color'],n.inputs['Color']);m.node_tree.links.new(n.outputs['Normal'],bs.inputs['Normal'])
  t=image(tex+'_orm.png',True);sep=nodes.new('ShaderNodeSeparateColor');m.node_tree.links.new(t.outputs['Color'],sep.inputs['Color'])
  # Preserve authored occlusion / roughness variation but temper an imported
  # substrate's roughness to the actual product finish.
  m.node_tree.links.new(sep.outputs['Green'],bs.inputs['Roughness'])
  group=bpy.data.node_groups.get('glTF Material Output') or bpy.data.node_groups.new('glTF Material Output','ShaderNodeTree')
  if not group.interface.items_tree:group.interface.new_socket(name='Occlusion',in_out='INPUT',socket_type='NodeSocketFloat')
  o=nodes.new('ShaderNodeGroup');o.node_tree=group;m.node_tree.links.new(sep.outputs['Red'],o.inputs['Occlusion'])
 if print_tex:
  t=image(print_tex);m.node_tree.links.new(t.outputs['Color'],bs.inputs['Base Color'])
 return m
def empty(name,at=(0,0,0)):
 o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);o.location=xyz(at);return o
def mesh(name,verts,faces,m,uvs=None,smooth=False):
 me=bpy.data.meshes.new(name);me.from_pydata([xyz(v) for v in verts],[],faces);me.update()
 o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);me.materials.append(m)
 if uvs:
  layer=me.uv_layers.new(name='UVMap')
  for poly in me.polygons:
   for idx in poly.loop_indices:layer.data[idx].uv=uvs[me.loops[idx].vertex_index]
 for p in me.polygons:p.use_smooth=smooth
 return o
def set_parent(o,p):
 bpy.context.view_layer.update();w=o.matrix_world.copy();o.parent=p;o.matrix_world=w;bpy.context.view_layer.update()
def smooth(o):
 for p in o.data.polygons:p.use_smooth=True
def bevel(o,b=.002,s=3):
 bpy.context.view_layer.objects.active=o
 mod=o.modifiers.new('Machined soft edge','BEVEL');mod.width=b;mod.segments=s
 bpy.ops.object.modifier_apply(modifier=mod.name)
 mod=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL');mod.keep_sharp=True
 bpy.ops.object.modifier_apply(modifier=mod.name)
 return o
def box(name,at,size,m,b=.002):
 bpy.ops.mesh.primitive_cube_add(size=1,location=xyz(at));o=bpy.context.object;o.name=name;o.dimensions=(size[0],size[2],size[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);return bevel(o,b)
def cyl(name,at,r,d,m,axis=(0,1,0),N=32,b=.0006):
 bpy.ops.mesh.primitive_cylinder_add(vertices=N,radius=r,depth=d,location=xyz(at));o=bpy.context.object;o.name=name;o.rotation_euler=vector(axis).to_track_quat('Z','Y').to_euler();o.data.materials.append(m);bevel(o,b,1 if r<.006 else 2);smooth(o);return o
def sphere(name,at,size,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=xyz(at));o=bpy.context.object;o.name=name;o.scale=(size[0],size[2],size[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);smooth(o);return o
def lathe(name,at,rings,m,N=48):
 v=[];uv=[];f=[]
 for j,(r,h) in enumerate(rings):
  for i in range(N+1):
   a=2*pi*i/N;v.append((at[0]+r*cos(a),at[1]+h,at[2]+r*sin(a)));uv.append((i/N,j/(len(rings)-1)))
 for j in range(len(rings)-1):
  for i in range(N):
   a=j*(N+1)+i;f.append((a,a+N+1,a+N+2,a+1))
 return mesh(name,v,f,m,uv,True)
def rect_shell(name,rings,m):
 # Superelliptic cross-sections form a molded body with soft shoulders.
 v=[];uv=[];f=[];N=64
 for j,(rx,rz,h) in enumerate(rings):
  for i in range(N+1):
   a=2*pi*i/N;v.append((rx*math.copysign(abs(cos(a))**.45,cos(a)),h,rz*math.copysign(abs(sin(a))**.45,sin(a))));uv.append((i/N,j/(len(rings)-1)))
 for j in range(len(rings)-1):
  for i in range(N):
   a=j*(N+1)+i;f.append((a,a+N+1,a+N+2,a+1))
 f.append(tuple(range(N)));f.append(tuple((len(rings)-1)*(N+1)+i for i in range(N-1,-1,-1)))
 return mesh(name,v,f,m,uv,True)
def tube(name,pts,r,m,N=8):
 # continuous swept mesh, no disconnected spheres or overlapping elbows
 v=[];f=[];uv=[]
 for i,p in enumerate(pts):
  t=Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(0,i-1)]);t.normalize()
  a=t.cross(Vector((0,1,0)))
  if a.length<.05:a=t.cross(Vector((1,0,0)))
  a.normalize();b=t.cross(a).normalized()
  for j in range(N+1):
   q=Vector(p)+r*(cos(j*2*pi/N)*a+sin(j*2*pi/N)*b);v.append(tuple(q));uv.append((j/N,i/(len(pts)-1)))
 for i in range(len(pts)-1):
  for j in range(N):
   a=i*(N+1)+j;f.append((a,a+N+1,a+N+2,a+1))
 return mesh(name,v,f,m,uv,True)
def smoothpath(points,steps=6):
 p=[Vector(x) for x in points];out=[]
 for i in range(len(p)-1):
  a=p[max(0,i-1)];b=p[i];c=p[i+1];d=p[min(len(p)-1,i+2)]
  for j in range(steps):
   t=j/steps;out.append(tuple(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)))
 return out+[tuple(p[-1])]
def disk_print(name,at,r,m):
 v=[at]+[(at[0]+r*cos(2*pi*i/64),at[1],at[2]+r*sin(2*pi*i/64)) for i in range(64)]
 uv=[(.5,.5)]+[(.5+.5*cos(2*pi*i/64),.5-.5*sin(2*pi*i/64)) for i in range(64)]
 f=[(0,(i+1)%64+1,i+1) for i in range(64)]
 return mesh(name,v,f,m,uv)
def front_print(name,at,w,h,m):
 x,y,z=at;return mesh(name,[(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],[(0,1,2,3)],m,[(0,0),(1,0),(1,1),(0,1)])
def join_groups(root,exclude=()):
 # Join static per-material islands under the correct named animation stage.
 # Keep actual pivots and the special RadioLamp/DeskGlassBulb mesh.
 groups={}
 for o in list(root.children):
  if o.type=='MESH' and o.name not in exclude and len(o.data.materials)==1:groups.setdefault(o.data.materials[0].name,[]).append(o)
 for key,objs in groups.items():
  if len(objs)<2:continue
  bpy.ops.object.select_all(action='DESELECT')
  for o in objs:o.select_set(True)
  bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();objs[0].name='Batched '+key
def finish(root,filename):
 for o in bpy.data.objects:
  if o.type=='MESH':
   bpy.context.view_layer.objects.active=o;mod=o.modifiers.new('Export triquad tangents','TRIANGULATE');bpy.ops.object.modifier_apply(modifier=mod.name)
 bpy.ops.object.select_all(action='SELECT')
 bpy.ops.export_scene.gltf(filepath=str(P/filename),export_format='GLB',export_apply=True,export_yup=True,export_animations=False,export_texcoords=True,export_normals=True,export_tangents=True)
def common():
 return (mat('Warm satin Bakelite',(.05,.04,.03),.36,0,'bakelite'),mat('Carbon black molded rubber',(.035,.031,.027),.68,0,'rubber'),mat('Satin nickel',(.55,.53,.45),.35,.76,'nickel'),mat('Ivory enamel',(.75,.65,.44),.43),mat('Deep charcoal',(.013,.017,.017),.82))
# PHONE — real 10 perforations, separate fixed number plate and movable finger wheel.
clear();bak,rub,nick,ivory,dark=common();ink=mat('Printed enamel number dial',(1,1,1),.43,0,print_tex='dial.png')
badge=mat('Printed factory badge',(1,1,1),.43,0,print_tex='telephone_badge.png')
root=empty('Phone');stage=empty('NumberplateStage',(0,.078,.024));hand=empty('Handset',(0,.114,-.048));set_parent(stage,root);set_parent(hand,root)
def part(o,p=root):set_parent(o,p);return o
part(rect_shell('Molded taper integral body',[(.094,.079,.003),(.105,.086,.009),(.105,.086,.021),(.096,.080,.045),(.078,.066,.070),(.065,.057,.076)],bak))
part(rect_shell('Recessed bottom seam',[(.094,.079,.003),(.102,.083,.005),(.102,.083,.010),(.094,.079,.011)],rub))
for x in [-.075,.075]:
 for z in [-.057,.057]:part(cyl('Felt rubber foot',(x,.001,z),.014,.005,rub,N=20))
# Distinct cradle ears and plungers; receiver ends rest on supports rather than merge.
for x in [-.080,.080]:
 part(box('Cradle saddle',(x,.077,-.048),(.036,.024,.044),bak,.006))
 for z in [-.068,-.028]:
  part(box('Raised cradle lip',(x,.090,z),(.032,.014,.009),bak,.003))
 part(cyl('Hook switch plunger',(x,.088,-.048),.005,.014,nick,N=16))
part(cyl('Stationary dial bezel',(0,.075,.024),.059,.009,nick,N=64))
part(cyl('Recessed fixed enamel plate',(0,.079,.024),.055,.004,ivory,N=64));part(disk_print('Fixed printed number ring',(0,.0812,.024),.0547,ink))
wheel=cyl('Perforated rotating finger wheel',(0,.085,.024),.055,.006,bak,N=64,b=.0007)
for i in range(10):
 a=(35+i*31)*pi/180;x=.040*cos(pi/2-a);z=-.040*sin(pi/2-a)
 cutter=cyl('temporary drill',(x,.085,.024+z),.0103,.020,dark,N=18,b=.0001)
 bpy.context.view_layer.objects.active=wheel;mod=wheel.modifiers.new('Actual finger hole','BOOLEAN');mod.operation='DIFFERENCE';mod.solver='EXACT';mod.object=cutter;bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cutter,do_unlink=True)
part(wheel,stage)
part(cyl('Hub cap',(0,.089,.024),.019,.003,nick,N=40),stage)
part(cyl('Recessed hub insert',(0,.091,.024),.015,.002,ivory,N=32),stage)
part(box('Fixed finger stop',(.047,.090,.061),(.013,.008,.019),nick,.002))
part(box('Recessed identification frame',(0,.037,.081),(.047,.016,.005),nick,.0015));part(front_print('Printed identification plate',(0,.037,.0839),.041,.011,badge))
# Handset grip: sculpted tapered continuous spine and separate transducer housings.
grip_pts=[(-.082,.125,-.048),(-.057,.132,-.048),(-.028,.137,-.048),(0,.138,-.048),(.028,.137,-.048),(.057,.131,-.048),(.082,.124,-.048)]
part(tube('Continuous handset grip',smoothpath(grip_pts),.015,bak,18),hand)
for x in [-.082,.082]:
 part(lathe('Handset transducer housing',(x,.114,-.048),[(.020,-.025),(.027,-.022),(.030,-.016),(.029,-.006),(.025,.003),(.018,.012),(.007,.017),(.0001,.018)],bak,40),hand)
 part(cyl('Speaker rim',(x,.090,-.048),.025,.004,rub,N=40),hand)
 part(cyl('Perforated speaker plate',(x,.087,-.048),.019,.002,nick,N=36),hand)
 for k in range(7):
  a=k*2*pi/7;part(cyl('Acoustic perforation',(x+.011*cos(a),.0857,-.048+.011*sin(a)),.0016,.0007,dark,axis=(0,1,0),N=8,b=.0001),hand)
part(cyl('Handset cable strain relief',(-.111,.108,-.038),.005,.012,rub,axis=(-1,0,0),N=16),hand)
part(cyl('Body receiver jack',(-.103,.035,-.036),.006,.010,rub,axis=(-1,0,0),N=16))
# Separate line to wall concealed below desk's rear edge. Connected to body.
part(cyl('Desk line strain relief',(.045,.018,-.085),.004,.012,rub,axis=(0,0,-1),N=16))
part(tube('Connected telephone line',smoothpath([(.045,.018,-.090),(.047,.004,-.110),(.018,.004,-.160),(-.010,.004,-.236),(-.010,-.014,-.330),(-.010,-.10,-.33)]),.0025,rub))
join_groups(root);join_groups(hand);join_groups(stage);finish(root,'phone-r11.glb')
# RADIO — military-utility enamel case, inset woven grille & readable printed tuner.
clear();bak,rub,nick,ivory,dark=common();green=mat('Olive enamel steel',(.08,.14,.12),.47,.24,'enamel');cloth=mat('Woven speaker cloth',(.12,.11,.08),.86,0,'cloth');scale=mat('Printed station scale',(1,1,1),.35,0,print_tex='radio_scale.png')
amber=mat('Amber glass pilot',(.8,.24,.055),.21);black=mat('Recessed speaker shadow',(.018,.019,.016),.95)
root=empty('ThrashersRadio')
def part(o,p=root):set_parent(o,p);return o
part(box('Rounded pressed enamel case',(0,.083,0),(.292,.158,.150),green,.011))
part(box('Rear closure seam',(0,.084,-.070),(.278,.145,.012),bak,.005))
for x in [-.132,.132]:
 part(box('Protective end molding',(x,.083,.004),(.026,.165,.161),rub,.007))
 for z in [-.047,.047]:part(box('Isolating foot',(x,.002,z),(.021,.007,.026),rub,.002))
part(box('Inset face frame',(0,.082,.075),(.244,.139,.009),bak,.005))
part(box('Tuner display frame',(0,.121,.081),(.214,.046,.006),nick,.003))
part(front_print('Printed tuning scale',(0,.121,.0845),.205,.039,scale))
# Speaker grille recessed behind protective rim; actual inset fabric, staggered ribs.
part(box('Inset grille surround',(-.054,.051,.081),(.108,.071,.009),nick,.004))
part(box('Speaker cavity',(-.054,.051,.086),(.100,.063,.003),black,.002))
part(box('Textured woven speaker fabric',(-.054,.051,.088),(.094,.057,.003),cloth,.002))
for i in range(7):
 y=.027+i*.008;part(box('Grille reinforcing rib',(-.054,y,.090),(.097,.0017,.003),bak,.0006))
for x in [.034,.093]:
 part(cyl('Knurled dial metal bushing',(x,.049,.083),.024,.006,nick,axis=(0,0,1),N=40))
 part(cyl('Recessed tactile volume knob',(x,.049,.092),.022,.013,bak,axis=(0,0,1),N=40))
 # Knurl molded directly as alternating radial profile, one contiguous ring.
 v=[];f=[];uv=[]
 for j,zz in enumerate([.088,.099]):
  for i in range(60):
   a=2*pi*i/60;r=.0225 if i%3==0 else .0214;v.append((x+r*cos(a),.049+r*sin(a),zz));uv.append((i/60,j))
 for i in range(60):f.append((i,(i+1)%60,(i+1)%60+60,i+60))
 part(mesh('Molded radial grip serrations',v,f,rub,uv,False))
 part(box('Ivory dial pointer',(x+.009,.058,.099),(.003,.011,.002),ivory,.0003))
for x in [-.113,.113]:
 for y in [.023,.142]:
  part(cyl('Recessed service screw',(x,y,.084),.0032,.002,nick,axis=(0,0,1),N=16))
  part(box('Screw slot',(x,y,.0853),(.0038,.0006,.0004),dark,.0001))
lamp=empty('RadioLamp',(.115,.095,.086));set_parent(lamp,root)
part(cyl('Pilot chrome bezel',(.115,.095,.085),.0055,.003,nick,axis=(0,0,1),N=24))
part(sphere('PilotLens',(.115,.095,.088),(.004,.004,.0023),amber),lamp)
# Top recessed ventilation, louver lips and connected folding antenna.
for i in range(7):
 x=-.063+i*.017;part(box('Vent recess',(x,.163,.006),(.008,.002,.048),dark,.001))
 part(box('Raised vent lip',(x,.164,.006),(.002,.003,.048),green,.001))
part(cyl('Antenna swivel',(.099,.165,-.044),.010,.009,nick,N=24))
part(tube('Collapsed telescopic antenna',[(.099,.169,-.044),(.101,.225,-.052),(.106,.285,-.058)],.0035,nick,N=12))
part(sphere('Antenna tip',(.106,.285,-.058),(.006,.006,.006),rub))
part(cyl('Power line socket',(.075,.025,-.078),.005,.011,rub,axis=(0,0,-1),N=20))
part(tube('Connected radio power line',smoothpath([(.075,.025,-.084),(.080,.006,-.104),(.045,.006,-.137),(.020,.006,-.186),(.012,-.018,-.219),(.012,-.095,-.219)]),.0026,rub))
join_groups(root);finish(root,'radio-r11.glb')
# LAMP — separate cast base, compact articulate neck, rolled hollow shade, no bulb clipping.
clear();bak,rub,nick,ivory,dark=common();ochre=mat('Ochre enamel',(.35,.24,.10),.45,.24,'lamp');milk=mat('Milk glass bulb',(.87,.75,.49),.22,.0);inner=mat('Reflective ivory enamel',(.76,.71,.55),.32,.15)
root=empty('DeskAnglepoise')
def part(o,p=root):set_parent(o,p);return o
part(lathe('Weighted cast lamp base',(0,0,0),[(.062,0),(.070,.005),(.070,.012),(.066,.022),(.056,.029),(.043,.031),(.0001,.031)],ochre))
part(lathe('Bottom felt gasket',(0,0,0),[(.061,-.001),(.066,.001),(.066,.004),(.061,.005)],rub))
part(cyl('Base hinge collar',(0,.043,0),.016,.025,nick))
# Shape supports shade center z=.105; joint geometry substantial and readable.
pts=smoothpath([(0,.051,0),(0,.125,-.025),(0,.22,-.020),(0,.285,.022),(0,.306,.090)],6)
part(tube('Sculpted lamp neck',pts,.0085,nick,14))
part(sphere('Upper swivel joint',(0,.305,.090),(.016,.013,.013),bak))
part(cyl('Shade collar',(0,.290,.105),.016,.026,ochre,N=32))
# Open bottom shell with inward return lip; no overlapping closed primitive shade.
part(lathe('Rolled enamel shade',(0,.294,.105),[(.016,.009),(.024,.002),(.041,-.015),(.064,-.037),(.081,-.064),(.085,-.073),(.083,-.078),(.079,-.078),(.077,-.073)],ochre,64))
part(lathe('Interior ivory reflector',(0,.294,.105),[(.077,-.073),(.059,-.039),(.036,-.018),(.019,-.002),(.013,.003)],inner,64))
part(sphere('DeskGlassBulb',(0,.244,.105),(.022,.031,.022),milk))
part(cyl('Bulb holder',(0,.279,.105),.013,.018,bak))
part(box('Base tactile toggle',(.034,.031,.009),(.013,.007,.018),bak,.002))
part(box('Toggle lever',(.034,.037,.009),(.006,.010,.008),nick,.001))
part(cyl('Rear wire grommet',(-.019,.012,-.064),.004,.010,rub,axis=(0,0,-1),N=16))
part(tube('Connected lamp power line',smoothpath([(-.019,.012,-.069),(-.020,.005,-.083),(-.048,.005,-.095),(-.06,.005,-.155),(-.06,-.022,-.18),(-.06,-.11,-.18)]),.0027,rub))
join_groups(root,('DeskGlassBulb',));finish(root,'keeper-anglepoise-r11.glb')
