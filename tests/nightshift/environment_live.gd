extends "res://tests/guard_render_capture_r23.gd"
## End-to-end mounted shift, manual or automatic capture through a real rendered SubViewport.
func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 root.size=Vector2i(640,360)
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),25,250.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 if DisplayServer.get_name()!="headless":t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
 n.seconds=345.
 t.attention.state.energy=1.;t.weather.observe(n.seconds)
 t.power_grid.state.mask=511;t._sync_breaker_bank(true)

 var mode:="before"
 if "after" in OS.get_cmdline_user_args():
  var env=preload("res://scripts/nightshift/art/environment/environment_art.gd")
  var fixtures:Dictionary={}
  for c:CollisionShape3D in t.space.find_children("*","CollisionShape3D",true,false):
   fixtures[c.get_instance_id()]=[c.global_transform,c.shape.get_rid(),c.disabled,c.get_parent().get_instance_id()]
  var count:=fixtures.size()
  env.mount(t);env.mount(t);mode="after"
  assert(t.space.find_children("*","CollisionShape3D",true,false).size()==count)
  for c:CollisionShape3D in t.space.find_children("*","CollisionShape3D",true,false):
   assert(fixtures[c.get_instance_id()]==[c.global_transform,c.shape.get_rid(),c.disabled,c.get_parent().get_instance_id()])
  for id:String in env.SECTORS:assert(t.yard.get_node_or_null("NightShift_"+id)!=null)
  for id:String in env.LODGE:assert(t.booth_roof.get_node_or_null("NightShift_"+id)!=null)
  var painted:=0;var original:=0
  for mesh:MeshInstance3D in t.space.find_children("*","MeshInstance3D",true,false):
   if mesh.mesh==null:continue
   var parent:=mesh.get_parent()
   while parent!=null and not str(parent.name).begins_with("NightShift_"):parent=parent.get_parent()
   if parent!=null:
    var material:=mesh.get_active_material(0)
    if material!=null and material.resource_name.begins_with("NS/"):painted+=1
    else:original+=1
  var blocks:int=0
  for block:Node3D in t.yard.residential_blocks:
   var trim:=block.get_node_or_null("NightShift_tenement_cornice") as Node3D
   assert(trim!=null)
   blocks+=1
  assert(blocks==2)
  print("R4 tenement attached to original residential blocks: ",blocks)
  var boards:=t.yard.get_node("NightShift_workshop_bay").find_child("workshop_bay teal",true,false) as MeshInstance3D
  assert(boards!=null)
  var board_m:=boards.get_active_material(0) as StandardMaterial3D
  assert(board_m.vertex_color_use_as_albedo)
  assert(board_m.resource_name=="NS/architecture/clapboard_vertex")
  var arrays:=boards.mesh.surface_get_arrays(0)
  var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  for j in range(0,indices.size(),3):
   assert((vertices[indices[j+1]]-vertices[indices[j]]).cross(vertices[indices[j+2]]-vertices[indices[j]]).length_squared()>1e-14)
  print("R5 clapboard: ",indices.size()/3," triangles, unique sheltered vertex palette, no degenerate triangles")
  assert(painted>20)
  print("ARCH_SECTORS_OK collision_shapes=",count," painted_surfaces=",painted," authored_accent_surfaces=",original)
 if DisplayServer.get_name()=="headless":host.queue_free();await wait_frames(2);quit();return
 Engine.time_scale=.00001
 t.viewport.size=Vector2i(850,460)
 t.power_grid.state.mask=511;t._sync_breaker_bank(true)
 for shot in [["workshop",Vector3(-3.31,1.52,2.52),Vector3(-5.96,.97,-.43)],["lodge",Vector3(2.0,1.63,-9.6),Vector3(.0,1.37,-3.95)],["front",Vector3(2.42,1.62,-8.2),Vector3(.0,1.4,-12.)]]:
  n.seconds=35.;t.weather.observe(n.seconds)
  var walk=t.head_look.walk
  walk._set_outdoor(true)
  pose(t,shot[1],shot[2]);await capture(t,mode+"_"+shot[0])
 Engine.time_scale=1.;host.queue_free();await wait_frames(2);quit()
