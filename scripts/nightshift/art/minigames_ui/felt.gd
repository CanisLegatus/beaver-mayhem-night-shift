extends RefCounted
## Muted emerald cloth with visible heathered nap. The old geometry, edges
## and interaction projections are kept exactly; shading has no emission.
const COLOR_MAP=preload("res://assets/nightshift/art/minigames_ui/table_felt.png")
const NORMAL_MAP=preload("res://assets/nightshift/art/minigames_ui/table_felt_normal.png")
static var _cloth:StandardMaterial3D
static var _binding:StandardMaterial3D
static func material(edge:=false)->StandardMaterial3D:
 if _cloth==null:
  _cloth=StandardMaterial3D.new();_cloth.resource_name="NightShift wool felt"
  _cloth.albedo_texture=COLOR_MAP;_cloth.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  _cloth.roughness=.97;_cloth.metallic_specular=.08
  _cloth.uv1_triplanar=true;_cloth.uv1_scale=Vector3.ONE*2.7
  _cloth.normal_enabled=true;_cloth.normal_texture=NORMAL_MAP;_cloth.normal_scale=.022
  _binding=_cloth.duplicate() as StandardMaterial3D
  _binding.albedo_color=Color("#b1c2a8");_binding.resource_name="NightShift rolled wool binding"
 return _binding if edge else _cloth
static func apply(root:Node3D)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if not mesh.mesh:continue
  for i in mesh.mesh.get_surface_count():
   var src:=mesh.mesh.surface_get_material(i)
   if not src:continue
   if src.resource_name=="Wool card cloth":mesh.set_surface_override_material(i,material())
   elif src.resource_name=="Wool rolled binding":mesh.set_surface_override_material(i,material(true))
