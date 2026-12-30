extends SceneTree
const P=preload("res://scripts/nightshift/art/materials/paint.gd")
const E=preload("res://scripts/nightshift/art/environment/environment_art.gd")
const I=preload("res://scripts/jobs/guard_room_isolation.gd")
const F=preload("res://scripts/nightshift/art/minigames_ui/felt.gd")
func _initialize()->void:
 var bad=0;var floor_tri=0;var wall_surfaces=0
 var scene=load("res://assets/jobs/guard/keeper-shell-r11.glb").instantiate()
 root.add_child(scene)
 I.split(scene)
 E._existing(scene,null)
 for n:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
  if n.mesh==null:continue
  for i:int in range(n.mesh.get_surface_count()):
   var mat=n.get_active_material(i)
   if mat.resource_name.begins_with("NS/finish/cabin_floor/"):
    floor_tri+=n.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
   elif mat.resource_name.begins_with("NS/finish/cabin_wall/"):wall_surfaces+=1
 if floor_tri!=744 or wall_surfaces<=0:bad+=1
 for role:StringName in [&"cabin_wall",&"cabin_floor",&"desk_chestnut"]:
  for v:int in range(3):
   var m=P.finish(role,v,false)
   if m.albedo_texture==null or not m.albedo_texture.resource_path.contains(str(role)) or not m.roughness_texture.resource_path.contains(str(role)):bad+=1
 var felt:=F.material()
 if felt.albedo_texture==null or felt.normal_scale<.05:bad+=1
 print("R8 mapped floor triangles ",floor_tri," shell wall surfaces ",wall_surfaces," errors ",bad)
 scene.free()
 quit(0 if bad==0 else 1)
