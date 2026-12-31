extends RefCounted
## QA-only entry through actual New Shift → apartment door → mounted watch.
## Software GL can skip drawing 3D during the real warm-state sequence only in
## graphics fixture tests; final native chapter exercises real GPU submission.
static func enter(tree:SceneTree,g:Control,skip_3d_for_fixture:=false)->Control:
 var deadline:=Time.get_ticks_msec()+15000
 while (g.mode!="apartment" or not is_instance_valid(g.home_room)) and Time.get_ticks_msec()<deadline:await tree.process_frame
 if g.mode!="apartment" or not is_instance_valid(g.home_room):return null
 var apt=g.home_room
 apt.body.position=Vector3(-.84,0.,4.57);apt.yaw=PI;apt.pitch=0.;apt._apply_look()
 await tree.physics_frame
 if not apt.interact():return null
 deadline=Time.get_ticks_msec()+60000
 while not is_instance_valid(g.table) and Time.get_ticks_msec()<deadline:await tree.process_frame
 if not is_instance_valid(g.table):return null
 var t:Control=g.table
 if skip_3d_for_fixture and DisplayServer.get_name()!="headless":t.viewport.disable_3d=true
 deadline=Time.get_ticks_msec()+240000
 while (g.mode!="shift" or t.has_meta("guard_warming")) and Time.get_ticks_msec()<deadline:await tree.process_frame
 if skip_3d_for_fixture and DisplayServer.get_name()!="headless":
  t.viewport.disable_3d=false;t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 return t if g.mode=="shift" and not t.has_meta("guard_warming") else null
