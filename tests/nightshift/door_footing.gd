extends "res://tests/guard_render_capture_r23.gd"
## Production mount and close/reopen invariants for the front door's foundation.
## Optional native A/B: pass original=<absolute old GLB> capture=<directory>.
func ck(ok:bool,label:String)->void:
 comparisons+=1
 if not ok:failures+=1;printerr("FAIL DOOR_FOOTING ",label)

func footprint(mesh:MeshInstance3D)->Dictionary:
 var a:Array=mesh.mesh.surface_get_arrays(0)
 var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 var hits:=0
 for p in v:
  var q:=mesh.to_global(p)
  if q.x> -2.3825 and q.x< -1.6175 and q.z< -4.48 and q.z> -4.67 and q.y>.03 and q.y<.20:hits+=1
 return {"hits":hits,"triangles":ix.size()/3}

func _test()->void:
 var old_path:=""
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
  if arg.begins_with("original="):old_path=arg.trim_prefix("original=")
 root.size=Vector2i(960,432)
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),25,250.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await wait_frames(1)
 t.set_process(false);t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.head_look.walk._set_outdoor(true)
 var visual:=t.yard.get_node("NightShift_courtyard_slabs").find_child("*stone",true,false) as MeshInstance3D
 ck(is_instance_valid(visual),"actual mounted foundation sector")
 if not is_instance_valid(visual):quit(1);return
 var final_mesh:=visual.mesh
 var result:=footprint(visual)
 ck(result.hits==0,"no stone vertices intruding into closed leaf aperture")
 ck(result.triangles==132,"three remaining original panels")
 var hinge:Node3D=t.cozy.portals.front_door
 ck(hinge.position.is_equal_approx(Vector3(-2.39,0,-4.4)),"original authoritative pivot")
 ck(not t.cozy.portals.front_open(),"closed at arrival")
 var original_colliders=t.space.find_children("*","CollisionShape3D",true,false).size()
 n.seconds=0.;t.weather.plan.kind="clear";t.weather.observe(0.);t.power_grid.state.mask=0;t._sync_breaker_bank(true)
 t.viewport.size=Vector2i(960,432)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 pose(t,Vector3(-2.60,1.48,-5.50),Vector3(-2.06,.43,-4.47))
 if not old_path.is_empty():
  var document:=GLTFDocument.new();var state:=GLTFState.new()
  ck(document.append_from_file(old_path,state)==OK,"load original exact source GLB")
  var before:=document.generate_scene(state)
  if is_instance_valid(before):
   var prior:=before.find_child("*stone",true,false) as MeshInstance3D
   if is_instance_valid(prior):
    var old_mat:=visual.get_active_material(0)
    visual.mesh=prior.mesh;visual.set_surface_override_material(0,old_mat)
    var overlap:=footprint(visual)
    ck(overlap.hits>0 and overlap.triangles==176,"original protrusion reproduced")
    await capture(t,"door_before")
    visual.mesh=final_mesh;visual.set_surface_override_material(0,old_mat)
   else:ck(false,"original stone mesh")
   before.free()
 await capture(t,"door_after")
 ck(t.cozy.portals.toggle("front_door",Vector3(-2,0,-5.4)),"original open interaction")
 await create_timer(.6).timeout
 ck(t.cozy.portals.front_open() and hinge.rotation.y>1.6,"actual hinge fully opens")
 await capture(t,"door_open")
 ck(t.cozy.portals.toggle("front_door",Vector3(-2,0,-5.4)),"original close interaction")
 await create_timer(.6).timeout
 ck(not t.cozy.portals.front_open() and absf(hinge.rotation.y)<.01,"actual hinge closes again")
 ck(t.space.find_children("*","CollisionShape3D",true,false).size()==original_colliders,"no collider changes")
 print("DOOR_FOOTING ",comparisons-failures,"/",comparisons," ",result)
 t.sound.set_focused(false);host.queue_free();await wait_frames(2);quit(0 if failures==0 else 1)
