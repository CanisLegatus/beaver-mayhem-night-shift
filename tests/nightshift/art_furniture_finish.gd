extends SceneTree
const F=preload("res://scripts/nightshift/art/materials/furniture_finish.gd")
func _initialize()->void:
 var root_glb=load("res://assets/jobs/guard/keeper-furnishings-r11.glb").instantiate()
 root.add_child(root_glb)
 var originals={}
 for n:MeshInstance3D in root_glb.find_children("*","MeshInstance3D",true,false):
  for i in range(n.mesh.get_surface_count()):
   originals[[n,i]]=n.get_active_material(i)
 var changed=F.apply(root_glb)
 var untouched=0;var bad=0
 for key in originals:
  var n=key[0];var i=key[1]
  var before=originals[key];var after=n.get_active_material(i)
  if F.FAMILIES.has(before.resource_name) and after.resource_name.begins_with("NS/furniture/"):
   print("REMAPPED ",n.name," ",before.resource_name," => ",after.resource_name)
  elif before==after:untouched+=1
  else:bad+=1
 print("Furniture remap: ",changed," wood surfaces, untouched ",untouched,", unexpected ",bad)
 root_glb.queue_free()
 quit(0 if changed==4 and bad==0 else 1)
