extends SceneTree
# Offline-only compiler. Build all seven spatial batches with the same seeded
# authoring functions as the runtime fallback, never from a screenshot.
const Yard=preload("res://tools/nightshift/art/bake_foliage_geometry.gd")
class Rear:
 extends Node3D
 var rear_extensions:=Node3D.new()
 var court_backdrop_model:=Node3D.new()
 var court:=Node3D.new()
 var court_detail_model:=Node3D.new()
func _initialize()->void:
 var yard:=Node3D.new();var rear:=Rear.new();yard.add_child(rear)
 for part in [rear.rear_extensions,rear.court_backdrop_model,rear.court,rear.court_detail_model]:rear.add_child(part)
 var front:=Node3D.new();yard.add_child(front)
 var dist:=Node3D.new();yard.add_child(dist)
 var start:=Time.get_ticks_usec()
 Yard.front(front);Yard.rear(rear);Yard.district(dist)
 var elapsed:=Time.get_ticks_usec()-start
 var count:=0;var tris:=0;var failed:=false
 for n:MeshInstance3D in yard.find_children("*","MeshInstance3D",true,false):
  var basename:=str(n.name).replace(" leaves","").to_lower().replace(" ","_")
  var path:="res://assets/nightshift/art/minigames_ui/"+basename+".res"
  var e:=ResourceSaver.save(n.mesh,path,ResourceSaver.FLAG_COMPRESS)
  if e!=OK:failed=true;push_error("save "+path)
  var indices:int=n.mesh.surface_get_array_index_len(0)
  tris+=(indices if indices>0 else n.mesh.surface_get_array_len(0))/3;count+=1
 print("BAKED leaf batches=",count," tris=",tris," build_us=",elapsed)
 yard.free()
 quit(1 if failed or count!=8 else 0)
