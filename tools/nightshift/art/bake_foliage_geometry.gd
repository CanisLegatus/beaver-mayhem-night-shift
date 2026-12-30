extends RefCounted
## Visual-only art pass; reuses central exposed materials, not bespoke texture sets.
## Detached foliage meshes do not participate in physics or navigation.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
static var foliage_material:ShaderMaterial

static func profile(name:String)->String:
 var s:=name.to_lower()
 if s.contains("asphalt"):return "asphalt"
 if s.contains("utility concrete") or s.contains("stained plinth") or s.contains("compact gravel"):return "concrete"
 if s.contains("teal") or s.contains("slate-blue enamel"):return "teal"
 if s.contains("forest green") or s.contains("service olive"):return "green"
 if s.contains("oxide red powdercoat") or s.contains("oxidized steel"):return "red"
 if s.contains("standing seam zinc"):return "teal"
 return ""

static func apply(root:Node)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null or mesh.has_meta("yard_r12_art"):continue
  for i in mesh.mesh.get_surface_count():
   var original:=mesh.get_active_material(i) as StandardMaterial3D
   if original==null:continue
   var name:=original.resource_name
   var key:=profile(name)
   if key.is_empty():continue
   var material_kind: StringName={"asphalt":&"asphalt","concrete":&"concrete","teal":&"painted_metal","green":&"painted_metal","red":&"rusted_metal"}[key]
   var variant:=2 if key=="teal" else (0 if key=="green" else 1)
   mesh.set_surface_override_material(i,Paint.get_material(material_kind,variant,true))
  mesh.set_meta("yard_r12_art",true)

static func _foliage()->ShaderMaterial:
 if foliage_material==null:
  foliage_material=ShaderMaterial.new()
  foliage_material.shader=preload("res://scripts/nightshift/art/minigames_ui/foliage.gdshader")
 return foliage_material

static func _hide_old_leaves(root:Node)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var n:=String(mesh.name).to_lower()
  if n.ends_with("leaves") or n.ends_with("leaf2") or n.ends_with("leaf3") or n.ends_with("flower") or n.ends_with("yellowflower") or n.begins_with("batched distant desaturated tree"):
   mesh.hide()

# Soft, sculpted leaf clusters, with a folded midrib; no crossed transparent quads.
static func _facet(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,co:Color,flex:float)->void:
 var normal:=(c-a).cross(b-a).normalized()
 if normal.y<0.:normal=-normal
 for point:Vector3 in [a,b,c]:
  st.set_normal(normal);st.set_color(co);st.set_uv(Vector2(0,flex));st.add_vertex(point)

static func _leaf(st:SurfaceTool,root:Vector3,tip:Vector3,width:float,co:Color,flex:float=1.)->void:
 # Curved elliptical leaf, thick rounded silhouette and smooth crown.
 var direction:=tip-root
 var across:=Vector3(-direction.z,0,direction.x).normalized()*width*1.35
 if across.length_squared()<.000001:across=Vector3.RIGHT*width
 var points:Array=[]
 for frac in [0.,.24,.55,.80,1.]:
  var t:=float(frac)
  var center:=root+direction*t+Vector3.UP*sin(t*PI)*width*.9
  var radius:=pow(maxf(0.,sin(t*PI)),.58)
  var crown:=Vector3.UP*width*.36*radius
  points.append([center-across*radius,center+crown,center+across*radius])
 for row in 4:
  for strip in 2:
   var a:Vector3=points[row][strip];var b:Vector3=points[row][strip+1]
   var c:Vector3=points[row+1][strip+1];var d:Vector3=points[row+1][strip]
   var shade:=co.lightened(.035*float(strip)-.07*(1.-float(row)/4.))
   if a.distance_squared_to(b)>.00000001:_facet(st,a,b,c,shade,flex)
   if c.distance_squared_to(d)>.00000001:_facet(st,a,c,d,shade,flex)

# Rounded, connected canopy lobes (smooth ellipsoidal normals), rather
# than many disconnected diamond facets. Triangle budget stays comparable:
# 48 tris/lobe, 8-11 lobes for nearby trees, 5 for distant backdrops.
static func _crown_vertex(st:SurfaceTool,origin:Vector3,radii:Vector3,n:Vector3,tone:Color,offset:float)->void:
 var bend:=1.+.055*sin(4.*atan2(n.z,n.x)+offset)*(1.-absf(n.y))
 var shape:=Vector3(n.x*bend,n.y,n.z*bend)
 st.set_normal((shape/radii).normalized())
 st.set_color(tone.darkened(maxf(0.,-.13*n.y)).lightened(maxf(0.,.09*n.y)))
 st.set_uv(Vector2(0.,.78+.22*n.y))
 st.add_vertex(origin+shape*radii)

static func _crown(st:SurfaceTool,at:Vector3,radii:Vector3,tone:Color,angle:float)->void:
 var rows:Array=[]
 for elevation:float in [-PI/4.,0.,PI/4.]:
  var row:Array[Vector3]=[]
  for k in 8:
   var theta:=angle+float(k)*TAU/8.
   row.append(Vector3(cos(theta)*cos(elevation),sin(elevation),sin(theta)*cos(elevation)))
  rows.append(row)
 for k in 8:
  var j:=(k+1)%8
  for n:Vector3 in [Vector3.DOWN,rows[0][j],rows[0][k],Vector3.UP,rows[2][k],rows[2][j]]:
   _crown_vertex(st,at,radii,n,tone,angle)
  for ring in 2:
   for n:Vector3 in [rows[ring][k],rows[ring][j],rows[ring+1][j],rows[ring][k],rows[ring+1][j],rows[ring+1][k]]:
    _crown_vertex(st,at,radii,n,tone,angle)

static func _tree(st:SurfaceTool,at:Vector3,h:float,rng:RandomNumberGenerator,detail:int)->void:
 var tone:=Color("#386755").lerp(Color("#728d47"),rng.randf_range(.15,.55))
 var yaw:=rng.randf_range(0.,TAU)
 # Central crown carries the visual mass. Neighbour lobes overlap rather
 # than leaving sky gaps; shoulder and top vary naturally by tree seed.
 _crown(st,at+Vector3(0,h*.69,0),Vector3(h*.257,h*.265,h*.231),tone,yaw)
 var lobes:=10 if detail>=40 else (7 if detail>=24 else 4)
 for i in lobes:
  var a:=yaw+TAU*float(i)/float(lobes)
  var top:=i%3==0
  var r:=h*rng.randf_range(.165,.218)
  var layer:=h*(.79 if top else .61)+h*rng.randf_range(-.035,.035)
  var reach:=h*(.12 if top else .19)
  var pivot:=at+Vector3(cos(a)*reach,layer,sin(a)*reach)
  var v:=tone.lerp(Color("#73974f"),rng.randf_range(.0,.27))
  _crown(st,pivot,Vector3(r,r*.85,r*.9),v,a)

static func _shrub(st:SurfaceTool,at:Vector3,w:float,h:float,tile:int,rng:RandomNumberGenerator)->void:
 var yaw:=rng.randf_range(0.,TAU)
 var base:=at+Vector3.UP*.012
 var tone:=Color("#396948").lerp(Color("#789844"),rng.randf())
 for j in 7:
  var a:=yaw+float(j)*2.399
  var radius:=w*(.52 if j<5 else .28)
  _leaf(st,base,base+Vector3(cos(a)*radius,h*(.50 if j<5 else .9),sin(a)*radius),w*.155,tone, .8)
 if tile!=3:return
 # Cluster of warm, cup-shaped flowers, just above the outer rosette.
 for j in 3:
  var a:=yaw+float(j)*2.094
  var center:=base+Vector3(cos(a)*w*.15,h*.91,sin(a)*w*.15)
  _leaf(st,base,center,.008,Color("#597449"),.75)
  var c:=Color("#d66d43") if j%2==0 else Color("#efbb5a")
  for k in 5:
   var t:=a+float(k)*TAU/5.
   _leaf(st,center,center+Vector3(cos(t)*w*.102,h*.075,sin(t)*w*.102),w*.045,c,.9)
  _facet(st,center+Vector3(-.011,.008,0),center+Vector3(.011,.008,0),center+Vector3(0,.019,.011),Color("#eccb70"),.9)

static func _commit(root:Node3D,st:SurfaceTool,label:String,limit:=60.)->void:
 var mesh:=MeshInstance3D.new()
 mesh.name=label+" leaves" # existing walker excludes leaf geometry from collision.
 mesh.mesh=st.commit()
 mesh.material_override=_foliage()
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mesh.visibility_range_end=limit
 mesh.visibility_range_end_margin=4.
 root.add_child(mesh)

static func front(root:Node3D)->void:
 if root.has_meta("ns_front_foliage"):return
 root.set_meta("ns_front_foliage",true)
 apply(root);_hide_old_leaves(root)
 var rng:=RandomNumberGenerator.new();rng.seed=830245
 # Split east/west for coarse spatial culling, preserving one material per
 # side. All geometry lies in the same original exterior metre coordinates.
 for side:int in [-1,1]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for z:float in [-18.1,-14.5,-8.7]:_tree(st,Vector3(side*9.25,0,z),4.3,rng,43)
  for z:float in [-17.2,-25.5]:_tree(st,Vector3(side*15.0,0,z),4.1,rng,24)
  # Thick leafy margin, not random objects in the walking corridor.
  for i in 32:
   var z:=-18.3+float(i)*.36
   var x:=side*(9.48 if z< -15.48 else 8.27)
   _shrub(st,Vector3(x,0,z),rng.randf_range(.75,1.18),rng.randf_range(.56,1.0),1 if i%5!=0 else 3,rng)
   if z> -15.45:
    _shrub(st,Vector3(side*7.82,.02,z),rng.randf_range(.38,.62),rng.randf_range(.21,.45),2,rng)
  # Flowering low plants against the street fence, well clear of the live
  # staff gate aperture and concealed thief side path.
  for i in 13:
   var x:=side*(.35+float(i)*.53)
   if side>0 and x>4.22 and x<6.12:continue
   _shrub(st,Vector3(x,.015,-18.48),rng.randf_range(.48,.74),rng.randf_range(.25,.48),3 if i%4==0 else 2,rng)
  _commit(root,st,"R12 front perimeter "+str(side),40.)

static func rear(props:Node)->void:
 var ext:=props.rear_extensions as Node3D
 if not is_instance_valid(ext) or ext.has_meta("r12_rear_foliage"):return
 for node:Node in [props.court,props.court_detail_model,props.court_backdrop_model,ext]:
  if is_instance_valid(node):apply(node);_hide_old_leaves(node)
 ext.set_meta("r12_rear_foliage",true)
 # Rear extension imports in local coordinate frame offset by court -0.765.
 var rng:=RandomNumberGenerator.new();rng.seed=176449
 # Fill the real court_detail planted bed groups identified in GLTF source.
 # No geometry is added to the bicycle, walk approach, or vehicle lane.
 var beds:=SurfaceTool.new();beds.begin(Mesh.PRIMITIVE_TRIANGLES)
 for group:Vector3 in [Vector3(-6.14,0,.70),Vector3(-6.28,0,4.40),Vector3(-7.20,0,6.03),Vector3(6.65,0,6.08)]:
  for k in 6:
   var angle:=float(k)*2.399
   _shrub(beds,group+Vector3(cos(angle)*.30,.025,sin(angle)*.33),rng.randf_range(.43,.64),rng.randf_range(.27,.42),3 if k%2==0 else 2,rng)
 _commit(props.court_detail_model,beds,"R12 workshop gardens",24.)
 for side:int in [-1,1]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for z:float in [-1.,7.1]:_tree(st,Vector3(side*11.1,0.,z),5.0,rng,42)
  _tree(st,Vector3(side*14.,0.,-4.1),6.1,rng,26)
  # Organized verge outside the van lane and actual door/cabin approach.
  for i in 11:
   var z:=-5.0+float(i)*.65
   _shrub(st,Vector3(side*4.29,.0,z),.42,rng.randf_range(.20,.41),2,rng)
  for i in 11:
   var x:=side*(2.92+float(i)*.43)
   _shrub(st,Vector3(x,.0,6.42),rng.randf_range(.56,.82),rng.randf_range(.44,.82),3 if i%3==0 else 1,rng)
  for i in 8:
   var z:=-2.95+float(i)*.45
   _shrub(st,Vector3(side*2.85,.02,z),.32,rng.randf_range(.18,.30),2,rng)
  _commit(ext,st,"R12 rear planted border "+str(side),35.)
 # Distant court backdrop trees are small but no polygon clumps remain.
 var b:=props.court_backdrop_model as Node3D
 if is_instance_valid(b):
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for x:float in [-10.,-5.,1.,7.,13.,20.]:_tree(st,Vector3(x,0.,22.),4.5,rng,19)
  _commit(b,st,"R12 backdrop canopy",65.)

static func district(root:Node3D)->void:
 if root.has_meta("ns_district_foliage"):return
 root.set_meta("ns_district_foliage",true)
 apply(root);_hide_old_leaves(root)
 var rng:=RandomNumberGenerator.new();rng.seed=1860
 for side:int in [-1,1]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for z:float in [-22.,-7.,8.,23.,37.]:_tree(st,Vector3(side*29.7,0.,z),5.2,rng,16)
  for x:float in [19.,35.]:_tree(st,Vector3(side*x,0.,-24.5),4.4,rng,16)
  if side<0:
   for x:float in [-24.,-10.,4.,17.,29.]:_tree(st,Vector3(x,0.,27.7),4.9,rng,16)
  _commit(root,st,"R12 district canopy "+str(side),76.)
