extends SceneTree
const F=preload("res://scripts/nightshift/art/materials/workshop_finish.gd")
func _initialize()->void:
 var n:Node3D=load("res://assets/jobs/guard/supply/workshop-r13.glb").instantiate()
 root.add_child(n)
 var before={}
 for m:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  for i in m.mesh.get_surface_count():before[[m,i]]=m.get_active_material(i)
 var changed:=F.apply(n)
 var bad:=0;var untouched:=0
 for k in before:
  var after=k[0].get_active_material(k[1])
  if after==before[k]:untouched+=1
  elif not F.FAMILIES.has(before[k].resource_name) or not after.resource_name.begins_with("NS/workshop/"):bad+=1
 print("Workshop PBR: ",changed," authorized existing UV surfaces; ",untouched," untouched, ",bad," unexpected")
 n.free()
 quit(0 if changed==4 and bad==0 else 1)
