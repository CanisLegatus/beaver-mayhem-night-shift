extends Node3D
## Single wall-mounted company issue cell, physically attached beside the
## collection rather than another cupboard. The actual temporary kit is
## visible only at its authoritative "company" location.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const AT:=Vector3(2.57,1.43,-2.62)
const ORIENTATION:=-PI*.5
var host:Node
var target:Marker3D
var kit:Node3D
var game_id:=""
var casing:Material
var rim:Material
var wood:Material
var brass:Material
var paper:Material

func setup(owner:Node)->void:
 host=owner;name="CompanyIssueCell";position=AT;rotation.y=ORIENTATION
 casing=Paint.finish(&"service_green",1)
 rim=Paint.get_material(&"steel",1)
 wood=Paint.finish(&"desk_chestnut",1)
 brass=Paint.get_material(&"brass",0)
 paper=Paint.get_material(&"paper",1)
 _housing()
 # One bounded collision proxy for the wall tray, not dozens of mesh bodies.
 var solid:=StaticBody3D.new();solid.name="IssueCellCollision";solid.collision_layer=1<<25;solid.collision_mask=0
 var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.58,.47,.25);collision.shape=shape
 solid.add_child(collision);add_child(solid)
 target=Marker3D.new();target.name="CompanyIssueGrip";add_child(target)
 target.position=Vector3(0.,-.015,.13)
 refresh()

func target_position()->Vector3:
 return target.global_position if is_instance_valid(target) else global_position

func available()->bool:
 if not is_instance_valid(host) or not host.has_method("campaign_loan_record"):return false
 var r:Variant=host.campaign_loan_record()
 return r is Dictionary and String(r.get("location",""))=="company"

func refresh()->void:
 if not is_instance_valid(host) or not host.has_method("campaign_loan_record"):return
 var raw:Variant=host.campaign_loan_record()
 var id:=String(raw.get("game","")) if raw is Dictionary else ""
 if game_id!=id or not is_instance_valid(kit):
  if is_instance_valid(kit):remove_child(kit);kit.queue_free()
  game_id=id
  kit=Node3D.new();kit.name="DailyIssueKit";add_child(kit);kit.position.y=-.007
  match id:
   "fifteen":_puzzle_case()
   "cards":_card_packet()
 kit.visible=available()

# Thin enamel-finished tray, angle supports, wall screws, rubbed brass
# nameplate and a short front retaining lip. Entire prop under 0.6m wide.
func _housing()->void:
 _box(self,"Backplate",Vector3(.58,.47,.026),Vector3(0,0,-.098),casing,.005)
 _box(self,"Bottom shelf",Vector3(.58,.032,.244),Vector3(0,-.219,.018),wood,.005)
 _box(self,"Canopy",Vector3(.58,.034,.228),Vector3(0,.224,.005),casing,.005)
 for x:float in [-.276,.276]:
  _box(self,"Side cheek",Vector3(.028,.424,.208),Vector3(x,.002,.003),casing,.004)
  _box(self,"Rounded edge rail",Vector3(.032,.42,.026),Vector3(x,.002,.11),rim,.005)
  for y:float in [-.15,.16]:_screw(self,Vector3(x*.92,y,-.079))
  _box(self,"Lower bracket",Vector3(.035,.105,.148),Vector3(x*.82,-.270,-.026),rim,.006)
 _box(self,"Front retaining rail",Vector3(.55,.024,.024),Vector3(0,-.194,.126),rim,.004)
 _box(self,"Brass issue plaque",Vector3(.348,.056,.009),Vector3(0,.219,.12),brass,.004)
 _print(self,"ВЫДАЧА • ЗАДАНИЕ",Vector3(0,.219,.125),.00079,Color("#302d27"),36)

func _puzzle_case()->void:
 # Compact physical board carrying case; warm wood frame, hinged lid,
 # leather grip and authentic tile grid readable behind its front trim.
 _box(kit,"Puzzle transport case",Vector3(.452,.376,.09),Vector3(0,-.008,.01),wood,.009)
 _box(kit,"Inset lacquered lid",Vector3(.427,.349,.017),Vector3(0,-.008,.064),Paint.finish(&"cabin_sage",0),.005)
 _box(kit,"Board face inset",Vector3(.218,.218,.008),Vector3(-.083,.014,.078),rim,.004)
 var tile_mat:Material=Paint.get_material(&"lacquered_wood",0)
 for y in 4:
  for x in 4:
   if x==3 and y==3:continue
   var p:=Vector3(-.16+float(x)*.052,.091-float(y)*.052,.086)
   _box(kit,"Wooden numbered tile",Vector3(.047,.047,.010),p,tile_mat,.004)
   _print(kit,str(y*4+x+1),p+Vector3(0,0,.0055),.00067,Color("#e7e0ca"),30)
 _box(kit,"Paper work order",Vector3(.133,.095,.004),Vector3(.143,.046,.078),paper,.002)
 _print(kit,"ПЯТНАШКИ\nКПП • 01",Vector3(.143,.046,.081),.00054,Color("#303c36"),32)
 for x:float in [-.17,.17]:
  _box(kit,"Brass latch",Vector3(.045,.035,.016),Vector3(x,-.183,.070),brass,.004)
 _box(kit,"Leather carrying grip",Vector3(.090,.017,.024),Vector3(0,-.16,.086),Paint.get_material(&"leather",1),.005)
 for x:float in [-.039,.039]:_box(kit,"Grip anchor",Vector3(.018,.022,.015),Vector3(x,-.16,.078),brass,.003)

func _card_packet()->void:
 # A single issued packet contains two normal 52-card decks, enough for
 # every supported solitaire including the 104-card variants.
 _box(kit,"Canvas deck wallet",Vector3(.247,.105,.119),Vector3(0,-.143,.029),Paint.get_material(&"fabric",1),.007)
 var blue:Material=Paint.finish(&"warm_enamel",1)
 var red:Material=Paint.finish(&"ivory_joinery",2)
 for i in 2:
  var x:float=(float(i)-.5)*.084
  _box(kit,"52 card tuck box",Vector3(.078,.132,.044),Vector3(x,-.061,.026),blue if i==0 else red,.005)
  _box(kit,"Printed deck inset",Vector3(.055,.078,.003),Vector3(x,-.054,.049),paper,.002)
  _print(kit,"♠\n52",Vector3(x,-.052,.051),.00072,Color("#293833"),34)
  _box(kit,"Tuck flap",Vector3(.075,.014,.046),Vector3(x,.000,.026),rim,.003)
 _box(kit,"Company issue band",Vector3(.209,.047,.005),Vector3(0,-.142,.092),paper,.003)
 _print(kit,"КОЛОДА • 2 × 52",Vector3(0,-.142,.095),.00066,Color("#303a33"),34)

func _print(parent:Node3D,words:String,at:Vector3,pixel:float,color:Color,font_px:int)->void:
 var label:=Label3D.new()
 label.name="Printed stencil";label.text=words;label.font_size=font_px
 label.pixel_size=pixel;label.outline_size=0;label.modulate=color
 label.position=at;label.no_depth_test=false;label.double_sided=false
 parent.add_child(label)

func _screw(parent:Node3D,at:Vector3)->void:
 var node:=MeshInstance3D.new();node.name="Wall fixing"
 var cylinder:=CylinderMesh.new();cylinder.top_radius=.009;cylinder.bottom_radius=.009
 cylinder.height=.007;cylinder.radial_segments=12
 node.mesh=cylinder;node.material_override=brass;node.rotation.x=PI*.5;node.position=at
 parent.add_child(node)
 _box(parent,"Slotted screw head",Vector3(.012,.002,.002),at+Vector3(0,0,.0036),rim,.0004)

# Real chamfered cuboid meshes (six faces, twelve edges, eight corners).
# UVs and explicit normals retain the existing painterly PBR material style.
func _box(parent:Node3D,label:String,dimensions:Vector3,at:Vector3,mat:Material,bevel:float)->MeshInstance3D:
 var half:=dimensions*.5
 var b:=clampf(bevel,.0001,minf(half.x,minf(half.y,half.z))*.85)
 var inner:=half-Vector3.ONE*b
 var tool:=SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES)
 for axis in 3:
  var u:int=(axis+1)%3;var v:int=(axis+2)%3
  for sign_i:int in [-1,1]:
   var normal:=Vector3.ZERO;normal[axis]=sign_i
   var points:Array[Vector3]=[]
   for pair:Array in [[-1,-1],[1,-1],[1,1],[-1,1]]:
    var p:=Vector3.ZERO;p[axis]=half[axis]*sign_i;p[u]=inner[u]*pair[0];p[v]=inner[v]*pair[1];points.append(p)
   _face(tool,points,normal)
 for a in 3:
  for second in range(a+1,3):
   var c:int=3-a-second
   for sa:int in [-1,1]:
    for sb:int in [-1,1]:
     var normal:=Vector3.ZERO;normal[a]=sa;normal[second]=sb;normal=normal.normalized()
     var p0:=Vector3.ZERO;p0[a]=half[a]*sa;p0[second]=inner[second]*sb;p0[c]=-inner[c]
     var p1:=p0;p1[c]=inner[c]
     var p2:=Vector3.ZERO;p2[a]=inner[a]*sa;p2[second]=half[second]*sb;p2[c]=inner[c]
     var p3:=p2;p3[c]=-inner[c]
     _face(tool,[p0,p1,p2,p3],normal)
 for sx:int in [-1,1]:
  for sy:int in [-1,1]:
   for sz:int in [-1,1]:
    var sign_vector:=Vector3(sx,sy,sz);var points:Array[Vector3]=[]
    for axis in 3:
     var p:=inner*sign_vector;p[axis]=half[axis]*sign_vector[axis];points.append(p)
    _face(tool,points,sign_vector.normalized())
 tool.generate_tangents()
 var node:=MeshInstance3D.new();node.name=label
 node.mesh=tool.commit();node.material_override=mat;node.position=at;parent.add_child(node)
 return node

func _face(tool:SurfaceTool,points:Array[Vector3],normal:Vector3)->void:
 var uv:=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
 for i in range(1,points.size()-1):
  var indices:=[0,i,i+1]
  # Godot uses clockwise front-facing vertices.
  if (points[i]-points[0]).cross(points[i+1]-points[0]).dot(normal)>0.:indices=[0,i+1,i]
  for j:int in indices:
   tool.set_normal(normal);tool.set_uv(uv[j]);tool.add_vertex(points[j])
