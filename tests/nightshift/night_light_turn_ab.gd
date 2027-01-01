extends SceneTree
const Night=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var t
var game
var checks:=0
var bad:=0
var native:=false
var out:="user://night-light-ab"
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL NIGHT LIGHT ",msg)
func frame()->void:
 await process_frame
 if native:await RenderingServer.frame_post_draw
func _test()->void:
 native=DisplayServer.get_name()!="headless"
 if not native:printerr("Native renderer required");quit(2);return
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
 root.size=Vector2i(640,360)
 game=load("res://scenes/main.tscn").instantiate();game.saving_allowed=false;root.add_child(game);current_scene=game
 await process_frame
 if native:RenderingServer.render_loop_enabled=false
 game.shift=Night.create_shift(0,13);game.shift.night[Campaign.KEY]=Campaign.create(1)
 game._mount_shift(false);t=game.table
 var deadline:=Time.get_ticks_msec()+180000
 while t.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame
 check(not t.has_meta("guard_warming"),"mounted warmup logic")
 check(Context.checked_in(t),"actual checkin")
 var n:Dictionary=t.night
 n.raids=[];n.radio={};n.chatter=[]
 t.weather.plan.kind="clear";t.weather.plan.start=0.;t.weather.plan.end=0.;t.weather.plan.strikes=[];t.weather.plan.erase("scripted")
 var duration:=Night.duration(n);var profile:=int(n.get("clock_profile",0))
 n.seconds=Night.active_seconds_at_minutes(360.,duration,profile)
 for i in range(9):
  if t.power_grid.mask()&(1<<i):t.toggle_guard_breaker("breaker_"+str(i))
 t._sync_breaker_bank(true);t.weather.observe(n.seconds)
 var eye:=Vector3(.1,1.58,-2.4);var target:=Vector3(.2,.8,-4.2)
 var h=t.head_look;var w=h.walk
 w.active=true;w.suspended=false;w._reset_motion(Vector3(eye.x,0.,eye.z));w._set_outdoor(false);w._supervise_view()
 t.supply.props._sync_rear_environment()
 var p:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 h.looking=true;h.wanted=p;h._angles(p.basis);t.camera.transform=p;t.camera.fov=65.;h.refresh()
 t._refresh_environment()
 check(t.sunlight.light_energy==0. and not t.sunlight.visible,"real zero-energy sun hidden")
 print("AB POSE ",t.camera.transform," energy=",t.sunlight.light_energy," shadow=",t.sunlight.shadow_enabled," viewport=",t.viewport.size)
 paused=true
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 RenderingServer.render_loop_enabled=true
 # Real held spotlight moves with camera. The two matched sweeps force
 # each frame to submit the same new view (no synthetic disabling of shadows).
 t.toggle_flashlight()
 check(t.flashlight_on and t.flashlight.shadow_enabled,"real beam with original shadow mode")
 var v:SubViewport=t.viewport
 for old in [true,false,true]:
  t.sunlight.visible=old
  for i in [3,0,1,2,3,4,5,6,7]:
   var yaw:float=deg_to_rad(-30.+float(i)*9.)
   t.camera.transform=Transform3D(p.basis.rotated(Vector3.UP,yaw),p.origin)
   var start:=Time.get_ticks_usec()
   await frame()
   if i==3:continue
   print("TURN_AB ", old," ",i," ",JSON.stringify({"wall_ms":(Time.get_ticks_usec()-start)/1000.,"draws":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"visible_tris":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),"shadow_tris":v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}))
   if i==4:v.get_texture().get_image().save_png(out.path_join("turn_"+str(old)+".png"))
 t.sunlight.visible=false;t.release_flashlight();paused=false
 print("NIGHT LIGHT ",checks-bad,"/",checks)
 quit(int(bad>0))
