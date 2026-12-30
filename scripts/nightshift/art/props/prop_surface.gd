extends RefCounted
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const FAMILIES={
 &"held_prop":{"walnut":&"old_wood","honey":&"lacquered_wood","heartwood":&"lacquered_wood","patina":&"brass","nickel":&"steel","enamel":&"painted_metal","coal":&"rubber"},
 &"panel":{"enamel":&"painted_metal","body":&"steel","tunnel":&"rubber","brass":&"brass","rubber":&"rubber","graphite":&"plastic","lid":&"painted_metal","inside":&"steel"},
}
static var _non_uv={}
static func coat(n:MeshInstance3D,scope:StringName)->void:
 var family:Dictionary=FAMILIES[scope]
 for i in n.mesh.get_surface_count():
  var src:=n.mesh.surface_get_material(i) as StandardMaterial3D
  if src==null or not family.has(src.resource_name):continue
  var kind:StringName=family[src.resource_name]
  var variant:=1 if src.resource_name in ["honey","brass","enamel"] else 0
  var mat:=Paint.get_material(kind,variant,false)
  if scope==&"panel" and src.resource_name in ["enamel","lid"]:
   mat=Paint.finish(&"grey_enamel",variant,false)
  if (n.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV)==0:
   # Only for legacy packed surfaces with no UVs and only for the material classes used.
   var key:=mat.resource_name
   if not _non_uv.has(key):
    var m:=mat.duplicate() as StandardMaterial3D
    m.uv1_triplanar=true;m.uv1_triplanar_sharpness=4.;m.uv1_scale=Vector3.ONE*4.
    _non_uv[key]=m
   mat=_non_uv[key]
  n.set_surface_override_material(i,mat)
