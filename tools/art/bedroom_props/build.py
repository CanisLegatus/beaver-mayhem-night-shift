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
def box(name,at,size,m,b=.002,s=3):
 bpy.ops.mesh.primitive_cube_add(size=1,location=xyz(at));o=bpy.context.object;o.name=name;o.dimensions=(size[0],size[2],size[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);return bevel(o,b,s)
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
# Bedroom furnishings. Geometry and texture coordinates are actual metres.
def plane_uv(name,verts,uv,m):
 return mesh(name,verts,[(0,1,2,3)],m,uv)
def pbr(name,tex,rough=.6,met=0):return mat(name,(.5,.4,.3),rough,met,tex)
def shape_cushion(name,at,w,d,h,m):
 # Closed lofted cushion with tapered corners and piped perimeter.
 v=[];uv=[];f=[];U=30;V=18
 for side in [1,-1]:
  for j in range(V+1):
   for i in range(U+1):
    u=i/U;s=j/V;loft=pow(max(0,sin(pi*u)*sin(pi*s)),.55)
    x=(u-.5)*w*(.91+.09*sin(pi*s));z=(s-.5)*d*(.89+.11*sin(pi*u))
    y=side*(.014+.5*h*loft)+.012*sin(u*pi*5+s*2)*loft
    v.append((at[0]+x,at[1]+y,at[2]+z));uv.append((u,s))
 stride=U+1;layer=stride*(V+1)
 for side in [0,1]:
  for j in range(V):
   for i in range(U):
    a=side*layer+j*stride+i;face=(a,a+stride,a+stride+1,a+1)
    f.append(face if side==0 else face[::-1])
 edges=[i for i in range(stride)]+[j*stride+U for j in range(1,V+1)]+[V*stride+i for i in range(U-1,-1,-1)]+[j*stride for j in range(V-1,0,-1)]
 for i,a in enumerate(edges):
  b=edges[(i+1)%len(edges)];f.append((a,b,b+layer,a+layer))
 return mesh(name,v,f,m,uv,True)
def cloth_drape(name,at,w,d,mat,quilt=True):
 # True sewn textile curved over mattress edges, no separate vertical slabs.
 U=44;V=48;v=[];uv=[];faces=[]
 for j in range(V+1):
  for i in range(U+1):
   u=i/U;t=j/V
   # Fabric remains within the old 1.18m bed collision envelope.
   q=abs(u-.5)*2;edge=max(0,(q-.84)/.16);end=max(0,(abs(t-.5)-.43)/.07)
   x=math.copysign(.550*(q/.84) if q<=.84 else .550+.018*edge,u-.5);z=(t-.5)*d
   pad=(.027 if quilt else .008)*(sin(u*pi*6)**2)*(sin(t*pi*8)**2)
   wave=.012*sin(u*7*pi+t*3.1)+.007*cos(t*6*pi+u*5)
   y=.012+pad+wave-.155*edge**.95-.009*end**1.8
   # Softly curved selvage, drape follows silhouette and has asymmetry.
   x+=.003*sin(t*pi*5)*edge;z+=.005*cos(u*pi*7)*end
   v.append((at[0]+x,at[1]+y,at[2]+z));uv.append((u,t))
 for j in range(V):
  for i in range(U):
   a=j*(U+1)+i;faces.append((a,a+U+1,a+U+2,a+1))
 o=mesh(name,v,faces,mat,uv,True)
 bpy.context.view_layer.objects.active=o;mod=o.modifiers.new('Textile thickness','SOLIDIFY');mod.thickness=.008 if quilt else .006;bpy.ops.object.modifier_apply(modifier=mod.name)
 return o,v,U,V
# Actual bed. Frame bounds match the original visual/collision envelope exactly.
clear();wood=pbr('Varnished tea-brown ash','bedwood',.52);edge=pbr('Dark varnished joinery','woodedge',.49);linen=pbr('Warm woven linen','linen',.92);quilt=pbr('Hand stitched rust quilt','quilt',.91);blanket=pbr('Olive woven stripe throw','blanket',.91);rub=pbr('Dark hardware','rubber',.76);brass=pbr('Patinated brass','brass',.37,.68)
root=empty('BedroomBed')
def part(o,p=root):set_parent(o,p);return o
# Separate side rails, plinths, end panels, mortised posts and turned feet.
for x in [-.50,.50]:
 part(box('Side rail',(x,.355,0),(.108,.24,1.98),wood,.026))
 part(box('Rail edge moulding',(x,.444,0),(.118,.038,1.98),edge,.012))
 part(box('Rail lower bead',(x,.252,0),(.112,.036,1.98),edge,.008))
for z,ht in [(-1.025,.72),(1.025,.35)]:
 cy=.45+ht*.5
 for x in [-.53,.53]:
  part(lathe('Turned bed post',(x,0,z),[(.045,.025),(.061,.07),(.045,.15),(.043,.26),(.052,.37),(.045,.46),(.043,cy+ht*.39),(.060,cy+ht*.45),(.058,cy+ht*.50),(.033,cy+ht*.55),(.001,cy+ht*.56)],edge,32))
 part(box('Head or foot panel',(0,cy,z),(1.02,ht*.88,.085),wood,.025))
 direction=1 if z<0 else -1
 part(box('Inset grain panel',(0,cy,z+direction*.047),(.87,ht*.64,.018),edge,.008))
 part(box('Raised center panel',(0,cy,z+direction*.058),(.78,ht*.53,.018),wood,.012))
 part(box('Rounded crest rail',(0,cy+ht*.43,z),(1.08,.068,.107),wood,.025))
 part(box('Lower rail',(0,cy-ht*.40,z),(1.03,.055,.10),edge,.015))
 for x in [-.43,.43]:
  part(cyl('Small mortise fastener',(x,.38,z+direction*.054),.007,.002,brass,axis=(0,0,direction),N=16,b=.0002))
# Mattress has a rounded soft edge and real piping at the two stitched seams.
part(rect_shell('Soft mattress core',[(.47,.94,.442),(.535,.994,.457),(.545,1.006,.500),(.545,1.006,.595),(.532,.988,.628),(.497,.949,.645)],linen))
for yy in [.475,.620]:
 pts=[]
 for i in range(129):
  a=i*2*pi/128;pts.append((.536*math.copysign(abs(cos(a))**.45,cos(a)),yy,1.0*math.copysign(abs(sin(a))**.45,sin(a))))
 part(tube('Mattress sewn edge piping',pts,.006,linen,N=8))
# Closed pillow, characteristic loft and textile side piping.
part(shape_cushion('Puffed linen pillow',(0,.671,-.69),.83,.44,.126,linen))
# A continuously draped quilt: the same simulated sheet at foot and sides.
o,v,U,V=cloth_drape('Continuous padded patchwork quilt',(0,.681,.235),1.135,1.39,quilt);part(o)
per=[i for i in range(U+1)]+[j*(U+1)+U for j in range(1,V+1)]+[V*(U+1)+i for i in range(U-1,-1,-1)]+[j*(U+1) for j in range(V-1,0,-1)]+[0]
part(tube('Sewn quilt selvage',[v[i] for i in per],.005,edge,N=6))
# Folded wool blanket has volume, roll and cloth texture, not a hard panel.
part(shape_cushion('Folded wool blanket',(0,.688,-.36),1.015,.255,.088,blanket))
for x in [-.47,.47]:
 part(tube('Folded throw edge',smoothpath([(x,.70,-.47),(x,.73,-.37),(x,.70,-.25)]),.006,blanket,N=8))
join_groups(root);finish(root,'bedroom_bed.glb')
# CRT station with a real curved glass view, embossed vents, physical key caps
# and printed Cyrillic legends. All sizes fit the original desk envelope.
clear();case=pbr('Warm molded beige ABS','crt',.63);keys=pbr('Ivory keys','keys',.68);rub=pbr('Charcoal molded seams','rubber',.76);brass=pbr('Satin contact metal','brass',.37,.66)
black=mat('Black recessed apertures',(.023,.026,.021),.88);green=mat('Green indicator',(.12,.40,.17),.28)
screen=mat('Printed phosphor CRT glass',(.2,.3,.2),.28,.03,print_tex='screen.png')
bs=screen.node_tree.nodes.get('Principled BSDF');im=next(x for x in screen.node_tree.nodes if x.type=='TEX_IMAGE');screen.node_tree.links.new(im.outputs['Color'],bs.inputs['Emission Color']);bs.inputs['Emission Strength'].default_value=.24
ink=mat('Printed dual alphabet keys',(1,1,1),.70,0,print_tex='keyboard_atlas.png');root=empty('BedroomWorkstation')
def part(o,p=root):set_parent(o,p);return o
# CRT mount p=(-.25,.80,0), front towards +Z.
p=(-.25,.80,0)
def off(x,y,z):return (p[0]+x,p[1]+y,p[2]+z)
part(box('Weighty CRT base',off(0,.039,-.005),(.43,.078,.33),case,.024))
part(box('Foot isolation pad',off(0,.010,-.005),(.40,.016,.30),rub,.012))
part(cyl('Tilt swivel',off(0,.112,-.020),.106,.084,case,N=40))
# Tapered rear housing: a soft chamfered molded wedge, not intersecting cubes.
def rear_case():
 # Custom variable rounded rectangle sections in XY along depth.
 rows=[(-.300,.155,.145),(-.273,.200,.171),(-.140,.252,.204),(.100,.277,.213),(.148,.273,.207)]
 n=48;v=[];uv=[];f=[]
 for j,(z,xr,yr) in enumerate(rows):
  for i in range(n+1):
   a=i*2*pi/n;v.append(off(xr*math.copysign(abs(cos(a))**.48,cos(a)),.347+yr*math.copysign(abs(sin(a))**.48,sin(a)),z));uv.append((i/n,j/(len(rows)-1)))
 for j in range(len(rows)-1):
  for i in range(n):
   a=j*(n+1)+i;f.append((a,a+1,a+n+2,a+n+1))
 f.append(tuple(range(n-1,-1,-1)));f.append(tuple((len(rows)-1)*(n+1)+i for i in range(n)))
 return mesh('Sculpted tapered CRT rear housing',v,f,case,uv,True)
part(rear_case())
part(box('Molded monitor fascia',off(0,.347,.143),(.548,.426,.072),case,.032))
part(box('Recessed black screen seal',off(0,.363,.180),(.458,.330,.025),rub,.025))
# Curved glass follows a shallow convex face with rounded corners.
U=30;V=24;verts=[];uv=[];faces=[]
for j in range(V+1):
 for i in range(U+1):
  u=i/U;v=j/V;xx=(u-.5)*.416*(.92+.08*sin(pi*v));yy=(v-.5)*.292*(.90+.10*sin(pi*u))
  zz=.192+.017*sin(pi*u)*sin(pi*v);verts.append(off(xx,.362+yy,zz));uv.append((u,v))
for j in range(V):
 for i in range(U):
  a=j*(U+1)+i;faces.append((a,a+1,a+U+2,a+U+1))
part(mesh('Convex phosphor screen',verts,faces,screen,uv,True))
# Molded back ventilation and recessed slots on top and right side.
part(box('Recessed molded ventilation panel',off(0,.557,-.048),(.335,.012,.143),case,.007,2))
for i in range(10):
 x=(i-4.5)*.032;part(box('Dark vent aperture',off(x,.564,-.048),(.016,.002,.112),black,.001,1))
for i in range(7):
 y=.423-i*.026;part(box('Right side ventilation',off(.267,y,-.040),(.006,.010,.155),black,.002,1))
for x in [.124,.163,.202]:
 part(cyl('Mechanical adjustment button',off(x,.157,.184),.012,.013,case,axis=(0,0,1),N=20))
part(cyl('Power switch',off(.232,.157,.184),.013,.014,rub,axis=(0,0,1),N=20));part(sphere('Green power jewel',off(.232,.183,.185),(.005,.005,.003),green))
# Keyboard base wedge, actual keycaps physically separated.
k=(-.24,.833,.216)
part(box('Keyboard lower molded shell',(k[0],k[1],k[2]),(.50,.047,.18),case,.012,2))
part(box('Dark keyboard channel',(k[0],k[1]+.025,k[2]),(.474,.008,.156),rub,.005,1))
rows=[line.split('|') for line in (P/'keyboard_labels.txt').read_text().splitlines()]
pv=[];puv=[];pf=[];index=0
def key(i,lab,x,z,w,d,y):
 part(box('Individual tapered key cap',(x,y,z),(w,.014,d),keys,.0025,1))
 # Physical surface ink follows the actual top of each key. UV tile padding
 # protects edges against filtering/bleed.
 u0=(i%16*64+3)/1024;u1=(i%16*64+61)/1024;v0=1-((i//16)*64+61)/512;v1=1-((i//16)*64+3)/512
 j=len(pv);pv.extend([(x-w*.44,y+.0072,z-d*.44),(x+w*.44,y+.0072,z-d*.44),(x+w*.44,y+.0072,z+d*.44),(x-w*.44,y+.0072,z+d*.44)]);puv.extend([(u0,v1),(u1,v1),(u1,v0),(u0,v0)]);pf.append((j,j+3,j+2,j+1))
for j,row in enumerate(rows[:5]):
 start=k[0]-.226;w=.025;gap=.0014;z=k[2]-.064+j*.027;y=k[1]+.036+(4-j)*.0014
 for lab in row:
  ww=.0235 if len(lab)<=3 else .027
  if lab=='ESC':ww=.027
  x=start+ww*.5;key(index,lab,x,z,ww-.002,.022,y);index+=1;start+=ww+gap
# bottom row: retained long spacebar, separate controls and arrows.
widths=[.032,.025,.113,.025,.030,.023,.023,.023,.023];x=k[0]-.226;z=k[2]+.066
for j,(lab,w) in enumerate(zip(rows[5][:9],widths)):
 key(index,lab,x+w*.5,z,w-.003,.022,k[1]+.036);x+=w+.002;index+=1
# Numeric keypad in reserved right strip; 3 × 3, 0 + decimal.
for j,lab in enumerate(rows[5][9:]):
 col=j%3;row=j//3;x=k[0]+.160+col*.025;z=k[2]-.036+row*.026
 key(index,lab,x,z,.022,.021,k[1]+.037);index+=1
part(mesh('Single printed keyboard atlas',pv,pf,ink,puv))
# Desk mouse: sculpted two-button body and real cord channel.
m=(.151,.850,.225)
v=[];uv=[];f=[];n=40
for j,(rx,rz,y) in enumerate([(.030,.052,.822),(.036,.060,.829),(.038,.062,.841),(.036,.058,.856),(.030,.048,.870),(.017,.027,.878),(.001,.001,.880)]):
 for i in range(n+1):
  a=i*2*pi/n;x=rx*math.copysign(abs(cos(a))**.75,cos(a));z=rz*math.copysign(abs(sin(a))**.75,sin(a));v.append((m[0]+x,y+.004*sin(a),m[2]+z));uv.append((i/n,j/6))
for j in range(6):
 for i in range(n):
  a=j*(n+1)+i;f.append((a,a+n+1,a+n+2,a+1))
f.append(tuple(range(n)));f.append(tuple(6*(n+1)+i for i in range(n-1,-1,-1)))
part(mesh('Sculpted two-button ball mouse shell',v,f,case,uv,True))
part(tube('Physical mouse button divide',[(m[0],.879,m[2]-.012),(m[0],.875,m[2]-.028),(m[0],.867,m[2]-.043),(m[0],.853,m[2]-.055)],.0013,rub,N=8))
part(tube('Mouse button hinge seam',[(m[0]-.028,.867,m[2]-.012),(m[0],.879,m[2]-.012),(m[0]+.028,.867,m[2]-.012)],.0013,rub,N=8))
part(cyl('Mouse strain relief',(m[0],m[1]+.004,m[2]-.063),.004,.012,rub,axis=(0,0,-1),N=16))
part(tube('Mouse connected line',smoothpath([(m[0],m[1]+.004,m[2]-.069),(.18,.811,.12),(.23,.811,.06),(.29,.811,-.041),(.34,.811,-.18),(.37,.84,-.14)]),.0025,rub))
# Small horizontal PC chassis with real inset bays, power button and panel.
s=(.50,.925,-.012)
part(box('System enclosure',s,(.28,.225,.225),case,.021))
part(box('Recessed system front',(s[0],s[1],.104),(.255,.205,.013),rub,.006))
for y in [.89,.947,.995]:
 part(box('Separate drive face',(s[0],y,.113),(.235,.047,.013),case,.004))
 part(box('Inset disk aperture',(s[0]-.012,y+.004,.121),(.169,.010,.004),black,.001,1))
 part(box('Drive eject lever',(s[0]+.091,y-.010,.123),(.024,.012,.008),rub,.002))
part(box('Power panel',(s[0],.840,.114),(.23,.021,.010),case,.004))
part(cyl('Power push switch',(s[0]+.075,.840,.124),.009,.008,rub,axis=(0,0,1),N=20))
part(sphere('Status LED',(s[0]-.080,.840,.125),(.004,.004,.003),green))
for i in range(7):part(box('Side chassis vent',(s[0]+.141,.963+i*.010,s[2]),(.003,.004,.11),black,.001,1))
part(tube('Keyboard attached cable',smoothpath([(-.24,.845,k[2]-.09),(-.21,.813,.07),(-.19,.813,-.04),(.11,.815,-.16),(.30,.82,-.145),(.37,.85,-.128)]),.003,rub))
part(tube('CRT signal cable',smoothpath([(-.20,.89,-.237),(-.17,.817,-.28),(.04,.813,-.302),(.26,.814,-.24),(.48,.84,-.126)]),.003,rub))
join_groups(root);finish(root,'bedroom_workstation.glb')
# Clock face mounted at historical position, existing Godot hands preserved.
clear();edge=pbr('Bakelite wood brown','woodedge',.49);brass=pbr('Brushed bronze rim','brass',.37,.64);face=mat('Printed Soviet wall-clock dial',(1,1,1),.48,0,print_tex='clock_dial.png');paper=pbr('Cream rim support','linen',.88);root=empty('BedroomClock')
def part(o,p=root):set_parent(o,p);return o
# Static back and actual stepped rim projected along +Z, face recessed.
part(cyl('Clock casing',(0,0,0),.225,.064,edge,axis=(0,0,1),N=72,b=.012))
part(cyl('Dial support',(0,0,.035),.199,.019,paper,axis=(0,0,1),N=64,b=.002))
# Annular rolled bronze bezel, no glass sheet covering the animated hands.
def bezel():
 n=80;v=[];uv=[];f=[]
 rr=[(.201,.043),(.207,.048),(.214,.046),(.224,.030),(.225,.014)]
 for j,(r,z) in enumerate(rr):
  for i in range(n+1):
   a=i*2*pi/n;v.append((r*cos(a),r*sin(a),z));uv.append((i/n,j/(len(rr)-1)))
 for j in range(len(rr)-1):
  for i in range(n):
   a=j*(n+1)+i;f.append((a,a+n+1,a+n+2,a+1))
 return mesh('Rolled bronze clock bezel',v,f,brass,uv,True)
part(bezel())
v=[(0,0,.045)]+[(.197*cos(2*pi*i/96),.197*sin(2*pi*i/96),.045) for i in range(96)];uv=[(.5,.5)]+[(.5+.5*cos(2*pi*i/96),.5+.5*sin(2*pi*i/96)) for i in range(96)];f=[(0,i+1,(i+1)%96+1) for i in range(96)]
part(mesh('Real printed dial face',v,f,face,uv))
join_groups(root);finish(root,'bedroom_clock.glb')
