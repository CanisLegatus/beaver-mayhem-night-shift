extends "res://tests/guard_render_capture_r23.gd"
# Keep gameplay renderer, lights, materials, sky and imported art. No external post-processing.
# Same deterministic camera for baseline and candidate; writes no images on headless driver.
func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 if capture_dir=="" or DisplayServer.get_name()=="headless":
  printerr("Requires a real Godot display and capture=<output directory>");quit(2);return
 DirAccess.make_dir_recursive_absolute(capture_dir)
 root.size=Vector2i(1280,720)
 var hand:=Watch.create_shift(0,13)
 var n:Dictionary=hand.night
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh()
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 if not Context.checked_in(t):printerr("Check-in failed");quit(2);return
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
 t.power_grid.state.mask=511;t._sync_breaker_bank(true)
 var at:Vector3=t.supply.props.COURT_AT
 for row in [["day",35.],["evening",265.],["night",450.]]:
  n.seconds=row[1];t.weather.observe(n.seconds)
  var target:=at+Vector3(-5.87,.77,.72)
  pose(t,at+Vector3(-3.51,1.43,-1.21),target)
  t.camera.fov=61.
  await capture(t,"workshop_"+row[0])
 pose(t,Vector3(.32,1.55,-2.36),Vector3(-.2,.92,-4.05));t.camera.fov=67.
 await capture(t,"interior_props")
 host.queue_free();await wait_frames(1);quit(0)
