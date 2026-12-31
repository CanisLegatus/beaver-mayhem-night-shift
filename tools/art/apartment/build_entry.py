# Blender -b -t 2 -P tools/art/apartment/build_entry.py
# Night Shift, physical wardrobe kit. Coordinates in Godot metres.
import bpy, math, sys
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
# Shared build functions used by guard assets; import definitions only.
src=Path('tools/art/fixtures/build_fixtures.py').read_text()
exec(src[:src.index('# Guard-specific mechanical timeclock')].replace('mod.segments=3','mod.segments=2').replace('d.bevel_resolution=res','d.bevel_resolution=min(res,1)'))
OUT=Path.cwd()/'assets/nightshift/apartment/entry'
OUT.mkdir(exist_ok=True)

# Bake geometric ambient occlusion to vertex colors after modifiers. The short
# hemisphere rays respond to actual seams, buttons and neighboring cloth;
# material colors are not changed by fake global directional illumination.
from mathutils.bvhtree import BVHTree
def export(name):
 objects=[o for o in bpy.context.scene.objects if o.type in ('MESH','CURVE')]
 for o in objects:
  bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
  if o.type=='CURVE':bpy.ops.object.convert(target='MESH');o=bpy.context.object
  for mod in list(o.modifiers):
   try:bpy.ops.object.modifier_apply(modifier=mod.name)
   except RuntimeError:pass
  bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
 bpy.ops.object.select_all(action='SELECT');bpy.context.view_layer.objects.active=next(o for o in bpy.context.scene.objects if o.type=='MESH')
 bpy.ops.object.join();o=bpy.context.object;o.name=name
 me=o.data;me.update()
 bvh=BVHTree.FromPolygons([v.co for v in me.vertices],[tuple(p.vertices) for p in me.polygons],all_triangles=False)
 col=me.color_attributes.new(name='BakedContactAO',type='BYTE_COLOR',domain='POINT')
 for v in me.vertices:
  n=v.normal.normalized()
  t=n.cross(Vector((0,0,1)))
  if t.length<.05:t=n.cross(Vector((0,1,0)))
  t.normalize();b=n.cross(t)
  hit=0.
  for i in range(8):
   a=2*pi*(i+.33)/8
   d=(n*.62+t*(.785*cos(a))+b*(.785*sin(a))).normalized()
   _,_,_,dist=bvh.ray_cast(v.co+n*.0012,d,.044)
   if dist is not None:hit+=max(0.,1-dist/.044)
  # AO only around actual nearby geometry. Hand-painted broad weave/leather
  # modulation is kept very subtle and deterministic.
  c=.97-.43*hit/8
  if name=='entry-clothing-r1':c*=.985+.015*sin(v.co.z*21+v.co.y*17)
  col.data[v.index].color=(c,c,c,1)
 me.color_attributes.active_color=col
 bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_apply=True,export_yup=True,export_vertex_color='ACTIVE')
 print('ENTRY_EXPORT',name,len(me.polygons),len(me.materials))
def srgb(h):
 return tuple(((v+.055)/1.055)**2.4 if v>.04045 else v/12.92 for v in [int(h[i:i+2],16)/255 for i in [0,2,4]])
def M(name,h,r=.72,m=0,f=None):
 material=mat(name,srgb(h),r,m,f)
 if f:
  p=material.node_tree.nodes.get('Principled BSDF')
  img=material.node_tree.nodes.new('ShaderNodeTexImage');img.image=bpy.data.images.load(str(MAP/(f+'_orm.png')),check_existing=True);img.image.colorspace_settings.name='Non-Color';img.image.scale(96,96);img.image.pack()
  sep=material.node_tree.nodes.new('ShaderNodeSeparateColor')
  material.node_tree.links.new(img.outputs['Color'],sep.inputs['Color'])
  # Shared painted roughness variation, mix with authored mean for this object.
  material.node_tree.links.new(sep.outputs['Green'],p.inputs['Roughness'])
 return material
def mesh(name,verts,faces,m,smooth=True,uv=None):
 me=bpy.data.meshes.new(name);me.from_pydata([gp(p) for p in verts],[],faces);me.update()
 o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);assign(o,m)
 if uv:
  u=me.uv_layers.new(name='UVMap')
  for l in me.loops:u.data[l.index].uv=uv[l.vertex_index]
 for p in me.polygons:p.use_smooth=smooth
 return o
def loft(name,rings,m,n=28,fold=.0,cap=True):
 # Each ring: (center X,Y,Z, radius front/back, radius across Z)
 v=[];uv=[]
 for j,(x,y,z,rx,rz) in enumerate(rings):
  for i in range(n):
   a=2*pi*i/n;w=1+fold*(.75*cos(5*a+j*.36)+.25*sin(8*a-j*.27))
   v.append((x+rx*cos(a)*w,y+.006*sin(4*a)*fold*5,z+rz*sin(a)*w))
   uv.append((i/n,j/(len(rings)-1)))
 f=[]
 for j in range(len(rings)-1):
  for i in range(n):
   a=j*n+i;b=j*n+(i+1)%n;f.append((a,a+n,b+n,b))
 if cap:f.extend([tuple(range(n)),tuple((len(rings)-1)*n+i for i in range(n-1,-1,-1))])
 o=mesh(name,v,f,m,True,uv)
 return o
def surf(name,v,m,thick=.008):
 # fabric lapel panels follow curved surface with softly turned hem
 o=mesh(name,v,[tuple(range(len(v)))],m,False)
 mod=o.modifiers.new('Stitched thickness','SOLIDIFY');mod.thickness=thick
 bevel(o,.003);return o
def hoop(name,center,rad,tube_r,m,axis='x',steps=22):
 x,y,z=center
 ps=[]
 for i in range(steps+1):
  a=i*2*pi/steps
  ps.append((x, y+rad*cos(a),z+rad*sin(a)) if axis=='x' else (x+rad*cos(a),y,z+rad*sin(a)))
 return tube(name,ps,tube_r,m,1)
reset()
wool=M('Olive tailored gabardine','697965',.93,0,'fabric');dark=M('Welt and lining','46554a',.91,0,'fabric')
thread=M('Tonally lifted sewn thread','82917b',.94);button=M('Horn and brown bakelite','715840',.46,.08)
scarf=M('Terracotta wool scarf','a46c48',.98,0,'fabric');scarfstripe=M('Muted oat stripe','bfa16c',.97)
brass=M('Aged brass','b38a4f',.42,.72,'brass')
# coat torso, shoulders are gathered under real hanger neck; no flat tube
cx=-1.674;cz=4.77
rings=[(cx,.79,cz,.125,.239),(cx,.81,cz,.132,.247),(cx+.005,.88,cz,.139,.243),(cx+.005,1.05,cz,.128,.225),(cx-.006,1.28,cz-.01,.114,.202),(cx-.009,1.47,cz-.012,.121,.241),(cx-.006,1.59,cz-.01,.127,.258),(cx-.016,1.67,cz-.008,.100,.238),(cx-.030,1.72,cz-.004,.071,.165),(cx-.041,1.755,cz,.062,.105)]
loft('Cut coat with draped folds',rings,wool,36,.09)
# neck opening with dark lining and hanger bar
loft('Standing collar lining',[(cx-.041,1.745,cz,.058,.099),(cx-.041,1.785,cz,.054,.090),(cx-.041,1.79,cz,.038,.070)],dark,32,.02)
tube('Bent hanger shoulders',[(cx-.062,1.75,cz-.119),(cx-.06,1.785,cz),(cx-.062,1.75,cz+.119)],.014,button,2)
tube('Hanger hook',[(cx-.044,1.79,cz),(cx-.044,1.84,cz),(cx-.047,1.86,cz+.022),(cx-.047,1.842,cz+.045)],.008,brass,2)
for s in [-1,1]:
 # anatomically tapered hanging sleeve with bend at elbow and separate cuffs
 z=cz+s*.23
 rr=[(cx+.013,1.030,z+s*.071,.055,.066),(cx+.015,1.055,z+s*.077,.060,.071),(cx+.022,1.15,z+s*.084,.071,.080),(cx+.018,1.30,z+s*.063,.086,.093),(cx-.004,1.44,z+s*.031,.096,.100),(cx-.012,1.56,z,.108,.103),(cx-.022,1.62,z-s*.026,.083,.086)]
 loft('Tapered curved sleeve',rr,wool,24,.07)
 loft('Folded cuff',[(cx+.012,.974,z+s*.068,.063,.074),(cx+.014,.988,z+s*.069,.067,.078),(cx+.016,1.039,z+s*.075,.069,.081),(cx+.016,1.047,z+s*.076,.066,.079)],dark,24,.015)
 tube('Sleeve cuff stitch',[(cx+.071,1.001,z+s*.015),(cx+.083,1.001,z+s*.069),(cx+.073,1.001,z+s*.12)],.0018,thread,1)
 # lapel sculpted polygon not a vertical box
 surf('Folded notch lapel',[(cx+.049,1.747,cz+s*.052),(cx+.099,1.658,cz+s*.159),(cx+.12,1.598,cz+s*.115),(cx+.116,1.573,cz+s*.151),(cx+.128,1.447,cz+s*.037),(cx+.13,1.59,cz+s*.052)],dark,.010)
 tube('Lapel bound edge',[(cx+.051,1.745,cz+s*.052),(cx+.100,1.658,cz+s*.159),(cx+.122,1.598,cz+s*.115),(cx+.118,1.573,cz+s*.151),(cx+.130,1.447,cz+s*.037)],.0026,thread,1)
 # angled welt pocket with lip
 q=[(cx+.115,1.239,cz+s*.074),(cx+.108,1.195,cz+s*.172)]
 tube('Pocket dark relief',q,.010,dark,2);tube('Pocket bound edge',[(a+.008,b+.006,c) for a,b,c in q],.004,wool,1)
# bound centre closure follows torso front, no floating blocks
tube('Overlapping button placket',[(cx+.120,1.46,cz+.012),(cx+.111,1.28,cz+.012),(cx+.138,1.05,cz+.012),(cx+.152,.84,cz+.012)],.010,dark,2)
for y,x in [(1.43,cx+.125),(1.32,cx+.116),(1.21,cx+.120),(1.10,cx+.136),(0.99,cx+.149)]:
 cylinder('Horn button',(x+.007,y,cz+.035),.014,.007,button,'x',18)
 for z in [cz+.031,cz+.039]:
  cylinder('Button hole',(x+.011,y,z),.0025,.001,dark,'x',10)
# scarf with shaped ribbon folds; full fabric surface, not two blocks
def ribbon(name,cs,widths):
 srcpts=[Vector(q) for q in cs];smooth=[];ww=[]
 for k in range(len(srcpts)-1):
  a=srcpts[max(0,k-1)];b=srcpts[k];c=srcpts[k+1];d=srcpts[min(len(srcpts)-1,k+2)]
  for i in range(5):
   t=i/5
   smooth.append(tuple(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)))
   ww.append(widths[k]*(1-t)+widths[k+1]*t)
 smooth.append(cs[-1]);ww.append(widths[-1]);cs=smooth;widths=ww
 n=12;v=[];uv=[]
 for j,(x,y,z) in enumerate(cs):
  for k in range(n):
   t=2*k/(n-1)-1
   v.append((x+.014*cos(t*2*pi+j*.08),y+.008*sin(t*pi),z+t*widths[j]/2));uv.append((k/(n-1),j/(len(cs)-1)))
 f=[(j*n+i,j*n+i+1,(j+1)*n+i+1,(j+1)*n+i) for j in range(len(cs)-1) for i in range(n-1)]
 o=mesh(name,v,f,scarf,True,uv);mod=o.modifiers.new('Wool ribbon thickness','SOLIDIFY');mod.thickness=.008
 for offs in [-.037,.035]:
  tube('Woven stripe',[(x+.016,y,z+offs) for x,y,z in cs],.0028,scarfstripe,1)
 x,y,z=cs[-1]
 for k in range(11):
  zz=z-.05+k*.01
  tube('Loose scarf fringe',[(x,y,zz),(x+.006*sin(k),y-.03-.008*cos(k),zz+.004*sin(k))],.0023,scarfstripe,1)
ribbon('Long draped scarf',[(-1.69,1.81,5.23),(-1.61,1.78,5.23),(-1.60,1.66,5.26),(-1.61,1.5,5.29),(-1.59,1.30,5.27)],[.12,.13,.14,.12,.105])
ribbon('Folded scarf tail',[(-1.67,1.82,5.24),(-1.56,1.79,5.25),(-1.56,1.66,5.32),(-1.57,1.48,5.35)],[.12,.11,.13,.10])
# flat cap with genuinely sewn panel top and structured brim, on shelf
# shelf top is 2.1355
loft('Wool flat cap',[(-1.73,2.139,4.45,.102,.127),(-1.72,2.162,4.45,.120,.137),(-1.74,2.205,4.45,.109,.114),(-1.77,2.23,4.45,.066,.059),(-1.77,2.235,4.45,.025,.025)],dark,32,.03)
surf('Swept cap visor',[(-1.72,2.155,4.34),(-1.60,2.146,4.34),(-1.56,2.14,4.40),(-1.55,2.14,4.49),(-1.59,2.143,4.55),(-1.71,2.157,4.56)],wool,.008)
for s in [-1.,1.]:tube('Cap panel stitch',[(-1.76,2.228,4.45),(-1.74,2.215,4.45+s*.057),(-1.72,2.176,4.45+s*.109)],.002,thread,1)
export('entry-clothing-r1')
# Shoes built on the lower shelf, with distinct outsole and tapered toe/quarters.
reset()
leather=M('Chestnut worn leather','795641',.55,.04,'leather');toe=M('Polished toe cap','8c654d',.43,.04,'leather');sole=M('Dark vulcanised rubber','39312b',.86,0,'rubber');inner=M('Inside leather lining','4d372b',.8);lace=M('Cream flax lace','c3b69a',.8);metal=M('Eyelet iron','776b57',.42,.65)
# lower shelf top: .36-.235+.055/2 = .1525
for i in range(2):
 x=-1.51+.009*i;z=4.52+i*.185
 # perimeter lofts, human shoe is elongated in x; stacked rings vary front and rear
 loft('Moulded rubber sole',[(x,.157,z,.158,.084),(x,.166,z,.162,.083),(x,.181,z,.160,.081),(x,.186,z,.153,.079)],sole,28,.018)
 loft('Leather oxford body',[(x,.183,z,.150,.078),(x+.001,.194,z,.147,.076),(x-.016,.232,z,.130,.071),(x-.044,.267,z,.100,.065),(x-.069,.291,z,.065,.060)],leather,28,.025)
 loft('Raised quarter around shoe opening',[(x-.068,.267,z,.071,.060),(x-.075,.292,z,.065,.063),(x-.073,.306,z,.051,.048),(x-.073,.300,z,.038,.037)],leather,24,.01,False)
 loft('Deep shoe interior',[(x-.074,.270,z,.036,.034),(x-.074,.295,z,.039,.037)],inner,28,0)
 # shaped toe cap in low ellipse, seam follows leather rather than decorative stripes
 loft('Toe cap stitched panel',[(x+.065,.187,z,.086,.075),(x+.067,.202,z,.087,.073),(x+.058,.227,z,.075,.061),(x+.050,.239,z,.046,.039)],toe,32,.01)
 tube('Toe welt seam',[(x+.012,.229,z-.057),(x+.008,.239,z-.030),(x+.005,.243,z),(x+.009,.239,z+.030),(x+.012,.229,z+.057)],.0024,inner,1)
 # eyelets and crossing laces follow slope of vamp
 for j in range(4):
  xx=x-.035+j*.019;yy=.272-j*.007
  for s in [-1,1]:cylinder('Metal shoe eyelet',(xx,yy,z+s*.028),.0055,.003,metal,'y',12)
  if j<3:
   tube('Lace crossing',[(xx,yy+.003,z-.028),(xx+.009,yy+.003,z),(xx+.019,yy-.004,z+.028)],.0025,lace,1)
   tube('Lace crossing',[(xx,yy+.004,z+.028),(xx+.010,yy+.007,z),(xx+.019,yy-.004,z-.028)],.0025,lace,1)
 tube('Bow loops',[(x-.035,.277,z),(x-.049,.283,z-.026),(x-.061,.277,z-.016),(x-.035,.277,z),(x-.056,.284,z+.027),(x-.067,.280,z+.018),(x-.035,.277,z)],.0026,lace,1)
 # welt around side, old shoe sole heel
 hoop('Top opening leather piping',(x-.073,.301,z),.039,.0026,inner,'y',28)
 box('Separate heel block',(x-.095,.165,z),(.095,.021,.129),sole,.007)
export('entry-shoes-r1')
# Hallway hardware: old Soviet keys, escutcheons and fixed plates.
reset()
brass=M('Aged yellow brass','b99256',.46,.72,'brass');steel=M('Nickel steel','9e9989',.43,.72,'steel');dark=M('Oxide and keyway','4a4034',.66,.25);wood=M('Varnished walnut','77503b',.47,.05,'lacquered_wood')
# Key board original envelope, actual round plate and cup hook with ring and teeth
for z in [2.96,3.17,3.38]:
 cyl=(-.000,1.52,z)
 cylinder('Screw rosette',cyl,.027,.014,brass,'x',20)
 cylinder('Slotted screw',(0.010,1.52,z),.006,.003,steel,'x',16)
 box('Screw slot',(0.012,1.52,z),(.001,.002,.009),dark,0)
 tube('Curved brass hook',[(.004,1.52,z),(.035,1.52,z),(.074,1.509,z),(.090,1.52,z),(.095,1.544,z)],.011,brass,2)
for z in [2.96,3.38]:
 # ring in y/z plane hangs from hook
 hoop('Split keyring',(.081,1.475,z),.030,.0035,steel,'x')
 for j in range(2):
  zz=z+(j-.5)*.045;xx=.079+j*.012;yy=1.437-j*.015
  hoop('Oval punched key bow',(xx,yy,zz),.025,.006,brass,'x',24)
  box('Key neck',(xx,yy-.035,zz),(.006,.030,.018),brass,.002)
  box('Cut key blade',(xx,yy-.074,zz),(.006,.068,.017),brass,.001)
  for dy,w in [(-.047,.023),(-.063,.028),(-.085,.024),(-.100,.034)]:box('Key bitting',(xx,yy+dy,zz+w*.22),(.006,.012,w),brass,.001)
  box('Machined blade channel',(xx+.004,yy-.072,zz),(.001,.055,.005),dark,.001)
# drawer handle pairs, cast metal bases and curved bail in plane toward viewer
for z in [4.49,5.05]:
 for zz in [z-.09,z+.09]:
  box('Drawer pull escutcheon',(-1.323,.555,zz),(.009,.051,.035),brass,.005)
  cylinder('Drawer fixing screw',(-1.317,.568,zz),.005,.003,steel,'x',14)
 ps=[(-1.319+.037*sin(i*pi/20),.555,z-.09*cos(i*pi/20)) for i in range(21)]
 tube('Rising drawer handle',ps,.009,brass,2)
export('entry-metal-r1')
