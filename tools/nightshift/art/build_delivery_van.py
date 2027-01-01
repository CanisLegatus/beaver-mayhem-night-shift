"""Build the actual articulated compact courier vehicle for Night Shift.
python tools/nightshift/art/delivery_van_print.py ROOT SOURCE_TEXTURE_DIR
blender -b -t 2 -P tools/nightshift/art/build_delivery_van.py -- ROOT SOURCE_TEXTURE_DIR OUTPUT_GLTF
Coordinates are authored in game metres (X forward/Y up/Z cross-car).
"""
import bpy,math,sys
from pathlib import Path
from mathutils import Vector
argv=sys.argv[sys.argv.index('--')+1:];root=Path(argv[0]);work=Path(argv[1]);output=Path(argv[2])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
src=root/'assets/nightshift/art/materials'
def v(p):return (p[0],-p[2],p[1])
def size(p):return (p[0],p[2],p[1])
def material(name,color,rough=.65,metal=0.,tex=None,kind=None):
    m=bpy.data.materials.new(name);m.use_nodes=True
    nd=m.node_tree.nodes;lk=m.node_tree.links;bs=nd.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
    if tex:
        t=nd.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(tex),check_existing=True)
        lk.new(t.outputs['Color'],bs.inputs['Base Color'])
    if kind:
        norm=nd.new('ShaderNodeTexImage');norm.image=bpy.data.images.load(str(src/(kind+'_normal.png')),check_existing=True);norm.image.colorspace_settings.name='Non-Color'
        n=nd.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.21 if kind=='painted_metal' else .17;lk.new(norm.outputs['Color'],n.inputs['Color']);lk.new(n.outputs['Normal'],bs.inputs['Normal'])
    return m
ochre=material('Ochre hand-painted coach enamel',(.64,.32,.11),.49,.18,work/'ochre.png','painted_metal')
ivory=material('Cream coach enamel',(.81,.68,.42),.59,.12,work/'ivory.png','painted_metal')
teal=material('Weathered dark teal coach enamel',(.11,.29,.30),.51,.19,work/'teal.png','painted_metal')
rubber=material('Warm graphite moulded rubber',(.055,.067,.071),.88,0,src/'rubber_color.png','rubber')
steel=material('Brushed satin silver steel',(.57,.60,.59),.34,.73,None,'steel')
black=material('Dark inset material',(.055,.074,.076),.71,.12)
glass=material('Blue-green smoked glass',(.055,.16,.185),.22,.21)
lens=material('Ivory convex headlight glass',(.92,.78,.43),.24,.05)
red=material('Oxide red pressed tail lens',(.57,.052,.025),.30,.08)
orange=material('Amber signal glass',(.91,.34,.047),.38,.05)
seat=material('Brown woven interior upholstery',(.18,.085,.044),.91)
printmat=material('Original UV printed delivery fleet panel',(1,1,1),.6,.04,work/'delivery_print.png')
platemat=material('Original UV printed registration',(1,1,1),.66,.08,work/'delivery_plate.png')
def empty(name,p=(0,0,0),parent=None):
    n=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(n);n.location=v(p)
    if parent:n.parent=parent
    return n
rootobj=empty('ServiceVan')
groups={}
def hold(obj,parent):
    obj.parent=parent; obj.matrix_parent_inverse=parent.matrix_world.inverted()
    groups.setdefault(parent.name,[]).append(obj)
    return obj
def stylize(obj,mat,bevel=0,segments=2,uv=False):
    obj.data.materials.append(mat)
    if bevel:
        md=obj.modifiers.new('Physical edge bevel','BEVEL');md.width=bevel;md.segments=segments
        bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=md.name)
    for poly in obj.data.polygons:poly.use_smooth=True
    md=obj.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL');md.keep_sharp=True;md.weight=60
    bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=md.name)
    return obj
def box(name,p,dim,mat,b=.02,parent=rootobj,rot=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=v(p));o=bpy.context.object;o.name=name;o.dimensions=size(dim)
    o.rotation_euler[2]=rot
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return hold(stylize(o,mat,b),parent)
def cyl(name,p,r,depth,mat,axis='z',parent=rootobj,verts=24,bevel=.004):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=depth,location=v(p))
    o=bpy.context.object;o.name=name
    if axis=='x':o.rotation_euler[1]=math.pi/2
    elif axis=='z':o.rotation_euler[0]=math.pi/2
    return hold(stylize(o,mat,bevel),parent)
def ball(name,p,sc,mat,parent=rootobj):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,location=v(p));o=bpy.context.object;o.name=name;o.scale=size(sc)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return hold(stylize(o,mat),parent)
def link(name,p,q,r,mat,parent=rootobj):
    a=Vector(v(p));b=Vector(v(q));d=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=r,depth=d.length,location=(a+b)*.5)
    o=bpy.context.object;o.name=name;o.rotation_euler=d.to_track_quat('Z','Y').to_euler()
    return hold(stylize(o,mat,.001),parent)
def quad(name,points,material,parent=rootobj,thick=.018):
    verts=[v(p) for p in points];me=bpy.data.meshes.new(name);me.from_pydata(verts,[],[(0,1,2,3)]);me.update()
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
    # A true solid pane with a beveled rim, not a projected billboard.
    sol=o.modifiers.new('Glass thickness','SOLIDIFY');sol.thickness=thick
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.modifier_apply(modifier=sol.name)
    stylize(o,material,.005);return hold(o,parent)
def panel(name,center,w,h,axis,side,mat,parent=rootobj):
    # rounded metal sheet with front face UVs over its actual geometry
    x,y,z=center;rad=min(.035,h*.13,w*.08)
    pts=[]
    for cx,cy,a in [(w/2-rad,h/2-rad,0),(-w/2+rad,h/2-rad,90),(-w/2+rad,-h/2+rad,180),(w/2-rad,-h/2+rad,270)]:
        for i in range(5):ang=math.radians(a+i*90/4);pts.append((cx+rad*math.cos(ang),cy+rad*math.sin(ang)))
    n=len(pts)
    def mp(u,vv,d):
        return v((x+u,y+vv,z+side*d)) if axis=='z' else v((x+side*d,y+vv,z+u))
    verts=[mp(a,b,.006) for a,b in pts]+[mp(a,b,-.012) for a,b in pts]
    faces=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
    me.materials.append(mat);me.materials.append(ivory)
    for i,pol in enumerate(me.polygons):pol.material_index=0 if i==0 else 1
    uv=me.uv_layers.new(name='UVMap')
    for poly in me.polygons:
        for li in poly.loop_indices:
            u0,v0=pts[me.loops[li].vertex_index%n]
            u=(u0/w+.5) if (axis=='z' and side==1) or (axis=='x' and side==-1) else (.5-u0/w)
            uv.data[li].uv=(u,v0/h+.5)
    # orient normals robustly after mirrored side construction
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
    return hold(o,parent)
# rounded lower pressing, wheel wells are actual cutouts
body=box('Pressed lower body',(.02,.655,0),(3.48,.72,1.46),ochre,.105)
for x in [-1.04,1.02]:
    bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.407,depth=2.1,location=v((x,.34,0)));cut=bpy.context.object;cut.rotation_euler[0]=math.pi/2
    bpy.context.view_layer.objects.active=body;md=body.modifiers.new('Real wheel well','BOOLEAN');md.operation='DIFFERENCE';md.object=cut
    bpy.ops.object.modifier_apply(modifier=md.name);bpy.data.objects.remove(cut,do_unlink=True)
# lower rails and short chunky coach
box('Chassis',(.01,.39,0),(2.05,.17,1.06),black,.04)
box('Rear load shell',(-.87,1.30,0),(1.72,1.12,1.405),ochre,.12)
box('Cream roof',(-.88,1.866,0),(1.72,.19,1.37),ivory,.086)
for xx in [-1.42,-.98,-.53]:box('Slim roof pressing',(xx,1.967,0),(.09,.028,1.16),ivory,.012)
# stout cab: physical pillars and roof, open driver door reveals seat, no solid opaque cab box
box('Cab roof',(.65,1.76,0),(1.39,.20,1.385),ivory,.088)
box('Bulkhead',(-.015,1.33,0),(.14,.72,1.37),teal,.035)
box('Cab nose',(1.37,1.00,0),(.71,.31,1.40),ochre,.10)
box('Dashboard',(1.04,1.06,0),(.27,.18,1.27),black,.042)
for sz in [-1,1]:
    link('A-pillar',(1.40,1.10,sz*.64),(1.10,1.69,sz*.64),.061,ivory)
    link('B-pillar',(.12,1.05,sz*.65),(.12,1.70,sz*.65),.058,ochre)
    link('Window sill',(.12,1.03,sz*.70),(1.38,1.03,sz*.70),.046,ochre)
    quad('Front quarter pane',[(.67,1.10,sz*.69),(1.32,1.10,sz*.65),(1.08,1.65,sz*.65),(.67,1.65,sz*.69)],glass)
    box('Interior seat cushion',(.43,1.0,sz*.33),(.47,.13,.47),seat,.055)
    box('Interior seat back',(.23,1.28,sz*.33),(.12,.49,.49),seat,.058)
    # Cargo livery is the physical stamped and printed side sheet.
    panel('Cargo printed livery panel',(-.89,1.34,sz*.701),1.45,.54,'z',sz,printmat)
    box('Cargo lower side pressing',(-.89,.94,sz*.711),(1.53,.105,.032),teal,.016)
    box('Cargo upward rail',(-1.61,1.31,sz*.704),(.057,.78,.026),ivory,.015)
    box('Rocker brightwork',(-.05,.57,sz*.734),(3.03,.075,.04),black,.021)
    for xx in [-1.04,1.02]:
        # thick segmented arch trim at wheel well, one genuine rail around each rim
        # Continuous tubular wheel arch: no overlapping individual cylinders.
        verts=[];faces=[];segments=12;sides=7
        for i in range(segments+1):
            a=math.pi*i/segments
            for j in range(sides):
                b=2*math.pi*j/sides
                verts.append(v((xx+(.415+.030*math.cos(b))*math.cos(a),.34+(.415+.030*math.cos(b))*math.sin(a),sz*.745+.030*math.sin(b))))
        for i in range(segments):
            for j in range(sides):faces.append((i*sides+j,i*sides+(j+1)%sides,(i+1)*sides+(j+1)%sides,(i+1)*sides+j))
        faces.extend([tuple(range(sides-1,-1,-1)),tuple(segments*sides+j for j in range(sides))])
        me=bpy.data.meshes.new('Continuous wheel arch');me.from_pydata(verts,[],faces);me.update()
        arc=bpy.data.objects.new('Wheel arch trim',me);bpy.context.collection.objects.link(arc)
        hold(stylize(arc,rubber),rootobj)
    # preserved driver pivot on +Z; passenger door fixed
    door=empty('DriverDoor',(.64,.99,.75),rootobj) if sz==1 else rootobj
    bpy.context.view_layer.update()
    box('Door outer pressing',(.34,.925,sz*.737),(.60,.44,.036),ochre,.04,door)
    quad('Side glass',[(.06,1.11,sz*.728),(.64,1.11,sz*.728),(.64,1.64,sz*.687),(.06,1.64,sz*.687)],glass,door)
    for a,b in [((.06,1.11),(.06,1.64)),((.64,1.11),(.64,1.64)),((.06,1.64),(.64,1.64))]:
        link('Door frame',(a[0],a[1],sz*.714),(b[0],b[1],sz*.714),.027,ivory,door)
    box('Door pull',(.20,1.00,sz*.774),(.17,.043,.045),steel,.015,door)
    # protective mirror housing, stays attached to movable door
    link('Mirror arm',(.64,1.22,sz*.72),(.72,1.28,sz*.86),.026,black,door)
    box('Rounded mirror shell',(.73,1.29,sz*.879),(.11,.16,.095),black,.039,door)
    box('Mirror insert',(.681,1.29,sz*.879),(.012,.112,.064),steel,.006,door)
# windshield and border
quad('Sloped windshield',[(1.43,1.11,-.61),(1.43,1.11,.61),(1.10,1.64,.61),(1.10,1.64,-.61)],glass)
for z in [-.61,0,.61]:link('Windshield seal',(1.455,1.11,z),(1.11,1.65,z),.026,black)
link('Lower windshield seal',(1.45,1.10,-.62),(1.45,1.10,.62),.031,black)
link('Upper windshield seal',(1.12,1.65,-.62),(1.12,1.65,.62),.031,black)
for sz in [-1,1]:
    link('Wiper arm',(1.43,1.15,sz*.21),(1.29,1.38,sz*.40),.012,black)
    link('Wiper blade',(1.32,1.33,sz*.22),(1.24,1.45,sz*.47),.016,black)
# smile-like grille and expressive headlamps, same lamp positions as runtime
box('Round muzzle grille',(1.77,.76,0),(.082,.27,.54),black,.062)
for yy in [.675,.735,.795,.855]:box('Grille chrome slat',(1.822,yy,0),(.031,.025,.44),steel,.009)
for zz in [-.48,.48]:
    cyl('Chunky headlight surround',(1.755,.77,zz),.200,.078,teal,'x',verts=32,bevel=.018)
    cyl('Chrome lens rim',(1.810,.77,zz),.176,.040,steel,'x',verts=32,bevel=.012)
    ball('Convex headlight',(1.835,.77,zz),(.029,.151,.151),lens)
    cyl('Amber front signal',(1.793,.49,zz),.075,.055,orange,'x',verts=20)
    box('Tail lamp housing',(-1.747,.78,zz),(.068,.27,.16),black,.035)
    box('Tail red jewel',(-1.792,.82,zz),(.038,.145,.116),red,.022)
    box('Tail amber jewel',(-1.793,.683,zz),(.036,.073,.116),orange,.015)
box('Grinning front bumper',(1.76,.39,0),(.22,.15,1.47),ivory,.065)
box('Rear bumper',(-1.75,.39,0),(.20,.15,1.48),black,.053)
panel('Rear UV registration',(-1.859,.59,0),.43,.10,'x',-1,platemat)
panel('Front UV registration',(1.876,.55,0),.43,.10,'x',1,platemat)
# Physically separate rear cargo doors, half hinges and handles
for s in [-1,1]:
    box('Rear pressed door',(-1.729,1.35,s*.34),(.045,.84,.64),ivory,.042)
    box('Rear cargo inset',(-1.758,1.36,s*.34),(.035,.65,.49),teal,.026)
    for yy in [1.01,1.68]:box('Rear door hinge',(-1.795,yy,s*.615),(.045,.09,.13),steel,.013)
    box('Cargo door latch',(-1.791,1.20,s*.10),(.045,.08,.08),steel,.012)
# overhead rounded badge like a little delivery hat
box('Roof parcel sign',(.61,1.925,0),(.42,.17,.97),teal,.061)
panel('Roof livery label',(.837,1.925,0),.79,.125,'x',1,printmat)
# wheel pivots remain exact, each rolling group one mesh per material.
for x in [-1.04,1.02]:
    for s in [-1,1]:
        pivot=empty('Wheel_%s_%s'%(x,s),(x,.34,s*.73),rootobj);bpy.context.view_layer.update()
        bpy.ops.mesh.primitive_torus_add(major_segments=28,minor_segments=10,location=v((x,.34,s*.73)),major_radius=.247,minor_radius=.084)
        o=bpy.context.object;o.rotation_euler[0]=math.pi/2;o.name='Moulded tire';hold(stylize(o,rubber),pivot)
        cyl('Pressed wheel rim',(x,.34,s*.755),.208,.095,steel,parent=pivot,verts=24,bevel=.011)
        cyl('Color hub dish',(x,.34,s*.815),.151,.035,ivory,parent=pivot,verts=24,bevel=.009)
        cyl('Hub dome',(x,.34,s*.844),.076,.034,teal,parent=pivot,verts=20,bevel=.008)
        for i in range(5):
            a=2*math.pi*i/5;cyl('Hex wheel nuts',(x+.107*math.cos(a),.34+.107*math.sin(a),s*.844),.019,.025,steel,parent=pivot,verts=6,bevel=.002)
# Join each rigid group once; exporter retains separate PBR material
# surfaces, but no redundant draw surfaces for the same material on the
# stationary coach or articulated door/wheel. Printed sheets use UVMap too.
for gn,objs in groups.items():
    if len(objs)<2:continue
    for o in objs:
        if o.data.uv_layers:
            o.data.uv_layers.active.name='UVMap'
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.join();objs[0].name='Rigid '+gn+' surfaces'
# select all under the root hierarchy
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',export_apply=True,export_yup=True,export_materials='EXPORT',export_animations=False)
print('Delivery van authored',output)
