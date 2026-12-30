extends SceneTree
const Felt=preload("res://scripts/nightshift/art/minigames_ui/felt.gd")
func _initialize():
 var dressing=load("res://assets/jobs/guard/keeper-furnishings-r11.glb").instantiate()
 Felt.apply(dressing)
 var matches:=0
 for mesh:MeshInstance3D in dressing.find_children("*","MeshInstance3D",true,false):
  for i in mesh.mesh.get_surface_count():
   var source:=mesh.mesh.surface_get_material(i)
   if source and source.resource_name in ["Wool card cloth","Wool rolled binding"]:
    var m=mesh.get_surface_override_material(i)
    print("MATCH ",mesh.name," ",source.resource_name," => ",m.resource_name if m else "missing")
    if m and m.albedo_texture==Felt.COLOR_MAP:matches+=1
 dressing.free()
 print("FELT surfaces ",matches)
 quit(0 if matches==2 else 1)
