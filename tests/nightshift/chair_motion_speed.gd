extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Tabletop=preload("res://scripts/systems/tabletop_interaction.gd")
var checks:=0;var bad:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL chair speed: ",label)
func _initialize()->void:_test.call_deferred()
func wait_motion(t:Control)->float:
 var elapsed:=0.
 while t.view_in_motion and elapsed<3.:
  await process_frame;elapsed+=root.get_process_delta_time()
 return elapsed
func _test()->void:
 root.size=Vector2i(960,540)
 var g=load("res://scenes/main.tscn").instantiate();g.saving_allowed=false;root.add_child(g);current_scene=g;await process_frame
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not is_instance_valid(t):quit(1);return
 check(Context.checked_in(t),"real guard shift and chair")
 var walk=t.head_look.walk
 check(not walk.active and t.is_at_table(),"initial seated state")
 walk.stand_up();var rise:=await wait_motion(t)
 check(is_equal_approx(Tabletop.SEAT_SPEED_SCALE,1.5) and absf(rise-1./1.5)<.065,"standing animation now 0.667s, measured %.3f"%rise)
 check(walk.active and not t.view_in_motion and absf(t.camera.fov-65.)<.1,"standing end pose and lens")
 check(walk.can_sit(),"same actual chair reachable")
 walk.sit();var sit:=await wait_motion(t)
 check(absf(sit-1.28/1.5)<.065,"sitting animation now 0.853s, measured %.3f"%sit)
 check(t.is_at_table() and not walk.active and not t.view_in_motion,"same physical table restored")
 t.dog_seat_foley_pending=true;t._shift_durak_camera(t.durak_transform);var dog:=await wait_motion(t)
 check(absf(dog-.42/1.5)<.065,"dog-table actual seating now 0.280s, measured %.3f"%dog)
 t.dog_seat_foley_pending=false;t._shift_durak_camera(t.dog_transform);var other:=await wait_motion(t)
 check(absf(other-.42)<.065,"non-seating view remains 0.420s, measured %.3f"%other)
 g.queue_free();await process_frame;print("CHAIR_MOTION_SPEED %d/%d"%[checks-bad,checks]);quit(0 if bad==0 else 1)
