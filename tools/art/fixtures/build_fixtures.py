# Blender background builder. Geometry is authored in the existing Godot metres.
# blender -b -t 2 -P tools/art/fixtures/build_fixtures.py
import bpy, math, os
from mathutils import Vector
from pathlib import Path
ROOT=Path.cwd(); OUT=ROOT/'assets/jobs/guard/fixtures'; MAP=ROOT/'assets/nightshift/art/materials'; OUT.mkdir(exist_ok=True)
def gp(p):return (p[0],-p[2],p[1])
def reset():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for m in list(bpy.data.materials):bpy.data.materials.remove(m)
 for im in list(bpy.data.images):
  if im.users==0:bpy.data.images.remove(im)
def mat(name,c,rough=.48,metal=0.,family=None):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1);p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 # Same art-family PBR micro-normal: understated, not noisy. Existing baked material art, shared size.
 if family:
  n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(str(MAP/(family+'_normal.png')),check_existing=True);n.image.colorspace_settings.name='Non-Color';n.image.scale(96,96);n.image.pack();normal=m.node_tree.nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.18;m.node_tree.links.new(n.outputs['Color'],normal.inputs['Color']);m.node_tree.links.new(normal.outputs['Normal'],p.inputs['Normal'])
 return m
def plate_mat(name,png):
 m=mat(name,(.7,.7,.7),.7,0);p=m.node_tree.nodes.get('Principled BSDF');n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(str(png),check_existing=True);m.node_tree.links.new(n.outputs['Color'],p.inputs['Base Color']);return m
def assign(o,m):o.data.materials.clear();o.data.materials.append(m);return o
def bevel(o,w):
 mod=o.modifiers.new('Physical rolled radii','BEVEL');mod.width=w;mod.segments=3;mod.limit_method='ANGLE';mod.affect='EDGES';mod.profile=.5
 wn=o.modifiers.new('Weighted face normals','WEIGHTED_NORMAL');wn.keep_sharp=True;wn.weight=50
 for p in o.data.polygons:p.use_smooth=True
 return o
def box(name,pos,size,m,r=.002):
 bpy.ops.mesh.primitive_cube_add(size=1,location=gp(pos));o=bpy.context.object;o.name=name;o.dimensions=gp((size[0],size[1],-size[2]));bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);assign(o,m)
 if r:bevel(o,r)
 return o
def cylinder(name,pos,r,depth,m,axis='z',vertices=24):
 # default blender cylinder local +Z; match requested Godot axis
 bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=r,depth=depth,location=gp(pos));o=bpy.context.object;o.name=name
 if axis=='z':o.rotation_euler.x=math.pi/2
 elif axis=='x':o.rotation_euler.y=math.pi/2
 assign(o,m);bevel(o,min(.0007,depth*.18,r*.16));return o
def tube(name,points,r,m,res=4):
 d=bpy.data.curves.new(name,'CURVE');d.dimensions='3D';d.resolution_u=1;d.bevel_depth=r;d.bevel_resolution=res;d.resolution_u=6;d.use_fill_caps=True
 sp=d.splines.new('POLY');sp.points.add(len(points)-1)
 for p,v in zip(sp.points,points):p.co=(*gp(v),1)
 o=bpy.data.objects.new(name,d);bpy.context.collection.objects.link(o);o.data.materials.append(m);return o
def sticker(name,pos,w,h,m):
 x,y,z=pos; vs=[gp((x-w/2,y-h/2,z)),gp((x+w/2,y-h/2,z)),gp((x+w/2,y+h/2,z)),gp((x-w/2,y+h/2,z))];me=bpy.data.meshes.new(name);me.from_pydata(vs,[],[(0,1,2,3)]);me.update();u=me.uv_layers.new(name='UVMap');
 for i,v in enumerate([(0,0),(1,0),(1,1),(0,1)]):u.data[i].uv=v
 o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);assign(o,m);return o
def screw(name,p,metal,slot,rad=.0045):
 x,y,z=p;cylinder(name,(x,y,z),rad,.0024,metal,vertices=18);box(name+' slotted recess',(x,y,z+.0013),(rad*1.35,.0011,.0005),slot,0)
def export(name):
 # Bake all rounded normals and collapse one mesh per material group. Keeps draw calls bounded.
 objects=[o for o in bpy.context.scene.objects if o.type in ('MESH','CURVE')]
 for o in objects:
  bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
  if o.type=='CURVE':bpy.ops.object.convert(target='MESH');o=bpy.context.object
  for mod in list(o.modifiers):
   try:bpy.ops.object.modifier_apply(modifier=mod.name)
   except RuntimeError:pass
  bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
 groups={}
 for o in bpy.context.scene.objects:
  if o.type=='MESH':groups.setdefault(o.data.materials[0].name,[]).append(o)
 for key,objs in groups.items():
  bpy.ops.object.select_all(action='DESELECT')
  for o in objs:o.select_set(True)
  bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();bpy.context.object.name=name+' '+key
 # Join across all material groups to one mesh with several material surfaces; avoids extraneous objects.
 bpy.ops.object.select_all(action='SELECT');bpy.context.view_layer.objects.active=next(o for o in bpy.context.scene.objects if o.type=='MESH');bpy.ops.object.join();bpy.context.object.name=name
 bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_apply=True,export_yup=True)
 print('FIXTURE_EXPORT',name,len(bpy.context.object.data.polygons),len(bpy.context.object.data.materials))
def palette():
 return (mat('Warm grey-green enamel',(.145,.195,.155),.52,.42,'painted_metal'),mat('Gunmetal cast housing',(.045,.058,.055),.4,.51,'steel'),mat('Aged nickel fasteners',(.45,.44,.37),.42,.78,'steel'),mat('Phenolic dark seal',(.028,.030,.023),.72,0,'rubber'),mat('Warmed patinated brass',(.43,.285,.10),.3,.76,'brass'))
# Guard-specific mechanical timeclock, 175mm wide, retains old display plane +.091.
reset();en,gun,steel,seal,brass=palette();screen=mat('Dark green CRT glass',(.024,.07,.045),.28,.2);amber=mat('Amber bakelite pushbutton',(.82,.34,.045),.3,0);ink=plate_mat('Printed serial fascia',OUT/'terminal_print.png')
box('Wall mounting plate',(0,.102,-.072),(.184,.207,.018),gun,.006)
box('Die cast clock body',(0,.104,-.010),(.17,.192,.106),en,.010)
box('Cast front bezel',(0,.104,.049),(.162,.185,.032),gun,.006)
box('Inset front panel',(0,.104,.067),(.150,.174,.011),en,.004)
box('Display gasket',(0.007,.144,.078),(.126,.047,.013),seal,.004)
box('Recessed display glass',(0.007,.144,.085),(.108,.036,.004),screen,.002)
# Typography below the clock is applied to a real metal serial strip, not floating text.
box('Silk screened plate',(0,.190,.075),(.124,.016,.005),steel,.002)
sticker('Screen printed strip',(0,.190,.078),.118,.014,ink)
# Slot mouth and card guide have a real recess behind an overhang.
box('Slot lip',(0,.046,.078),(.122,.032,.029),gun,.004)
box('Card mouth',(0,.046,.094),(.108,.011,.003),seal,.0015)
box('Card lower guide',(0,.036,.104),(.118,.006,.014),steel,.002)
cylinder('Button brass bezel',(.046,.108,.086),.012,.013,brass)
cylinder('Amber pushbutton',(.046,.108,.096),.0085,.011,amber)
for x in [-.065,.065]:
 for y in [.028,.173]:screw('Service screw',(x,y,.076),steel,seal,.0039)
# Cable gland points down into enclosed backing, no dangling ends.
cylinder('Cable gland',(.046,.011,-.034),.007,.015,gun,axis='y');tube('Power lead',[(.046,.003,-.034),(.046,-.006,-.034),(.046,-.014,-.047),(.046,-.016,-.075)],.0035,seal)
export('guard-checkin-r16')
# Panel body internal fittings extend only within old body envelope. Existing dynamic lamps retained.
reset();en,gun,steel,seal,brass=palette();cer=mat('Warm ivory switch ceramics',(.47,.40,.29),.39,.02)
for y in [-.116,.116]:
 for x in [-.157,.157]:screw('Recessed enclosure screw',(x,y,.052),steel,seal,.004)
# Real compression grommets, paired mounting posts and keyed reset push-buttons.
for i in range(3):
 x=-.103+.103*i
 cylinder('Lamp seating ring',(x,.007,.066),.035,.010,brass)
 box('Rectangular reset mount',(x,-.066,.052),(.065,.040,.008),gun,.003)
 cylinder('Phenolic base',(x,-.066,.054),.019,.011,gun)
 cylinder('Ceramic insulation collar',(x,-.066,.062),.0165,.011,cer)
 cylinder('Black reset pushbutton',(x,-.066,.073),.012,.012,seal)
export('diagnostic-fittings-r16')
# Lid hardware attached to hinge transform; lower rolled seam and hinge knuckles.
reset();en,gun,steel,seal,brass=palette();ink=plate_mat('Enamel stamped electrical nameplate',OUT/'diagnostic_print.png')
box('Stamped nameplate',(.186,.070,.034),(.168,.065,.006),steel,.0028)
sticker('Plate actual print',(.186,.070,.038),.157,.057,ink)
for x in [.111,.261]:
 for y in [.045,.095]:screw('Nameplate rivet',(x,y,.0385),gun,seal,.0021)
for x in [.025,.351]:
 for y in [-.119,.119]:screw('Lid recessed screw',(x,y,.029),steel,seal,.0035)
for y in [-.095,.097]:
 cylinder('Hinge pin',(0.,y,.013),.0065,.038,steel,axis='y')
 cylinder('Hinge outer knuckle',(0.,y,.013),.009,.025,gun,axis='y')
box('Bent latch mounting',(.352,-.01,.035),(.030,.054,.009),gun,.003)
# latch paddle cast metal, shallower than old handle
box('Thumb latch',(.352,-.01,.049),(.022,.035,.017),brass,.004)
screw('Latch anchor',(.352,.009,.056),steel,seal,.003)
export('diagnostic-lid-r16')
# Cabinet bail handle with two realistic cast brackets on hinge-local right stile.
reset();en,gun,steel,seal,brass=palette()
for y in [.205,.271]:
 box('Bail handle base',(.402,y,.047),(.031,.025,.009),brass,.004)
 screw('Furniture screw',(.402,y,.053),steel,seal,.0034)
 # each spindle is mounted into the plate rather than floating
 cylinder('Bail pivot',(.402,y,.056),.007,.019,brass)
# Smooth hand-shaped brass bail, flattened arch in local y-z plane
pts=[]
for i in range(25):
 a=math.pi*i/24;pts.append((.402,.238-.033*math.cos(a),.061+.021*math.sin(a)))
tube('Bent brass grip',pts,.006,brass,4)
export('cabinet-hardware-r16')
