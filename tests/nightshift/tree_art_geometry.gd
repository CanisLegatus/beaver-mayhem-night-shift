extends SceneTree
# Static baked foliage contract; no native renderer required.
const Finish=preload("res://scripts/jobs/guard_yard_finish_r12.gd")
func _initialize()->void:
 var total:=0
 var fails:=0
 for key:String in Finish.BATCHES:
  var mesh:ArrayMesh=Finish.BATCHES[key]
  var a:Array=mesh.surface_get_arrays(0)
  var positions:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
  var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
  var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  var trunks:=0;var leaf:=0;var valid:=true
  for i in positions.size():
   if not positions[i].is_finite() or not normals[i].is_finite() or normals[i].length_squared()<.98:valid=false
   if absf(uv[i].x-4.)<.003:trunks+=1
   elif uv[i].x>.02 and uv[i].x<.99:leaf+=1
  if key!="R12 workshop gardens":
   valid=valid and ids.size()>1000 and trunks>0 and leaf>100 and mesh.get_aabb().size.y>3.
  else:valid=valid and trunks==0 and leaf>100
  for i in ids:
   if i<0 or i>=positions.size():valid=false;break
  total+=1
  if not valid:fails+=1;printerr("FAIL tree batch ",key," trunk/leaf ",trunks,"/",leaf," bounds ",mesh.get_aabb())
  print(key," vertices=",positions.size()," triangles=",(ids.size() if not ids.is_empty() else positions.size())/3," trunk/leaf verts=",trunks,"/",leaf)
 # Legacy visual mesh selectors do not mutate geometry, transforms, or colliders.
 var holder:=Node3D.new();var legacy:=MeshInstance3D.new()
 legacy.name="Test · bark";legacy.mesh=BoxMesh.new();holder.add_child(legacy)
 var body:=StaticBody3D.new();legacy.add_child(body)
 var original:=legacy.mesh
 Finish._hide_old_leaves(holder)
 total+=1
 if legacy.visible or legacy.mesh!=original or body.get_parent()!=legacy:fails+=1
 holder.free()
 print("TREE_ART_GEOMETRY ",total-fails,"/",total)
 quit(int(fails>0))
