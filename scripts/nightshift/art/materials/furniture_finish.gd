extends RefCounted
## Only the wooden surfaces of the authored guard desk/cabinet/furniture.
## Leave leather, cloth, print, trim hardware and paper unchanged.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const FAMILIES:Dictionary={
 "Hand-oiled furniture": [&"lacquered_wood",0,Color.WHITE],
 "Worn leather": [&"leather",1,Color(.80,.77,.71)],
 "Warm timber edging": [&"old_wood",1,Color(1.0,1.0,1.0)],
 "Dark old wood": [&"old_wood",2,Color(.66,.62,.58)]
}
static var _cache:Dictionary={}
static func apply(root:Node3D)->int:
 var changed:=0
 for n:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if not String(n.name).begins_with("keeper-furnishings-r11") or n.mesh==null:continue
  for i:int in range(n.mesh.get_surface_count()):
   var src:=n.get_active_material(i) as StandardMaterial3D
   if src==null or not FAMILIES.has(src.resource_name):continue
   if src.emission_enabled or src.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   # Only meshes with authored UVs: never add expensive triplanar sampling.
   if (n.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV)==0:continue
   var key:=src.resource_name
   if not _cache.has(key):
    var profile:Array=FAMILIES[key]
    var source:=Paint.finish(&"desk_chestnut",0,false) if key=="Hand-oiled furniture" else Paint.get_material(profile[0],profile[1],false)
    var m:=source.duplicate() as StandardMaterial3D
    m.resource_name="NS/furniture/"+key
    m.albedo_color*=profile[2]
    if key=="Worn leather":m.roughness=1.;m.metallic_specular=.18
    # Furniture uses authored UV0; preserve per-material scale/offset.
    m.uv1_scale=src.uv1_scale
    m.uv1_offset=src.uv1_offset
    _cache[key]=m
   n.set_surface_override_material(i,_cache[key])
   changed+=1
 return changed
