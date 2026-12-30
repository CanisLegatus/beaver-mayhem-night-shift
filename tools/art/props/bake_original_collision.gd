extends SceneTree
# Run against unchanged release imports. Visual sculpt must not move any physical collision.
func _init()->void:
 var dir:=OS.get_environment("PROP_SHAPE_OUT")
 var files:=["assets/jobs/guard/supply/workshop-r13.glb","assets/jobs/guard/keeper-glazed-mug.glb","assets/jobs/guard/keeper-enamel-kettle.glb","assets/jobs/guard/flashlight-r29.glb"]
 DirAccess.make_dir_recursive_absolute(dir)
 for file:String in files:
  var sc:=load("res://"+file) as PackedScene
  var node:=sc.instantiate()
  var meshes=node.find_children("*","MeshInstance3D",true,false)
  if node is MeshInstance3D:meshes.push_front(node)
  for mi:MeshInstance3D in meshes:
   var shape:=mi.mesh.create_trimesh_shape()
   shape.backface_collision=true
   var key:=file.get_file().get_basename()+"-"+str(mi.name).validate_filename()
   var err:=ResourceSaver.save(shape,dir+"/"+key+".res",ResourceSaver.FLAG_COMPRESS)
   assert(err==OK)
   print(key,": ",shape.get_faces().size()/3)
  node.free()
 quit()
