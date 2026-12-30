extends RefCounted
## Low-cost diffuse contact attenuation. Never bakes direct lamp/sun illumination.
const SHADER=preload("res://scripts/nightshift/art/lighting/contact_shadow.gdshader")
static var _bag_mesh:PlaneMesh
static var _bag_mat:ShaderMaterial
static func attach_workshop(parent:Node3D)->void:
 var mat:=ShaderMaterial.new();mat.shader=SHADER
 mat.set_shader_parameter("baked_mask",preload("res://assets/nightshift/art/lighting/workshop_ao.png"))
 mat.set_shader_parameter("use_baked",true);mat.render_priority=1
 var mesh:=PlaneMesh.new();mesh.size=Vector2(1.95,3.25)
 _attach(parent,mesh,mat,Vector3(-5.22,.073,2.32),"NSWorkshopContactAO")
static func attach_sack(parent:Node3D)->void:
 if not _bag_mesh:
  _bag_mesh=PlaneMesh.new();_bag_mesh.size=Vector2(.58,.68)
  _bag_mat=ShaderMaterial.new();_bag_mat.shader=SHADER;_bag_mat.render_priority=1
 _attach(parent,_bag_mesh,_bag_mat,Vector3(0,.002,0),"NSSackContactAO")
static func _attach(parent:Node3D,mesh:PlaneMesh,mat:ShaderMaterial,at:Vector3,id:String)->void:
 var n:=MeshInstance3D.new();n.name=id;n.mesh=mesh;n.material_override=mat
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.position=at
 n.set_meta("guard_walk_collider",true) # already classified: presentation, no collision
 parent.add_child(n)
