extends SceneTree
const F=preload("res://scripts/nightshift/art/materials/hero_props_finish.gd")
func _initialize()->void:
 var bad=0;var total=0;var untouched=0;var authored=0
 var plans={"keeper-enamel-kettle":&"kettle","keeper-glazed-mug":&"mug","keeper-tea-utensils-r11":&"utensils"}
 for f in plans:
  var n:Node3D=load("res://assets/jobs/guard/"+f+".glb").instantiate()
  root.add_child(n)
  var before={}
  var meshes:Array[Node]=n.find_children("*","MeshInstance3D",true,false)
  if n is MeshInstance3D:meshes.push_front(n)
  for mesh:MeshInstance3D in meshes:
   for i in mesh.mesh.get_surface_count():
    before[[mesh,i]]=mesh.get_active_material(i)
  var changed=F.apply(n,plans[f]);total+=changed
  for k in before:
   var mesh:MeshInstance3D=k[0];var i:int=k[1];var m=mesh.get_active_material(i)
   if m!=before[k]:
    if not F.FAMILIES[plans[f]].has(before[k].resource_name) or not m.resource_name.begins_with("NS/hero/") or (mesh.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV)==0:bad+=1
   else:
    untouched+=1
    var native:=m as StandardMaterial3D
    if native!=null and native.albedo_texture!=null and native.roughness_texture!=null and (mesh.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_TEX_UV)!=0:authored+=1
  print(f,": ",changed," authored UV remap surfaces")
  n.free()
 print("Hero props material finish: ",total," changed, ",untouched," untouched, ",bad," unexpected")
 print("Native textured PBR surfaces: ",authored)
 quit(0 if total>=3 and authored>=9 and bad==0 else 1)
