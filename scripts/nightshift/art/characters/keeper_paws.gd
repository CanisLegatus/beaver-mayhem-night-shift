extends RefCounted
## Only the five identified hero skin/sleeve surfaces; no controller, room or equipment mutations.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const PAL={
 &"paw":["#BE7942",0.79],
 &"fur":["#AA6238",0.88],
 &"claw":["#614935",0.65],
 &"cuff":["#496271",0.84],
 &"sleeve":["#203952",0.9],
}
static var _pigments:Dictionary={}

static func dress_first_person(model:Node3D)->void:
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not mesh.mesh:continue
  for i in mesh.mesh.get_surface_count():
   var original:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
   if original==null or not PAL.has(original.resource_name):continue
   var key:=original.resource_name
   if not _pigments.has(key):
    var m:=original.duplicate() as StandardMaterial3D
    var library=Paint.get_material(&"fabric" if key in ["sleeve","cuff"] else &"fur")
    m.albedo_color=Color(PAL[key][0]);m.roughness=PAL[key][1]
    if library and key in ["sleeve","cuff"]:
     m.detail_enabled=true;m.detail_albedo=library.albedo_texture;m.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
    _pigments[key]=m
   mesh.set_surface_override_material(i,_pigments[key])
