extends Node3D
## Single wall-mounted company issue cell, physically attached beside the
## collection rather than another cupboard. The actual temporary kit is
## visible only at its authoritative "company" location.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const AT:=Vector3(2.50,1.43,-2.62)
const ORIENTATION:=-PI*.5
var host:Node
var target:Marker3D
var kit:Node3D
var game_id:=""
var door:Node3D
var hinge:Tween
var shown_open:=false
var initialized:=false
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
 return r is Dictionary and String(r.get("location",""))=="company" and host.campaign_safe_open() and (not is_instance_valid(hinge) or not hinge.is_running())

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
 kit.visible=raw is Dictionary and String(raw.get("location",""))=="company"
 var opened:bool=host.campaign_safe_open()
 if not initialized:
  initialized=true;shown_open=opened;door.rotation.y=-1.72 if opened else 0.
 elif opened!=shown_open:
  shown_open=opened
  if is_instance_valid(hinge):hinge.kill()
  hinge=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
  hinge.tween_property(door,"rotation:y",-1.72 if opened else 0.,.62)

# Thin enamel-finished tray, angle supports, wall screws, rubbed brass
# nameplate and a short front retaining lip. Entire prop under 0.6m wide.
func _housing()->void:
 _box(self,"Wall mounting frame",Vector3(.54,.39,.13),Vector3(0,0,-.154),rim,.007)
 _box(self,"Solid steel rear panel",Vector3(.58,.47,.034),Vector3(0,0,-.096),rim,.006)
 _box(self,"Inner steel liner",Vector3(.518,.396,.012),Vector3(0,0,-.071),Paint.finish(&"grey_enamel",2),.004)
 _box(self,"Bottom shelf",Vector3(.58,.032,.244),Vector3(0,-.219,.018),rim,.005)
 _box(self,"Canopy",Vector3(.58,.034,.228),Vector3(0,.224,.005),casing,.005)
 for x:float in [-.276,.276]:
  _box(self,"Side cheek",Vector3(.036,.424,.208),Vector3(x,.002,.003),casing,.006)
  _box(self,"Inner steel side liner",Vector3(.012,.39,.185),Vector3(x*.90,.002,.003),rim,.003)
  _box(self,"Rounded edge rail",Vector3(.032,.42,.026),Vector3(x,.002,.11),rim,.005)
  for y:float in [-.15,.16]:_screw(self,Vector3(x*.92,y,-.079))
  _box(self,"Lower bracket",Vector3(.035,.105,.148),Vector3(x*.82,-.270,-.026),rim,.006)
 _box(self,"Front retaining rail",Vector3(.55,.024,.024),Vector3(0,-.194,.126),rim,.004)
 _box(self,"Brass issue plaque",Vector3(.348,.056,.009),Vector3(0,.258,.13),brass,.004)
 _print(self,"ВЫДАЧА • ЗАДАНИЕ",Vector3(0,.258,.135),.00079,Color("#f4e3b9"),36)
 door=Node3D.new();door.name="SafeDoorHinge";door.position=Vector3(-.278,.005,.14);add_child(door)
 _box(door,"Enamel steel safe door",Vector3(.548,.416,.038),Vector3(.274,0,0),casing,.011)
 _box(door,"Inset reinforced door face",Vector3(.50,.37,.012),Vector3(.274,0,.022),Paint.finish(&"grey_enamel",1),.008)
 for y:float in [-.142,.142]:
  _box(self,"External steel hinge",Vector3(.029,.075,.051),Vector3(-.285,y,.13),rim,.005)
  _box(door,"Hinge leaf",Vector3(.048,.055,.012),Vector3(.02,y,.025),rim,.004)
 var dark:=StandardMaterial3D.new();dark.albedo_color=Color("#162321");dark.roughness=.82
 _box(door,"Digital lock housing",Vector3(.124,.192,.026),Vector3(.395,.045,.04),dark,.006)
 _box(door,"Lock screen",Vector3(.096,.040,.005),Vector3(.395,.113,.055),dark,.002)
 _print(door,"CODE",Vector3(.395,.113,.058),.00072,Color("#bfd2ad"),28)
 for row in 4:
  for col in 3:
   var p:=Vector3(.365+col*.03,.074-row*.033,.059)
   _box(door,"Key",Vector3(.025,.027,.009),p,rim,.003)
   _print(door,["1","2","3","4","5","6","7","8","9","×","0","✓"][row*3+col],p+Vector3(0,0,.005),.00052,Color("#e7e4d7"),25)
 _box(door,"Handle foot",Vector3(.047,.11,.016),Vector3(.19,-.02,.04),rim,.006)
 _box(door,"Handle grip",Vector3(.033,.13,.033),Vector3(.19,-.02,.072),brass,.009)
 _box(door,"Dark badge",Vector3(.173,.054,.005),Vector3(.190,.125,.032),dark,.003)
 _print(door,"СЕЙФ КПП",Vector3(.190,.125,.035),.00104,Color("#f4e3b9"),34)

func _puzzle_case()->void:
 # Compact physical board carrying case; warm wood frame, hinged lid,
 # leather grip and authentic tile grid readable behind its front trim.
 _box(kit,"Puzzle transport case",Vector3(.452,.376,.09),Vector3(0,-.008,.01),wood,.009)
 _box(kit,"Inset lacquered lid",Vector3(.427,.349,.017),Vector3(0,-.008,.064),Paint.finish(&"cabin_sage",0),.005)
 _box(kit,"Printed work order",Vector3(.30,.14,.004),Vector3(0,.035,.075),paper,.002)
 _print(kit,"ПЯТНАШКИ\nКОМПЛЕКТ 01",Vector3(0,.035,.078),.00104,Color("#303c36"),35)
 for x:float in [-.17,.17]:
  _box(kit,"Brass latch",Vector3(.045,.035,.016),Vector3(x,-.183,.070),brass,.004)
 _box(kit,"Leather carrying grip",Vector3(.090,.017,.024),Vector3(0,-.16,.086),Paint.get_material(&"leather",1),.005)
 for x:float in [-.039,.039]:_box(kit,"Grip anchor",Vector3(.018,.022,.015),Vector3(x,-.16,.078),brass,.003)

func _card_packet()->void:
 # A single issued packet contains two normal 52-card decks, enough for
 # every supported solitaire including the 104-card variants.
 _box(kit,"Closed card transport box",Vector3(.255,.155,.13),Vector3(0,-.118,.015),wood,.008)
 _box(kit,"Lid",Vector3(.257,.039,.132),Vector3(0,-.044,.015),Paint.finish(&"cabin_sage",0),.005)
 _box(kit,"Printed sleeve",Vector3(.214,.083,.005),Vector3(0,-.113,.083),paper,.003)
 _print(kit,"КАРТЫ\n2 × 52",Vector3(0,-.113,.086),.00085,Color("#303a33"),34)
 _box(kit,"Latch",Vector3(.030,.033,.015),Vector3(0,-.045,.084),brass,.003)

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
