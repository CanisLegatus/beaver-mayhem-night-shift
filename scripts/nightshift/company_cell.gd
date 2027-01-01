extends Node3D
## Single wall-mounted company issue cell, physically attached beside the
## collection rather than another cupboard. The actual temporary kit is
## visible only at its authoritative "company" location.
const Item=preload("res://scripts/systems/physical_item.gd")
const Motion=preload("res://scripts/systems/hinge_motion.gd")
var hinge_tracks:Dictionary={}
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
  match Item.COMPANY_CASES.get(id,""):
   "puzzle":_puzzle_case()
   "deck":_card_packet()
 kit.visible=raw is Dictionary and String(raw.get("location",""))=="company"
 var opened:bool=host.campaign_safe_open()
 if not initialized:
  initialized=true;shown_open=opened
  Motion.snap(hinge_tracks,"safe",door,^"rotation:y",-1.72 if opened else 0.)
 elif opened!=shown_open:
  shown_open=opened
  hinge=Motion.travel(hinge_tracks,"safe",self,door,^"rotation:y",-1.72 if opened else 0.,.62)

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

func _puzzle_case()->void:
 # Real fitted carrying case: two wood shells, recessed lid and seam.
 var edge:=Paint.get_material(&"old_wood",1)
 var dark_wood:StandardMaterial3D=wood.duplicate()
 dark_wood.albedo_color=Color("#654332")
 _box(kit,"Hardwood case body",Vector3(.452,.376,.064),Vector3(0,-.008,-.004),wood,.010)
 _box(kit,"Recessed perimeter joint",Vector3(.449,.373,.007),Vector3(0,-.008,.031),dark_wood,.002)
 _box(kit,"Fitted hardwood lid",Vector3(.452,.376,.032),Vector3(0,-.008,.052),wood,.009)
 _box(kit,"Recessed central lid panel",Vector3(.419,.342,.006),Vector3(0,-.008,.067),edge,.002)
 _decor(kit,"Printed Fifteen lid",Vector2(.398,.321),Vector3(0,-.008,.0703),_puzzle_art())
 for x:float in [-.145,.145]:
  _box(kit,"Brass upper hinge leaf",Vector3(.055,.023,.012),Vector3(x,.174,.057),brass,.003)
  _box(kit,"Brass lower hinge leaf",Vector3(.055,.018,.012),Vector3(x,.174,.016),brass,.003)
  _box(kit,"Case hinge barrel",Vector3(.052,.013,.013),Vector3(x,.183,.034),brass,.004)
  _box(kit,"Case clasp backing",Vector3(.040,.034,.010),Vector3(x,-.171,.073),brass,.004)
  _box(kit,"Clasp hook",Vector3(.023,.037,.014),Vector3(x,-.185,.071),rim,.003)
  _box(kit,"Latch lever",Vector3(.025,.013,.018),Vector3(x,-.177,.081),brass,.003)
 _box(kit,"Leather carrying grip",Vector3(.090,.017,.024),Vector3(0,-.173,.082),Paint.get_material(&"leather",1),.006)
 for x:float in [-.045,.045]:_box(kit,"Grip anchor",Vector3(.018,.022,.015),Vector3(x,-.17,.078),brass,.003)

func _card_packet()->void:
 # Wide two-deck carton, with a fitted telescopic lid and kraft edge reveal.
 var card:=Paint.get_material(&"cardboard",1)
 var wrap:StandardMaterial3D=card.duplicate()
 wrap.albedo_color=Color("#e6d7ae")
 var red:StandardMaterial3D=card.duplicate()
 red.albedo_color=Color("#723b32")
 _box(kit,"Kraft two-deck carton body",Vector3(.330,.177,.128),Vector3(0,-.107,.010),wrap,.005)
 _box(kit,"Folded lid seam",Vector3(.333,.005,.131),Vector3(0,-.052,.010),red,.001)
 _box(kit,"Telescopic cardboard cap",Vector3(.337,.048,.134),Vector3(0,-.026,.010),wrap,.004)
 # Print wraps the front as ink and crosses no physical opening seam.
 _decor(kit,"Solitaire printed carton face",Vector2(.319,.140),Vector3(0,-.124,.0744),_cards_art())
 _decor(kit,"Printed cap band",Vector2(.321,.038),Vector3(0,-.026,.0774),_cap_art())
 for x:float in [-.158,.158]:
  _box(kit,"Folded carton edge",Vector3(.006,.17,.004),Vector3(x,-.107,.074),wrap,.001)

# Artwork is original vector ink on the surface, not floating UI or game tiles.
# One cached tiny texture per design; material stays naturally lit.
static var _printed_materials:Dictionary={}
func _decor(parent:Node3D,label:String,size:Vector2,at:Vector3,svg:String)->void:
 if not _printed_materials.has(label):
  var image:=Image.new()
  if image.load_svg_from_string(svg)!=OK:return
  image.generate_mipmaps()
  var m:=StandardMaterial3D.new();m.albedo_texture=ImageTexture.create_from_image(image)
  m.roughness=.86;m.metallic=0.;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
  _printed_materials[label]=m
 var node:=MeshInstance3D.new();node.name=label
 var mesh:=QuadMesh.new();mesh.size=size;node.mesh=mesh
 node.material_override=_printed_materials[label];node.position=at;parent.add_child(node)

func _puzzle_art()->String:
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="640" height="516" viewBox="0 0 640 516"><rect width="640" height="516" fill="#364b40"/><rect x="14" y="14" width="612" height="488" rx="8" fill="none" stroke="#cfb47d" stroke-width="8"/><rect x="28" y="28" width="584" height="460" rx="5" fill="none" stroke="#9c946a" stroke-width="2"/><path d="M37 110H603 M37 414H603" stroke="#ccb278" stroke-width="3"/><path d="M90 180l-42 64 42 64 42-64zM550 180l-42 64 42 64 42-64z" fill="#ad9d70"/><rect x="185" y="126" width="270" height="272" rx="10" fill="#251e1a" stroke="#daaf6e" stroke-width="7"/>'
 for row in 4:
  for col in 4:
   if row==3 and col==3:continue
   var x:=199+col*63;var y:=140+row*63
   svg+='<rect x="%d" y="%d" width="56" height="56" rx="5" fill="%s" stroke="#543e2e" stroke-width="3"/><path d="M%d %dh43" stroke="#e9ce95" stroke-width="3"/>'%[x,y,["#bd8b52","#c49c64","#d1b07b"][(row+col)%3],x+6,y+5]
   # Engraved-like marks are printed only, deliberately not playable tiles.
   svg+='<circle cx="%d" cy="%d" r="4" fill="#50392c"/>'%[x+28,y+28]
 # All words are paths in the same UV texture as the art; no separate labels.
 svg+=_ink_words("ПЯТНАШКИ",320.,40.,52.,"#f1dfb3",.80)
 svg+=_ink_words("ЛОГИЧЕСКАЯ ИГРА",320.,441.,23.,"#f1dfb3",.64)
 return svg+'</svg>'

func _cards_art()->String:
 return '<svg xmlns="http://www.w3.org/2000/svg" width="640" height="280" viewBox="0 0 640 280"><rect width="640" height="280" fill="#723b32"/><rect x="10" y="10" width="620" height="260" rx="9" fill="#ced2aa" stroke="#f0d7a2" stroke-width="7"/><path d="M20 220H620V265H20Z" fill="#435849"/><g transform="translate(220 115) rotate(-17)"><rect x="-49" y="-75" width="98" height="150" rx="7" fill="#f3e5c4" stroke="#624e3c" stroke-width="4"/><path d="M0 -37C-16 -57 -40 -37 -26 -12L0 19 26 -12C40 -37 16 -57 0 -37Z" fill="#9d3932"/></g><g transform="translate(315 100) rotate(-3)"><rect x="-49" y="-75" width="98" height="150" rx="7" fill="#f3e5c4" stroke="#624e3c" stroke-width="4"/><path d="M0 -46C-20 -17 -38 -3 -20 12C-8 21 -3 8 0 5C3 8 8 21 20 12C38 -3 20 -17 0 -46ZM-7 8L-16 31H16L7 8Z" fill="#27352e"/></g><g transform="translate(413 114) rotate(14)"><rect x="-49" y="-75" width="98" height="150" rx="7" fill="#f3e5c4" stroke="#624e3c" stroke-width="4"/><path d="M0 -45L29 0 0 45 -29 0Z" fill="#a83c31"/></g><path d="M75 60L113 110 75 160 37 110Z M565 60L603 110 565 160 527 110Z" fill="#723b32"/><path d="M80 89C57 64 42 90 55 108L80 140 105 108C118 90 103 64 80 89Z" fill="#e1cda4"/><path d="M565 82C548 100 525 119 543 128Q555 135 565 118Q575 135 587 128C605 119 582 100 565 82ZM558 123L551 141H579L572 123Z" fill="#e1cda4"/>'+_ink_words("2 × 52  ·  ИГРАЛЬНЫЕ КАРТЫ",320.,233.,19.,"#f7e6be",.72)+'</svg>'

func _cap_art()->String:
 return '<svg xmlns="http://www.w3.org/2000/svg" width="640" height="76"><rect width="640" height="76" fill="#435849"/><path d="M0 5H640M0 71H640" stroke="#cdb482" stroke-width="5"/><path d="M26 38L42 15 58 38 42 61Z M582 38L598 15 614 38 598 61Z" fill="#cdb482"/>'+_ink_words("ПАСЬЯНС",320.,20.,36.,"#faeccb",.80)+'</svg>'

# Original monoline display face. Each path is ink inside the generated texture;
# cap-height, tracking and center alignment are dimensioned in UV coordinates.
func _ink_words(words:String,cx:float,top:float,height:float,tint:String,weight:float)->String:
 var glyphs:Dictionary={
  "А":"M0 8L2.5 0 5 8M1 5H4",
  "Г":"M0 8V0H5","Е":"M5 0H0V8H5M0 4H4",
  "И":"M0 0V8L5 0V8","К":"M0 0V8M5 0L0 4 5 8",
  "Л":"M0 8L2 0H5V8","Н":"M0 0V8M5 0V8M0 4H5",
  "О":"M2.5 0C0.7 0 0 1.2 0 3V5C0 6.8 .7 8 2.5 8S5 6.8 5 5V3C5 1.2 4.3 0 2.5 0Z",
  "П":"M0 8V0H5V8","Р":"M0 8V0H2.8C5.7 0 5.7 4.2 2.8 4.2H0",
  "С":"M5 1.2C3.6 -.4 0 -.3 0 3V5C0 8.3 3.6 8.4 5 6.8",
  "Т":"M0 0H5M2.5 0V8","Ч":"M0 0V3C0 5 3 5.2 5 4V0M5 4V8",
  "Ш":"M0 0V8H5V0M2.5 0V8",
  "Ы":"M0 0V8H1.5C4 8 4 4 1.5 4H0M5 0V8",
  "Ь":"M0 0V8H2.8C5.7 8 5.7 4 2.8 4H0",
  "Я":"M5 8V0H2.2C-.7 0 -.7 4 2.2 4H5M2.5 4L0 8",
  "2":"M0 1C2 -1 5 -.2 5 2C5 4 0 6 0 8H5",
  "5":"M5 0H0V3.8H2.8C5.9 3.8 5.9 8 2.8 8H0",
  "×":"M.5 2L4.5 6M4.5 2L.5 6","·":"M2.5 4h.1"
 }
 var scale_factor:=height/8.
 var width:=0.
 for ch in words:width+=3.8 if ch==" " else 6.65
 width=maxf(0.,width-1.65)*scale_factor
 var x:=cx-width*.5
 var svg:='<g fill="none" stroke="%s" stroke-width="%.3f" stroke-linecap="round" stroke-linejoin="round">'%[tint,weight]
 for ch in words:
  if glyphs.has(ch):
   svg+='<path d="%s" transform="translate(%.3f %.3f) scale(%.4f)"/>'%[glyphs[ch],x,top,scale_factor]
  x+=(3.8 if ch==" " else 6.65)*scale_factor
 return svg+"</g>"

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
