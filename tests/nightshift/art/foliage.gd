extends SceneTree
# Cold process includes deserialization; second attachment reuses packed resources.
class Rear:
 extends Node3D
 var rear_extensions:=Node3D.new()
 var court_backdrop_model:=Node3D.new()
 var court:=Node3D.new()
 var court_detail_model:=Node3D.new()
func _initialize()->void:
 var started:=Time.get_ticks_usec()
 var yard=load("res://scripts/jobs/guard_yard_finish_r12.gd")
 var loaded:=Time.get_ticks_usec()-started
 for run in 2:
  var holder:=Node3D.new();var rear:=Rear.new();holder.add_child(rear)
  for n in [rear.rear_extensions,rear.court_backdrop_model,rear.court,rear.court_detail_model]:rear.add_child(n)
  var front:=Node3D.new();holder.add_child(front)
  var district:=Node3D.new();holder.add_child(district)
  var start:=Time.get_ticks_usec()
  for repeat in 2:yard.front(front);yard.rear(rear);yard.district(district)
  var usec:=Time.get_ticks_usec()-start;var triangles:=0;var nodes:=holder.find_children("*","MeshInstance3D",true,false)
  for n:MeshInstance3D in nodes:
   if not n.visible or n.mesh.get_surface_count()!=1:quit(1);return
   triangles+=n.mesh.surface_get_array_len(0)/3
  print("FOLIAGE run=",run," cold_load_us=",loaded," attach_twice_us=",usec," batches=",nodes.size()," triangles=",triangles)
  if nodes.size()!=8 or triangles!=39279:quit(1);return
  holder.free()
 quit(0)
