extends SceneTree
# All distinct portrait identities from the existing chess/go/dealer rosters.
const Seats=preload("res://scripts/nightshift/art/minigames_ui/seated_opponent.gd")
const Bench=preload("res://scripts/nightshift/art/minigames_ui/club_seat.gd")
func _initialize()->void:run.call_deferred()
func run()->void:
 var room:=Node3D.new();root.add_child(room)
 var matches:=0
 for id:int in [1,4,5,10,14,20]:
  var n=Seats.mount(room,id,Vector3(0,0,-1.69),1.12)
  await process_frame
  var meshes=n.find_children("*","MeshInstance3D",true,false)
  var skin:=n.actor.find_children("*","MeshInstance3D",true,false).front() as MeshInstance3D
  if n.find_children("*","Sprite3D",true,false).size()!=0 or meshes.is_empty() or n.rig.get_bone_count()!=18 or skin.skin==null:
   printerr("FAIL rig ",id);quit(1);return
  for i in skin.mesh.get_surface_count():
   var fmt=skin.mesh.surface_get_format(i)
   if (fmt&Mesh.ARRAY_FORMAT_BONES)==0 or (fmt&Mesh.ARRAY_FORMAT_WEIGHTS)==0:
    printerr("FAIL weights ",id);quit(1);return
  var pelvis:Vector3=n.rig.get_bone_pose_position(n.rig.find_bone("pelvis"))
  var head:Vector3=n.rig.get_bone_pose_position(n.rig.find_bone("head"))
  if pelvis.y>.60 or head.y<.95:
   printerr("FAIL seated pose ",id,pelvis,head);quit(1);return
  print("SEATED ID ",id," ",skin.mesh.get_surface_count()," surfaces, 18 weighted bones, ",meshes.size()," visual parts")
  matches+=1
  room.remove_child(n);n.queue_free()
 var bench:=Bench.mount(room,Vector3.ZERO)
 var pads=bench.find_children("Upholstered club cushion*","MeshInstance3D",true,false)
 if pads.size()!=4:printerr("FAIL cushions ",pads.size());quit(1);return
 print("SEATED identities ",matches,"/6; cushions ",pads.size(),"/4")
 room.queue_free();quit(0)
