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
  st.set_normal(normal);st.set_color(co);st.set_uv(Vector2(3.,flex));st.add_vertex(point)

static func _leaf(st:SurfaceTool,root:Vector3,tip:Vector3,width:float,co:Color,flex:float=1.,detail:=false,petal:=false)->void:
 # Swept convex blade. Broad close leaves get a smooth tapered outline and
 # 5-point arched section instead of a folded triangular sheet. Distant
 # plants retain a cheap 3-point section and 12/16 triangles.
 var direction:=tip-root
 var planar:=Vector3(direction.x,0.,direction.z)
 var along:=planar.normalized()
 var across:=Vector3(-direction.z,0,direction.x).normalized()*width*1.35
 if across.length_squared()<.000001:across=Vector3.RIGHT*width
 var points:Array=[]
 var normals:Array=[]
 var shade_t:Array=[]
 var times:=[0.,.14,.29,.48,.69,.86,1.] if detail else ([0.,.18,.38,.63,.84,1.] if width>.055 else [0.,.24,.55,.80,1.])
 var columns:=[-1.,-.53,0.,.53,1.] if detail else [-1.,0.,1.]
 for frac in times:
  var t:=float(frac)
  # Petals cup upward near the rounded tip; leaf tip bends back toward the
  # growing surface. Broadest portion is above the stalk, never at root.
  var lift:=sin(t*PI)*width*(.68 if not petal else -.26)+(pow(t,2.)*width*.53 if petal else -pow(t,3.)*width*.20)
  var center:=root+direction*t+Vector3.UP*lift
  var radius:=pow(maxf(0.,sin(t*PI)),.64 if petal else .80)*(1.06+.13*t if petal else 1.13-.27*t)
  var row:Array[Vector3]=[]
  var normal_row:Array[Vector3]=[]
  var tone_row:Array[Color]=[]
  var slope:=clampf((direction.y+cos(t*PI)*PI*width*.68)/maxf(planar.length(),.04),-.85,1.65)
  var center_n:=(Vector3.UP-along*slope).normalized()
  for v:float in columns:
   var edge:=absf(v)
   var crown:=Vector3.UP*width*(.38 if not petal else -.36)*radius*(1.-edge*edge)
   row.append(center+across*v*radius+crown)
   normal_row.append((center_n+across.normalized()*v*(.54 if not petal else -.48)).normalized())
   var c:=co.darkened((.12 if petal else .105)*(1.-t)+.045*edge).lightened((.12 if petal else .072)*t)
   if petal and edge>.52:c=c.lightened(.055)
   tone_row.append(c)
  points.append(row);normals.append(normal_row);shade_t.append(tone_row)
 for row in times.size()-1:
  for strip in columns.size()-1:
   for keys:Array in [[Vector2i(row,strip),Vector2i(row,strip+1),Vector2i(row+1,strip+1)],[Vector2i(row,strip),Vector2i(row+1,strip+1),Vector2i(row+1,strip)]]:
    var p0:Vector3=points[keys[0].x][keys[0].y];var p1:Vector3=points[keys[1].x][keys[1].y];var p2:Vector3=points[keys[2].x][keys[2].y]
    var face:Vector3=(p2-p0).cross(p1-p0)
    if face.length_squared()<.00000000001:continue
    if face.dot(normals[keys[0].x][keys[0].y])<0.:
     var temp:Vector2i=keys[1];keys[1]=keys[2];keys[2]=temp
    for key:Vector2i in keys:
     var t:float=times[key.x]
     st.set_normal(normals[key.x][key.y])
     st.set_color(shade_t[key.x][key.y])
     # UV.x stores leaf cross-section (0.07..0.93), including leaves and
     # a separate petal span >1. Texture is painted in the shared shader.
     var u:float=.5+.43*float(columns[key.y])
     st.set_uv(Vector2(u+(2. if petal else 0.),flex*t))
     st.add_vertex(points[key.x][key.y])

# Hand-built foliage: tapered forked trunk, fine branch ends hidden inside
# discrete sprays of folded individual blades. Opaque triangles, one existing
# material, no alpha / billboard tricks; diameter and height follow old trees.
static func _bough(st:SurfaceTool,a:Vector3,b:Vector3,r0:float,r1:float,seed:float,sides:int=7)->void:
 var axis:=(b-a).normalized()
 var x:=axis.cross(Vector3.FORWARD).normalized()
 if x.length_squared()<.2:x=axis.cross(Vector3.RIGHT).normalized()
 var y:=axis.cross(x).normalized()
 for k in sides:
  var t:=float(k)*TAU/sides+seed
  var q:=t+TAU/sides
  var n0:=cos(t)*x+sin(t)*y
  var n1:=cos(q)*x+sin(q)*y
  for i:int in [0,2,1,1,2,3]:
   var top:=i>=2
   var normal:=n0 if i%2==0 else n1
   st.set_normal(normal)
   st.set_color(Color("#463e30").lerp(Color("#807357"),.32+.25*sin(t*2.7+seed)))
   st.set_uv(Vector2(4.,0.))
   st.add_vertex((b if top else a)+normal*(r1 if top else r0))

static func _tree_blade(st:SurfaceTool,foot:Vector3,axis:Vector3,width:float,length:float,roll:float,tone:Color,normal_bias:Vector3)->void:
 var along:=axis.normalized()
 var across:=along.cross(Vector3.UP).normalized()
 if across.length_squared()<.2:across=along.cross(Vector3.RIGHT).normalized()
 across=across.rotated(along,roll)
 var normal:=along.cross(across).normalized()
 # Six-point ovate outline, arched shoulders and a restrained midrib.
 # Deliberately round rather than the giant flat angular leaves of R12.
 var mid:=foot+along*length*.49
 var ridge:=mid+normal*width*.27
 var up:=foot+along*length-normal*width*.12
 var lo:=foot+along*length*.29
 var hi:=foot+along*length*.70
 var verts:=[foot,lo-across*width*.84,hi-across*width*.77,up,hi+across*width*.77,lo+across*width*.84,ridge]
 var acrosses:=[0.,-1.,-.8,0.,.8,1.,0.]
 var times:=[0.,.29,.70,.97,.70,.29,.49]
 for k:int in [0,1,6,1,2,6,2,3,6,3,4,6,4,5,6,5,0,6]:
  var curved:Vector3=(normal+across*acrosses[k]*.32+along*(times[k]-.49)*.28+normal_bias*.58).normalized()
  st.set_normal(curved)
  st.set_color(tone.darkened(.055*absf(acrosses[k])+.08*(1.-times[k])).lightened(times[k]*.09))
  st.set_uv(Vector2(.5+acrosses[k]*.4,times[k]))
  st.add_vertex(verts[k])

static func _tree(st:SurfaceTool,at:Vector3,h:float,source:RandomNumberGenerator,detail:int)->void:
 # Isolate random streams: existing flower beds retain the exact seed and
 # placements from the previous bake. Two initial + six rolls per old lobe.
 var rng:=RandomNumberGenerator.new();rng.seed=source.state
 var old_lobes:=7 if detail>=40 else (6 if detail>=24 else 4)
 for i in 2+6*old_lobes:source.randf()
 var tint:=Color("#446f40").lerp(Color("#719547"),rng.randf_range(.04,.64))
 var yaw:=rng.randf_range(0.,TAU)
 var spread:=rng.randf_range(.89,1.08)
 var lean:=Vector3(cos(yaw),0,sin(yaw))*h*rng.randf_range(.015,.06)
 var trunk:=at+Vector3.UP*h*.39+lean*.55
 var fork:=at+Vector3.UP*h*.63+lean
 _bough(st,at,trunk,h*.048,h*.029,yaw)
 _bough(st,trunk,fork,h*.029,h*.014,yaw+.4)
 _bough(st,fork,at+Vector3.UP*h*.87+lean,h*.014,h*.003,yaw+.6)
 var branch_count:=16 if detail>=24 else 10
 var spray_count:=4 if detail>=40 else 3
 var leaf_count:=11 if detail>=40 else (10 if detail>=24 else 7)
 for j in branch_count:
  var a:=yaw+float(j)*2.399963+rng.randf_range(-.20,.20)
  var radial:=Vector3(cos(a),0,sin(a))
  var tangent:=Vector3(-sin(a),0,cos(a))
  var height:=float(j)/float(branch_count-1)
  var base:=trunk.lerp(fork,height*.85)
  # Lower branches wider; higher sprays taper into an asymmetric dome.
  var ring:=sin(lerpf(.72,2.63,height))*h*.24*spread
  var center:=at+lean*height+radial*ring+Vector3.UP*h*lerpf(.53,.87,height)
  center+=tangent*rng.randf_range(-.035,.035)*h
  var elbow:=base.lerp(center,.64)-Vector3.UP*h*.025
  _bough(st,base,elbow,h*lerpf(.016,.006,height),h*.006,a,6)
  _bough(st,elbow,center,h*.006,h*.0025,a+.4,5)
  for k in spray_count:
   var az:=a+float(k)*TAU/float(spray_count)+rng.randf_range(-.35,.35)
   var outward:=Vector3(cos(az),rng.randf_range(-.27,.39),sin(az)).normalized()
   var tip:=center+outward*h*rng.randf_range(.055,.105)+Vector3.UP*h*.025
   _bough(st,center,tip,h*.003,h*.0007,az,4)
   # Fern-like loose sprays; leaf bases lie along the same twig. Overlap is
   # controlled by length / density, while crown edges remain leafy.
   for i in leaf_count:
    var f:=.15+.77*float(i/2)/maxf(1.,float(leaf_count/2-1))
    var foot:=center.lerp(tip,f)+Vector3.UP*h*rng.randf_range(-.008,.012)
    var side:=1. if i%2==0 else -1.
    var angled:=outward.rotated(Vector3.UP,side*rng.randf_range(.5,1.65))
    angled.y=rng.randf_range(-.62,.45)
    var length:=h*rng.randf_range(.070,.103)
    var width:=length*rng.randf_range(.29,.42)
    var color:=tint.lerp(Color("#315848"),rng.randf_range(.02,.26)*(1.-height)).lerp(Color("#9bb15e"),rng.randf_range(.02,.37)*(.55+.45*height))
    color=color.lightened(rng.randf_range(0.,.10)).darkened(rng.randf_range(0.,.11))
    _tree_blade(st,foot,angled,width,length,rng.randf_range(-.7,.7),color,(foot-(at+Vector3.UP*h*.67)).normalized())

# Thin tapered stalk gives blossoms a continuous visible attachment.
# Four sides, only eight triangles per flowering stem.
static func _stalk(st:SurfaceTool,base:Vector3,tip:Vector3,width:float,tone:Color)->void:
 var axis:=(tip-base).normalized()
 var x:=axis.cross(Vector3.FORWARD).normalized()
 if x.length_squared()<.3:x=Vector3.RIGHT
 var z:=axis.cross(x).normalized()
 for k in 4:
  var a:=float(k)*TAU/4.;var b:=a+TAU/4.
  var n:=cos(a)*x+sin(a)*z;var q:=cos(b)*x+sin(b)*z
  for v:int in [0,2,1,1,2,3]:
   var top:=v>=2;var normal:=n if v%2==0 else q
   st.set_normal(normal);st.set_color(tone)
   st.set_uv(Vector2(.07,.6 if top else 0.))
   st.add_vertex((tip if top else base)+normal*width*(.58 if top else 1.))

# Very low soil islands inside existing plots, under plant rosettes.
# Vertex color only, no collision, additional 11 simple top triangles.
static func _soil(st:SurfaceTool,at:Vector3,r:float)->void:
 var center:=at+Vector3.UP*.009
 for i in 11:
  var a:=float(i)*TAU/11.;var b:=float(i+1)*TAU/11.
  var p:=center+Vector3(cos(a)*r*(.94+.08*sin(4.*a)),0.,sin(a)*r*.83)
  var q:=center+Vector3(cos(b)*r*(.94+.08*sin(4.*b)),0.,sin(b)*r*.83)
  for v:int in [0,1,2]:
   st.set_normal(Vector3.UP);st.set_color(Color("#675744") if v==0 else Color("#4c4136"))
   st.set_uv(Vector2(-1.,0.))
   st.add_vertex([center+Vector3.UP*.006,p,q][v])

# Continuous dark topsoil in the measured west curb strip. The existing
# hardstand top is .021m and curb .120m; plant bed is only .010m above
# the hardstand and strictly within the .68m visual bed.
static func _soil_band(st:SurfaceTool,side:int)->void:
 var rows:Array=[]
 # Existing pipe supports end at x±4.37, flagstone lane begins at ±4.073.
 # Narrow shared verge is x=±4.09..4.35; WEST only widens to 4.63 after
 # the surveyed pipe end. All widths are in the original court-local axes.
 var stations:=[-5.01,-4.75,-4.20,-3.7,-3.2,-2.7,-2.2,-1.7,-1.415]
 if side<0:stations.append_array([-1.24,-.65,-.05,.55,1.15,1.75,2.24])
 for i in stations.size():
  var z:float=stations[i]
  var wide:=side<0 and z>=-1.24
  var x:=side*(4.36 if wide else 4.22)
  var width:=.27 if wide else .12
  if i==0 or i==stations.size()-1:width*=.72
  rows.append([Vector3(x-width,.028,z),Vector3(x,.031,z),Vector3(x+width,.028,z)])
 for i in rows.size()-1:
  for j in 2:
   var a:Vector3=rows[i][j];var b:Vector3=rows[i+1][j]
   var c:Vector3=rows[i+1][j+1];var d:Vector3=rows[i][j+1]
   for v:int in [0,2,1,0,3,2]:
    st.set_normal(Vector3.UP);st.set_color(Color("#66523e") if (v==0 and j==1) or (v==2 and j==0) else Color("#4b4033"))
    st.set_uv(Vector2(-1.,0.));st.add_vertex([a,b,c,d][v])

static func _shrub(st:SurfaceTool,at:Vector3,w:float,h:float,tile:int,rng:RandomNumberGenerator,ground:=true,hero:=false)->void:
 var yaw:=rng.randf_range(0.,TAU)
 var base:=at+Vector3.UP*.012
 if ground and tile!=1 and w<.56:_soil(st,at,minf(.21,w*.48))
 var tone:=Color("#376847").lerp(Color("#88a653"),rng.randf_range(.15,.80))
 var grasses:=tile==2 and rng.randf()<.44
 var aspect:=rng.randf_range(.78,1.17)
 var count:=8 if not grasses else 6
 for j in count:
  var a:=yaw+float(j)*2.399+rng.randf_range(-.29,.29)
  var upper:=j>=5
  var radius:=w*(.47 if not upper else .29)*rng.randf_range(.72,1.22)
  var blade_h:=h*(.43 if not upper else .75)*rng.randf_range(.66,1.15)
  var blade_w:=w*(.043 if grasses else rng.randf_range(.080,.126) if hero else rng.randf_range(.086,.126))
  if grasses:
   radius*=.63;blade_h*=1.13
  var foot:=base+Vector3(cos(a)*w*.04,0.,sin(a)*w*.04)
  var end:=base+Vector3(cos(a)*radius*aspect,blade_h,sin(a)*radius/aspect)
  _leaf(st,foot,end,blade_w,tone.lerp(Color("#91af64"),rng.randf_range(.0,.24)), .8,hero and not grasses and j<4)
 if tile!=3:return
 # Broad overlapping, individually curled petals on three stems. They are
 # actual curved triangles with smooth normals; not the leaf shape tinted orange.
 for j in 3:
  var a:=yaw+float(j)*2.094
  var center:=base+Vector3(cos(a)*w*.17,h*rng.randf_range(.80,1.10),sin(a)*w*.17)
  _stalk(st,base,center,.0085,Color("#57773e"))
  var petal_tone:=Color("#ce6947") if (j+posmod(int(absf(yaw)*10.),3))%3!=1 else Color("#e8bf68")
  var length:=w*rng.randf_range(.135,.165)
  var count_petal:=6 if j!=2 else 7
  for k in count_petal:
   var theta:=a+float(k)*TAU/float(count_petal)
   _petal(st,center,theta,length*(.93+.13*sin(theta*3.1+a)),petal_tone,k,hero)
  _flower_eye(st,center+Vector3.UP*.009,length*.26,a)

# Each petal uses an arched, soft rounded edge/cup, plus continuous derivative
# normals. Detail only at the two walkable gardens. UV x 2..3 identifies paint.
static func _petal_point(base:Vector3,a:float,l:float,t:float,v:float,k:int)->Vector3:
 var forward:=Vector3(cos(a),0,sin(a));var across:=Vector3(-sin(a),0,cos(a))
 var w:=l*.45*pow(maxf(0.,sin(PI*t)),.54)
 var lip:=l*(.075+.30*t*t-.11*sin(PI*t)+.18*v*v*sin(PI*t)+.045*sin(float(k)*2.8+t*4.)*t)
 return base+forward*(.005+l*t)+across*(v*w)+Vector3.UP*lip

static func _petal(st:SurfaceTool,base:Vector3,a:float,l:float,tone:Color,k:int,hero:bool)->void:
 var ts:=[0.,.20,.42,.66,.85,1.]
 var vs:=[-1.,-.53,0.,.53,1.] if hero else [-1.,0.,1.]
 for i in ts.size()-1:
  for j in vs.size()-1:
   for tri:Array in [[Vector2i(i,j),Vector2i(i,j+1),Vector2i(i+1,j+1)],[Vector2i(i,j),Vector2i(i+1,j+1),Vector2i(i+1,j)]]:
    var p0:=_petal_point(base,a,l,ts[tri[0].x],vs[tri[0].y],k)
    var p1:=_petal_point(base,a,l,ts[tri[1].x],vs[tri[1].y],k)
    var p2:=_petal_point(base,a,l,ts[tri[2].x],vs[tri[2].y],k)
    var cross:Vector3=(p2-p0).cross(p1-p0)
    if cross.length_squared()<.00000000001:continue
    if cross.y<0.:
     var q:Vector2i=tri[1];tri[1]=tri[2];tri[2]=q
    for key:Vector2i in tri:
     var t:float=ts[key.x];var v:float=vs[key.y]
     var along:=_petal_point(base,a,l,minf(.999,t+.012),v,k)-_petal_point(base,a,l,maxf(.001,t-.012),v,k)
     var side:=_petal_point(base,a,l,maxf(.025,minf(t,.975)),minf(1.,v+.018),k)-_petal_point(base,a,l,maxf(.025,minf(t,.975)),maxf(-1.,v-.018),k)
     var n:=side.cross(along).normalized()
     if n.y<0.:n=-n
     if n.length_squared()<.05:n=Vector3.UP
     var c:=tone.lerp(Color("#99503b"),(1.-t)*.24).lightened(.10*t+.07*v*v)
     st.set_normal(n);st.set_color(c);st.set_uv(Vector2(2.5+.43*v,.68+.23*t));st.add_vertex(_petal_point(base,a,l,t,v,k))

# Domed amber disk, softly shaded rather than a black angular hole.
static func _flower_eye(st:SurfaceTool,base:Vector3,r:float,yaw:float)->void:
 for i in 12:
  var a:=yaw+float(i)*TAU/12.;var b:=a+TAU/12.
  var p:=Vector3(cos(a),0,sin(a));var q:=Vector3(cos(b),0,sin(b))
  var points:=[base+Vector3.UP*r*.65,base+p*r*.72+Vector3.UP*r*.32,base+q*r*.72+Vector3.UP*r*.32,base+p*r,base+q*r]
  for k:int in [0,1,2,1,3,4,1,4,2]:
   var pt:Vector3=points[k]
   var offset:=pt-base
   var normal:=(Vector3(offset.x/r,.85,offset.z/r)).normalized()
   var co:=Color("#cf8d38").lightened(.31 if k==0 else .13 if k<3 else .01)
   st.set_normal(normal);st.set_color(co);st.set_uv(Vector2(3.2,.83));st.add_vertex(pt)

static func _commit(root:Node3D,st:SurfaceTool,label:String,limit:=60.)->void:
 var mesh:=MeshInstance3D.new()
 mesh.name=label+" leaves" # existing walker excludes leaf geometry from collision.
 if label!="R12 workshop gardens":
  st.index()
  mesh.mesh=st.commit(null,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
 else:mesh.mesh=st.commit()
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
   _shrub(beds,group+Vector3(cos(angle)*.30,.025,sin(angle)*.33),rng.randf_range(.43,.64),rng.randf_range(.27,.42),3 if k%2==0 else 2,rng,true,group.x>-6.2 and group.x<0. and k%3==0)
 _commit(props.court_detail_model,beds,"R12 workshop gardens",24.)
 for side:int in [-1,1]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for z:float in [-1.,7.1]:_tree(st,Vector3(side*11.1,0.,z),5.0,rng,42)
  _tree(st,Vector3(side*14.,0.,-4.1),6.1,rng,26)
  # Existing west curb (world z=-2.05..6.92 from environment survey).
  # Make one continuous, low soil surface within its real safe width. Plant
  # richer clustered broad leaves and blossoms without touching the lane.
  if side<0:
   _soil_band(st,-1)
   for z:float in [-4.92,-4.20,-3.47,-2.61,-1.72]:
    _shrub(st,Vector3(-4.22,.031,z),rng.randf_range(.24,.34),rng.randf_range(.15,.23),2,rng,false)
   var groups:=[-1.08,-.63,-.04,.45,1.05,1.63,2.02]
   for i in groups.size():
    var z:float=groups[i]
    var center:=Vector3(-4.36+rng.randf_range(-.065,.065),.031,z)
    var blooming:=i in [0,2,4,5]
    _shrub(st,center,rng.randf_range(.46,.61),rng.randf_range(.19,.34),3 if blooming else 1,rng,false,true)
    if i in [0,1,3,5,6]:
     var shift:=Vector3(.10 if i%2==0 else -.10,0.,.11 if i%2==0 else -.09)
     _shrub(st,center+shift,rng.randf_range(.27,.39),rng.randf_range(.12,.22),1,rng,false)
  else:
   # East strip remains narrow along its surveyed mirrored pipe verge.
   _soil_band(st,1)
   for i in 11:
    var z:=-5.0+float(i)*.65+rng.randf_range(-.12,.12)
    _shrub(st,Vector3(4.22 if z<=-1.415 else 4.29,.031 if z<=-1.415 else .0,z),rng.randf_range(.28,.40),rng.randf_range(.16,.30),3 if i%4==1 else 2,rng,z>-1.415)
  for i in 11:
   var x:=side*(2.92+float(i)*.43)
   _shrub(st,Vector3(x,.0,6.42),rng.randf_range(.56,.82),rng.randf_range(.44,.82),3 if i%3==0 else 1,rng)
  for i in 8:
   var z:=-2.95+float(i)*.45+rng.randf_range(-.08,.08)
   _shrub(st,Vector3(side*2.85,.02,z),rng.randf_range(.23,.36),rng.randf_range(.12,.27),2,rng)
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
