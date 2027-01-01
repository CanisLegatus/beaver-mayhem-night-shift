extends SceneTree
## Offline visible mesh accounting, not phone FPS or GPU draw-call counters.
## Compare this same fixture across art revisions; full code boards are worst-case.
const P=preload("res://scripts/intellectual/logic/provider.gd")
const S=preload("res://scripts/intellectual/logic/surface.gd")
func _initialize()->void:_run.call_deferred()
func stats(s:Node)->Dictionary:
 var units:=0
 var triangles:=0
 var labels:=0
 var materials:Dictionary={}
 for node in s.find_children("*","VisualInstance3D",true,false):
  if not node.is_visible_in_tree():continue
  if node is Label3D:labels+=1;continue
  var mesh:Mesh
  var count:=1
  if node is MeshInstance3D:mesh=node.mesh
  elif node is MultiMeshInstance3D and node.multimesh!=null:
   mesh=node.multimesh.mesh
   count=node.multimesh.visible_instance_count if node.multimesh.visible_instance_count>=0 else node.multimesh.instance_count
  if mesh==null or count==0:continue
  units+=mesh.get_surface_count()
  for i in mesh.get_surface_count():
   var a:=mesh.surface_get_arrays(i)
   var indices:Variant=a[Mesh.ARRAY_INDEX]
   var verts:Variant=a[Mesh.ARRAY_VERTEX]
   triangles+=int((indices.size() if indices!=null and not indices.is_empty() else verts.size())/3)*count
   var mat:Material=node.material_override if node.material_override!=null else mesh.surface_get_material(i)
   if mat!=null:materials[mat.get_instance_id()]=true
 return {"surface_draw_units":units,"visible_triangles":triangles,"printed_labels":labels,"materials":materials.size()}
func _run()->void:
 var world:=Node3D.new();root.add_child(world)
 var cam:=Camera3D.new();world.add_child(cam);cam.position=Vector3(0,.86,.13);cam.look_at(Vector3.ZERO);cam.current=true
 for game:String in ["mastermind","lights_out"]:
  var variants:Array=["code4","code5","code6","setter","setter5","setter6"] if game=="mastermind" else ["4x4","5x5","6x6","7x7"]
  for variant:String in variants:
   var st:=P.new_game(game,variant,27)
   var surf:=S.new();world.add_child(surf);surf.setup(game,variant,Vector2(.48,.66) if game=="mastermind" else Vector2(.50,.50),cam);surf.show_view(P.view(st,0))
   await process_frame
   var fresh:=stats(surf)
   if game=="mastermind" and not variant.begins_with("setter"):
    var guess:Array=st.secret.map(func(c):return (int(c)+1)%int(st.colors))
    while st.status=="playing":
     for color:Variant in guess:st=P.apply_action(st,{"type":"peg","color":color}).state
     st=P.apply_action(st,{"type":"submit"}).state
    surf.show_view(P.view(st,0))
    await process_frame
   var later:=stats(surf)
   print("BUDGET ",variant," ",JSON.stringify({"initial":fresh,"finished":later,"created_parts":surf.created_parts}))
   world.remove_child(surf);surf.queue_free();await process_frame
 quit(0)
