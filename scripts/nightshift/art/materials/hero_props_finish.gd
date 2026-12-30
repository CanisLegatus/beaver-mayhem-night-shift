extends RefCounted
## Shared PBR visual finishes for original physical hero props. UVs baked offline.
## No physics, transforms, interactive state, LEDs, lettering or glass touched.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const FAMILIES:Dictionary={
 &"kettle":{
  "Warm enamel":[&"ceramic",0,Color.WHITE],
  "Rubber":[&"rubber",2,Color(.70,.73,.77)],
  "Charcoal Bakelite":[&"rubber",2,Color(.83,.88,.90)],
  "Satin steel":[&"steel",1,Color.WHITE]},
 &"mug":{
  "Bare foot":[&"ceramic",1,Color(.63,.43,.32)],
  "Coffee glaze":[&"ceramic",1,Color.WHITE],
  "Celadon glaze":[&"ceramic",2,Color(.90,.97,.92)],
  "Inner ceramic":[&"ceramic",0,Color.WHITE]},
 &"utensils":{
  "Thermos green enamel":[&"painted_metal",0,Color.WHITE],
  "Soft polished stainless":[&"steel",2,Color(.88,.92,1.)],
  "Ivory cooked glaze":[&"ceramic",0,Color.WHITE],
  "Dark screw top":[&"rubber",2,Color(.78,.83,.88)],
  "Worn honey oak":[&"lacquered_wood",1,Color.WHITE]}
}
static var _cache:Dictionary={}
static func apply(root:Node3D,scope:StringName)->int:
 var changed:=0
 if not FAMILIES.has(scope):return changed
 var map:Dictionary=FAMILIES[scope]
 var meshes:Array[Node]=root.find_children("*","MeshInstance3D",true,false)
 if root is MeshInstance3D:meshes.push_front(root)
 for n:MeshInstance3D in meshes:
  if n.mesh==null:continue
  for i:int in range(n.mesh.get_surface_count()):
   var src:=n.get_active_material(i) as StandardMaterial3D
   if src==null or not map.has(src.resource_name) or src.emission_enabled or src.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   if (n.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV)==0:continue
   var key:=str(scope)+"/"+src.resource_name
   if not _cache.has(key):
    var profile:Array=map[src.resource_name]
    var mat:=Paint.get_material(profile[0],profile[1],false).duplicate() as StandardMaterial3D
    mat.resource_name="NS/hero/"+key
    mat.albedo_color*=profile[2]
    mat.uv1_scale=src.uv1_scale
    mat.uv1_offset=src.uv1_offset
    _cache[key]=mat
   n.set_surface_override_material(i,_cache[key])
   changed+=1
 return changed
