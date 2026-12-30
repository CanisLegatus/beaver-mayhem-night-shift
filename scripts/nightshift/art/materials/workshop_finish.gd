extends RefCounted
## Existing UV-bearing workshop meshes only. Preserve every unique silhouette,
## printed decal, optical glass/lens, spokes, brass edges and alternate bike color.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const FAMILIES:Dictionary={
 "Old oiled oak work surfaces":[&"lacquered_wood",1,Color(.94,.92,.89),.94],
 "Aged midnight teal bicycle lacquer":[&"painted_metal",0,Color(.92,1.,1.),.78],
 "Classic oxblood bicycle lacquer":[&"painted_metal",0,Color(.92,1.,1.),.78],
 "Old enameled workshop steel":[&"painted_metal",0,Color(.86,.99,.96),.84],
 "Worn saddle leather":[&"leather",1,Color(.83,.79,.72),.96],
 "Warm cream fender lacquer":[&"ceramic",0,Color.WHITE,1.0]
}
static var _cache:Dictionary={}
static func apply(root:Node3D)->int:
 var changed:=0
 for n:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if n.mesh==null:continue
  for i:int in range(n.mesh.get_surface_count()):
   var src:=n.get_active_material(i) as StandardMaterial3D
   if src==null or not FAMILIES.has(src.resource_name) or src.emission_enabled or src.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   if (n.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV)==0:continue
   var key:=src.resource_name
   if not _cache.has(key):
    var profile:Array=FAMILIES[key]
    var material:=Paint.get_material(profile[0],profile[1],false).duplicate() as StandardMaterial3D
    material.resource_name="NS/workshop/"+key
    material.albedo_color*=profile[2]
    material.roughness=profile[3]
    material.uv1_scale=src.uv1_scale
    material.uv1_offset=src.uv1_offset
    _cache[key]=material
   n.set_surface_override_material(i,_cache[key])
   changed+=1
 return changed
