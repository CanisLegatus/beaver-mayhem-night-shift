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
 if s.contains("standing seam zinc"):return "zinc"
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
   var role:StringName=&""
   var label:=String(mesh.name).to_lower()
   if key=="teal":role=&"gate_slate" if "gate" in label or "leaf" in label else &"fence_graphite"
   elif key=="green":role=&"service_olive" if name.to_lower().contains("olive") else &"service_green"
   elif key=="zinc":role=&"roof_zinc"
   if role!=&"":
    mesh.set_surface_override_material(i,Paint.finish(role,posmod(hash(name),3),true))
   else:
    var material_kind: StringName={"asphalt":&"asphalt","concrete":&"concrete","red":&"rusted_metal"}[key]
    mesh.set_surface_override_material(i,Paint.get_material(material_kind,1,true))
  mesh.set_meta("yard_r12_art",true)

static func _foliage()->ShaderMaterial:
 if foliage_material==null:
  foliage_material=ShaderMaterial.new()
  foliage_material.shader=preload("res://scripts/nightshift/art/minigames_ui/foliage.gdshader")
  foliage_material.set_shader_parameter("canopy_paint",preload("res://assets/nightshift/art/minigames_ui/canopy_paint.png"))
  foliage_material.set_shader_parameter("soil_paint",preload("res://assets/nightshift/art/materials/soil_color.png"))
 return foliage_material

static func _hide_old_leaves(root:Node)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var n:=String(mesh.name).to_lower()
  if n.ends_with("leaves") or n.ends_with("leaf2") or n.ends_with("leaf3") or n.ends_with("flower") or n.ends_with("yellowflower") or n.begins_with("batched distant desaturated tree") or n.ends_with("· bark") or n.ends_with("· barkwhite") or n=="batched distant tree bark":
   mesh.hide()

# Static sculpted vegetation is authored offline (tools/nightshift/art/bake_foliage.gd).
# These are local-space, region-sized batches, not quads or raster backgrounds.
const BATCHES={
 "R12 workshop gardens":preload("res://assets/nightshift/art/minigames_ui/r12_workshop_gardens.res"),
 "R12 front perimeter -1":preload("res://assets/nightshift/art/minigames_ui/r12_front_perimeter_-1.res"),
 "R12 front perimeter 1":preload("res://assets/nightshift/art/minigames_ui/r12_front_perimeter_1.res"),
 "R12 rear planted border -1":preload("res://assets/nightshift/art/minigames_ui/r12_rear_planted_border_-1.res"),
 "R12 rear planted border 1":preload("res://assets/nightshift/art/minigames_ui/r12_rear_planted_border_1.res"),
 "R12 district canopy -1":preload("res://assets/nightshift/art/minigames_ui/r12_district_canopy_-1.res"),
 "R12 district canopy 1":preload("res://assets/nightshift/art/minigames_ui/r12_district_canopy_1.res"),
 "R12 backdrop canopy":preload("res://assets/nightshift/art/minigames_ui/r12_backdrop_canopy.res"),
}
static func _add_batch(root:Node3D,label:String,limit:float)->void:
 var mesh:=MeshInstance3D.new();mesh.name=label+" leaves"
 mesh.mesh=BATCHES[label];mesh.material_override=_foliage()
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mesh.visibility_range_end=limit;mesh.visibility_range_end_margin=4.
 root.add_child(mesh)

static func front(root:Node3D)->void:
 if root.has_meta("ns_front_foliage"):return
 root.set_meta("ns_front_foliage",true)
 apply(root);_hide_old_leaves(root)
 for side in [-1,1]:_add_batch(root,"R12 front perimeter "+str(side),40.)

static func rear(props:Node)->void:
 var ext:=props.rear_extensions as Node3D
 if not is_instance_valid(ext) or ext.has_meta("r12_rear_foliage"):return
 for node:Node in [props.court,props.court_detail_model,props.court_backdrop_model,ext]:
  if is_instance_valid(node):apply(node);_hide_old_leaves(node)
 ext.set_meta("r12_rear_foliage",true)
 if is_instance_valid(props.court_detail_model):_add_batch(props.court_detail_model,"R12 workshop gardens",24.)
 for side in [-1,1]:_add_batch(ext,"R12 rear planted border "+str(side),35.)
 var b:=props.court_backdrop_model as Node3D
 if is_instance_valid(b):_add_batch(b,"R12 backdrop canopy",65.)

static func district(root:Node3D)->void:
 if root.has_meta("ns_district_foliage"):return
 root.set_meta("ns_district_foliage",true)
 apply(root);_hide_old_leaves(root)
 for side in [-1,1]:_add_batch(root,"R12 district canopy "+str(side),76.)
