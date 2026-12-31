import bpy, math, sys, os, random
from mathutils import Vector
from math import sin,cos,pi
OUT=sys.argv[sys.argv.index('--')+1]
def clear():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,rough=.48,metal=0.,alpha=1.):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,alpha);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal;p.inputs['Alpha'].default_value=alpha
 if alpha==1. and name!='Cherry switch':
  # Low-frequency authored brush glaze, variation anchored to UV (no procedural runtime work).
  nodes=m.node_tree.nodes;links=m.node_tree.links
  N=128
  base=bpy.data.images.new(name+" Albedo",N,N,alpha=False)
  roughmap=bpy.data.images.new(name+" Rough",N,N,alpha=False)
  roughmap.colorspace_settings.name='Non-Color'
  pix=[]; rp=[]
  for j in range(N):
   y=j/N
   for i in range(N):
    x=i/N
    field=.95+.045*cos(x*2*pi+y*2*pi)+.026*sin(x*6*pi+sin(y*4*pi))+.014*cos(y*18*pi+sin(x*4*pi))
    # restrained, painterly material variation rather than scratch noise
    pix.extend([min(1,max(0,a*field)) for a in c]+[1])
    r=max(.06,min(.98,rough+.033*sin(x*4*pi+y*2*pi)+.018*cos(y*12*pi)))
    rp.extend((r,r,r,1))
  base.pixels.foreach_set(pix);roughmap.pixels.foreach_set(rp)
  base.pack();roughmap.pack()
  tex=nodes.new('ShaderNodeTexImage');tex.image=base;links.new(tex.outputs['Color'],p.inputs['Base Color'])
  tex2=nodes.new('ShaderNodeTexImage');tex2.image=roughmap;links.new(tex2.outputs['Color'],p.inputs['Roughness'])
 if alpha<1:
  try:m.surface_render_method='DITHERED'
  except:pass
 return m
def b(v):return (v[0],-v[2],v[1])
def mesh(name,verts,faces,material,uvs=None,polish=True):
 me=bpy.data.meshes.new(name);me.from_pydata([b(v) for v in verts],[],faces);me.update()
 ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob)
 me.materials.append(material)
 if polish:
  for p in me.polygons:p.use_smooth=True
 uv=me.uv_layers.new(name='SurfaceUV')
 if uvs:
  for poly in me.polygons:
   for j,l in enumerate(poly.loop_indices):uv.data[l].uv=uvs[poly.index][j]
 else:
  for poly in me.polygons:
   for l in poly.loop_indices:
    p=verts[me.loops[l].vertex_index];uv.data[l].uv=((math.atan2(p[2],p[0])/(2*pi))%1.,p[1]*6)
 return ob
def lathe(name,profile,m,N=48,power=2.,sz=1.,offset=(0,0,0)):
 v=[];f=[];uv=[]
 for r,h in profile:
  for j in range(N):
   a=2*pi*j/N
   k=(abs(cos(a))**power+abs(sin(a))**power)**(-1/power)
   v.append((offset[0]+r*cos(a)*k,offset[1]+h,offset[2]+r*sin(a)*k*sz))
 for i in range(len(profile)-1):
  for j in range(N):
   a=i*N+j; k=i*N+(j+1)%N
   f.append((a,(i+1)*N+j,(i+1)*N+(j+1)%N,k))
   uv.append(((j/N,i/(len(profile)-1)),(j/N,(i+1)/(len(profile)-1)),((j+1)/N,(i+1)/(len(profile)-1)),((j+1)/N,i/(len(profile)-1))))
 return mesh(name,v,f,m,uv)
def smooth_path(centers,radii,steps=4):
 points=[];sizes=[]
 for i in range(len(centers)-1):
  p0=Vector(centers[max(0,i-1)]);p1=Vector(centers[i]);p2=Vector(centers[i+1]);p3=Vector(centers[min(len(centers)-1,i+2)])
  for j in range(steps):
   t=j/steps;t2=t*t;t3=t2*t
   points.append(.5*(2*p1+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t2+(-p0+3*p1-3*p2+p3)*t3))
   sizes.append(radii[i]*(1-t)+radii[i+1]*t)
 points.append(Vector(centers[-1]));sizes.append(radii[-1])
 return points,sizes
def tube(name,centers,radii,m,N=20,aspect=1.0,inner=None,caps=True):
 v=[];f=[];uv=[]
 for i,p in enumerate(centers):
  d=(Vector(centers[min(i+1,len(centers)-1)])-Vector(centers[max(0,i-1)])).normalized()
  ref=Vector((0,0,1))
  if abs(ref.dot(d))>.95:ref=Vector((1,0,0))
  u=d.cross(ref).normalized();w=d.cross(u)
  for j in range(N):
   t=2*pi*j/N;r=radii[i]
   v.append(Vector(p)+r*(cos(t)*u+sin(t)*w*aspect))
 for i in range(len(centers)-1):
  for j in range(N):
   a=i*N+j;k=i*N+(j+1)%N;f.append((a,k,k+N,a+N))
   uv.append(((j/N,i/(len(centers)-1)),((j+1)/N,i/(len(centers)-1)),((j+1)/N,(i+1)/(len(centers)-1)),(j/N,(i+1)/(len(centers)-1))))
 if caps:f.extend([tuple(reversed(range(N))),tuple(range((len(centers)-1)*N,len(centers)*N))]);uv.extend([tuple((cos(j*2*pi/N)*.5+.5,sin(j*2*pi/N)*.5+.5) for j in range(N))]*2)
 return mesh(name,v,f,m,uv)
def ellipsoid(name,at,scale,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=b(at));o=bpy.context.object;o.name=name;o.scale=b((scale[0],scale[1],-scale[2]));bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 for p in o.data.polygons:p.use_smooth=True
 return o
def capsule(name,a,c,r,m):
 return tube(name,[a,c],[r,r],m)
def merge(name,objs=None):
 bpy.ops.object.select_all(action='DESELECT')
 if objs is None:objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();o=bpy.context.object;o.name=name
 bpy.context.scene.cursor.location=(0,0,0);bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
 return o
def export(name):
 bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,name),export_format='GLB',export_apply=True,export_yup=True)
def kettle():
 clear()
 enamel=mat('Ivory enamel glaze',(.82,.71,.50),.40,.06)
 teal=mat('Green enamel band',(.12,.29,.24),.38,.06)
 rim=mat('Brushed nickel ferrule',(.44,.39,.29),.39,.75)
 rubber=mat('Bakelite warm graphite',(.083,.070,.050),.55)
 red=mat('Cherry switch',(.23,.012,.018),.32)
 body=[(.0,.004),(.048,.004),(.066,.008),(.076,.018),(.081,.036),(.083,.059),(.081,.085),(.077,.110),(.068,.132),(.059,.143),(.054,.145),(.050,.144),(.050,.136),(.058,.132),(.068,.110),(.074,.085),(.076,.059),(.072,.037),(.062,.026),(.0,.023)]
 lathe('Pressed enamel reservoir',body,enamel)
 lathe('Glazed bottle-green lower skirt',[(.0,.002),(.065,.002),(.078,.012),(.0795,.018),(.0815,.025),(.083,.031),(.084,.036),(.0835,.041),(.0828,.041),(.081,.033)],teal)
 lathe('Brushed base trim',[(.082,.024),(.084,.025),(.085,.028),(.085,.030),(.084,.032),(.0825,.032)],rim)
 lathe('Lid lip',[(.048,.143),(.059,.143),(.061,.146),(.060,.151),(.055,.154),(.0,.154)],teal)
 lathe('Lid turned handle',[(.0,.152),(.012,.152),(.016,.156),(.019,.159),(.015,.165),(.0,.165)],rubber)
 # Sculpted cast spout with open throat: profile runs into a dark interior at tip.
 sp=[(.051,.089,0),(.077,.101,0),(.097,.119,0),(.119,.141,0),(.140,.151,0)]
 tube('Cast pouring spout',sp,[.024,.022,.018,.014,.013],enamel,24,.82,caps=False)
 tube('Dark cavity and lip',[sp[-2],sp[-1],(.141,.152,0)],[.009,.010,.011],rubber,24,.75,caps=False)
 tube('Nickel lip',[sp[-1],(.143,.153,0)],[.0135,.013],rim,24,.82,caps=False)
 # Main handle, ergonomic D-loop, thick upper grip and narrow mounts.
 centers=[(-.069,.110,0),(-.097,.126,0),(-.132,.122,0),(-.160,.105,0),(-.176,.080,0),(-.176,.057,0),(-.161,.038,0),(-.135,.028,0),(-.103,.033,0),(-.069,.041,0)]
 pts,rad=smooth_path(centers,[.011,.012,.013,.014,.014,.014,.013,.012,.011,.010])
 tube('Continuous bakelite grip',pts,rad,rubber,24,.95)
 for y in [.041,.110]:ellipsoid('Handle mount',(-.073,y,0),(.016,.014,.019),rim)
 # Switch at front exactly visible
 ellipsoid('Heater indicator bezel',(-.012,.041,.080),(.018,.009,.006),rubber)
 ellipsoid('Heater lens',(-.012,.041,.085),(.012,.004,.003),red)
 merge('keeper-enamel-kettle');export('keeper-enamel-kettle.glb')
def mug():
 clear()
 gl=mat('Forest celadon vitreous glaze',(.20,.39,.30),.30)
 light=mat('Ivory porcelain interior',(.72,.58,.38),.36)
 un=mat('Unglazed clay foot',(.40,.23,.12),.76)
 band=mat('Hand painted ivory stripe',(.73,.65,.42),.44)
 lathe('Solid turned porcelain outer body',[(.0,.003),(.031,.003),(.037,.006),(.040,.012),(.041,.024),(.044,.045),(.046,.070),(.046,.081),(.045,.085),(.043,.087),(.041,.086)],gl)
 lathe('Inner ivory glaze',[(.041,.086),(.0398,.082),(.039,.068),(.038,.044),(.037,.021),(.034,.017),(.0,.017)],light)
 lathe('Unglazed foot ring',[(.027,.001),(.033,.001),(.036,.004),(.036,.007),(.033,.008),(.029,.006),(.027,.001)],un)
 # Broader handle stays within legacy hand placement and leaves fingers space.
 centers=[(-.041,.069,0),(-.060,.073,0),(-.081,.068,0),(-.095,.055,0),(-.098,.041,0),(-.091,.028,0),(-.076,.021,0),(-.057,.022,0),(-.040,.030,0)]
 pts,rad=smooth_path(centers,[.008,.0085,.0078,.007,.0065,.007,.0078,.0085,.008])
 tube('Porcelain rounded loop handle',pts,rad,gl,24,.86)
 for y in [.069,.030]:ellipsoid('Blended porcelain handle root',(-.043,y,0),(.010,.012,.010),gl)
 for y in [.070,.027]:
  r=.046 if y>.05 else .042
  lathe('Hand brushed band',[(r,y),(r+.00045,y+.002),(r+.00045,y+.004),(r,y+.005)],band)
 merge('keeper-glazed-mug');export('keeper-glazed-mug.glb')
if __name__=='__main__':
 kettle();mug()
