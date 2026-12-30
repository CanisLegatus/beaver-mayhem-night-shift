extends Node3D
## Actual imported, skinned model with the same anatomical rig used by the
## courier. Local-only pose and clothes; authoritative game AI never sees it.
const Source=preload("res://assets/jobs/guard/supply/courier_rebound.glb")
const Motion=preload("res://scripts/jobs/guard_courier_motion.gd")
const Joinery=preload("res://scripts/nightshift/art/minigames_ui/joinery.gd")
const Floral=preload("res://assets/nightshift/art/minigames_ui/resort_shirt.png")
static var _styled_meshes:Dictionary={}
static var _style_materials:Dictionary={}
var actor:Node3D
var rig:Skeleton3D
var movement:RefCounted
var style:=1
var time:=0.
var _base:=Vector3(0,-.30,0)
var _mouth:BoneAttachment3D
var _head_slot:BoneAttachment3D
var _chest_slot:BoneAttachment3D
var _table_height:=1.12

static func mount(parent:Node3D,id:int,where:Vector3,table_height:=1.12)->Node3D:
 var n:=new()
 n.name="Physical seated opponent %d"%id
 parent.add_child(n);n.position=where
 n.setup(id,table_height)
 return n

func setup(id:int,table_height:float)->void:
 style=id;_table_height=table_height
 actor=Source.instantiate() as Node3D;add_child(actor)
 actor.scale=Vector3.ONE*1.27;actor.rotation.y=-PI*.5
 rig=actor.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
 movement=Motion.new();movement.setup(rig)
 var model:=actor.find_children("*","MeshInstance3D",true,false).front() as MeshInstance3D
 model.mesh=_styled_mesh(model.mesh,id)
 for i in model.mesh.get_surface_count():
  var source:=model.mesh.surface_get_material(i) as StandardMaterial3D
  if source:
   var mat:=_style_mat(source,id,source.resource_name)
   if mat!=source:model.set_surface_override_material(i,mat)
 # Cap, scarf, lapel, glasses and bow ties are true rig-mounted geometry.
 _head_slot=_slot("head")
 _chest_slot=_slot("chest")
 _mouth=_slot("head")
 _accessories()
 _pose()
 set_process(true)

static func _tint(id:int)->Color:
 match id:
  1:return Color("#af533b")
  4:return Color("#9b5140")
  5:return Color("#77664c")
  10:return Color("#45728a")
  14:return Color("#78628a")
  20:return Color("#28394f")
  _:return Color("#424e53")

static func _style_mat(source:StandardMaterial3D,id:int,label:String)->Material:
 if label in ["Weathered olive canvas","Slate reinforced textile","Khaki cotton twill","Charcoal ripstop","Stitches","Blackened brass fasteners"]:
  var key:="%d/%s"%[id,label]
  if _style_materials.has(key):return _style_materials[key]
  var m:=source.duplicate() as StandardMaterial3D
  if label=="Weathered olive canvas" and id==1:
   m.albedo_texture=Floral;m.albedo_color=Color.WHITE;m.roughness=.91
   m.uv1_scale=Vector3(2.5,2.5,1.)
  elif label=="Weathered olive canvas":
   m.albedo_color=_tint(id).lightened(.28)
  elif label=="Khaki cotton twill":
   m.albedo_color=Color("#62c1b6") if id==1 else _tint(id).lightened(.40)
  elif label=="Slate reinforced textile":
   m.albedo_color=_tint(id).lightened(.16)
  elif label=="Charcoal ripstop":
   m.albedo_color=Color("#b09c77") if id==1 else Color("#4b4c58")
  elif label=="Stitches":
   m.albedo_color=_tint(id).darkened(.35)
  elif label=="Blackened brass fasteners":
   m.albedo_color=Color("#dbb76b") if id in [14,20] else Color("#997445")
  _style_materials[key]=m
  return m
 return source

static func _styled_mesh(mesh:Mesh,id:int)->Mesh:
 var capless:=id in [4,5,14,20]
 if _styled_meshes.has(capless):return _styled_meshes[capless]
 var result:=ArrayMesh.new()
 for i in mesh.get_surface_count():
  var src:=mesh.surface_get_material(i) as StandardMaterial3D
  if src==null:continue
  var label:=src.resource_name
  if label in ["Reflective faded tape","Faded cream embroidery"]:continue
  # The cap shell is a separate material surface whose bounds are wholly
  # above the head. All fur, eyes, ears and weights remain untouched.
  if capless and label=="Khaki cotton twill":continue
  var arr:Array=mesh.surface_get_arrays(i)
  if capless and label in ["Stitches","Slate reinforced textile"]:
   # Keep seams on the jacket, remove only cap stitches. Preserve skin arrays.
   var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
   if not ids.is_empty():
    var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var keep:=PackedInt32Array()
    for k in range(0,ids.size(),3):
     if minf(v[ids[k]].y,minf(v[ids[k+1]].y,v[ids[k+2]].y))<1.62:
      keep.append(ids[k]);keep.append(ids[k+1]);keep.append(ids[k+2])
    if keep.is_empty():continue
    arr[Mesh.ARRAY_INDEX]=keep
  result.add_surface_from_arrays(mesh.surface_get_primitive_type(i),arr)
  result.surface_set_material(result.get_surface_count()-1,src)
 _styled_meshes[capless]=result
 return result

func _slot(id:String)->BoneAttachment3D:
 var n:=BoneAttachment3D.new();n.bone_name=id;rig.add_child(n);return n

func _part(parent:BoneAttachment3D,where:Vector3,mesh:Mesh,mat:Material,rot:=Vector3.ZERO)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat
 parent.add_child(n)
 var rest:=rig.get_bone_global_rest(rig.find_bone(parent.bone_name))
 n.position=rest.affine_inverse()*where
 n.basis=rest.basis.inverse()*Basis.from_euler(rot)
 return n

func _surface(color:Color,metal:=0.)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.metallic=metal;m.roughness=.83 if metal==0. else .37;return m

func _accessories()->void:
 var copper:=_surface(Color("#d4a759"),.60)
 var ivory:=_surface(Color("#ebe2c6"))
 if style in [10,14]:
  # True wire frames; no eye surfaces or avatar silhouettes covered.
  for z:float in [-.103,.103]:
   var ring:=TorusMesh.new();ring.inner_radius=.045;ring.outer_radius=.050;ring.rings=18;ring.ring_segments=7
   _part(_head_slot,Vector3(.108,1.565,z),ring,copper,Vector3(0,0,PI*.5))
  _part(_head_slot,Vector3(.112,1.565,0),Joinery.block(Vector3(.010,.012,.12)),copper)
 if style in [4,5]:
  var scarf:=_surface(Color("#9f372f") if style==4 else Color("#a18a62"))
  var collar:=TorusMesh.new();collar.inner_radius=.104;collar.outer_radius=.131;collar.rings=20;collar.ring_segments=10
  _part(_head_slot,Vector3(-.005,1.324,0),collar,scarf)
  var knot:=SphereMesh.new();knot.radius=.041;knot.height=.062;knot.radial_segments=12;knot.rings=6
  _part(_head_slot,Vector3(.165,1.316,-.015),knot,scarf)
  _part(_chest_slot,Vector3(.15,1.24,-.02),Joinery.block(Vector3(.019,.15,.062)),scarf,Vector3(.16,.11,.06))
 if style in [14,20]:
  var bow:=_surface(Color("#d1a353") if style==20 else Color("#9b5686"))
  for side in [-1,1]:
   _part(_chest_slot,Vector3(.172,1.307,.043*side),Joinery.block(Vector3(.035,.050,.080)),bow,Vector3(.27*side,0.,0.))
  _part(_chest_slot,Vector3(.190,1.306,0),Joinery.block(Vector3(.03,.036,.035)),copper)
  _part(_chest_slot,Vector3(.134,1.255,0),Joinery.block(Vector3(.018,.087,.07)),ivory)

func _pose()->void:
 var breath:=sin(time*1.4)*.009
 var turn:=sin(time*.55)*.055
 var d:=_base+Vector3.UP*breath
 movement._body(d,-.035,turn,.02)
 for side in ["L","R"]:
  var sign_:= -1. if side=="L" else 1.
  movement._leg(side,movement._at("thigh_"+side)+d,Vector3(.32,.063,sign_*.15),0.)
  movement._arm(side,Vector3(.30,_table_height/1.27-.015,sign_*.20))

func _process(dt:float)->void:
 time+=dt;_pose()

func mouth_position()->Vector3:
 if not is_instance_valid(_mouth):return position
 return to_local(_mouth.global_transform * (rig.get_bone_global_rest(rig.find_bone("head")).affine_inverse()*Vector3(.272,1.449,.015)))
