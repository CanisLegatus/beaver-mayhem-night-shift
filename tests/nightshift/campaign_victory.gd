extends SceneTree
# Real Night Shift, physical Fifteen case and legal terminal action. The
# fixture sets a valid one-move position; no fake victory or stats mutation.
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Provider=preload("res://scripts/intellectual/mechanical/provider.gd")
const CardStats=preload("res://scripts/cards/shared/stats.gd")
const Stakes=preload("res://scripts/minigames/guard_durak_stake.gd")
const DurakRules=preload("res://scripts/minigames/guard_durak_rules.gd")
var wins:Array=[]
var failures:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,what:String)->bool:
 if not ok:failures+=1;printerr("FAIL "+what)
 else:print("OK "+what)
 return ok
func _run()->void:
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 g.saving_allowed=false
 await process_frame
 Store.ensure_collection(g.inventory.intellectual_games,"guard")
 var r=Store.at(g.inventory.intellectual_games,"guard","cabinet:fifteen")
 r.variant="4x4";r.state=Provider.new_game("fifteen","4x4",32);r.state.tiles=range(1,15)+[0,15];r.state.proof=[15];r.seed=32;r.recorded=false
 ck(Provider.validate(r.state),"valid one-move fixture")
 g.menu.start_requested.emit()
 for i in 12:await process_frame
 var t=g.table
 if not ck(is_instance_valid(t),"actual guard table"):quit(1);return
 var graphics:=DisplayServer.get_name()!="headless"
 if graphics:t.viewport.disable_3d=true
 var deadline:=Time.get_ticks_msec()+180000
 while t.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame
 if not ck(not t.has_meta("guard_warming"),"real watch warmup"):quit(1);return
 if graphics:
  t.viewport.disable_3d=false;t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 t.game_victory.connect(func(game,token,prize):wins.append([game,token,prize]))
 var head=t.head_look;var walk=head.walk
 _aim(t,head,walk,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 if not ck(head.tool=="checkin" and t.check_in(),"actual check-in"):quit(1);return
 var venue=t.intellectual_venue
 var target:Vector3=venue.targets()["int_slot_fifteen"][0]
 _aim(t,head,walk,target,Vector3(1.71,.032,-3.72))
 if not ck(head.tool=="int_slot_fifteen","physical case reticle"):quit(1);return
 head.primary.pressed.emit()
 for i in 3:await process_frame
 if not ck(venue.has_carry(),"case taken"):quit(1);return
 walk._reset_motion(Vector3(0,.032,-3.18));walk._set_outdoor(false);walk.sit()
 deadline=Time.get_ticks_msec()+8000
 while t.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
 head.refresh()
 if not ck(t.is_at_table() and head.tool=="int_place","physical desk on same scene"):quit(1);return
 head.primary.pressed.emit()
 deadline=Time.get_ticks_msec()+12000
 while (not is_instance_valid(venue.host) or not venue.host._ready_session or t.view_in_motion) and Time.get_ticks_msec()<deadline:await process_frame
 if not ck(is_instance_valid(venue.host) and venue.host._ready_session,"physical board host loaded"):quit(1);return
 var h=venue.host
 var move:Dictionary={}
 for a:Dictionary in h.provider.legal_actions(h.record.state,0):
  if a.type=="slide" and a.args==[15]:move=a
 if not ck(not move.is_empty() and h.action_requested(move),"actual final legal 15 slide"):quit(1);return
 deadline=Time.get_ticks_msec()+12000
 while h.busy() and Time.get_ticks_msec()<deadline:await process_frame
 if not ck(h.record.state.status=="won" and h.record.recorded and wins.size()==1 and wins[0][0]=="fifteen" and wins[0][2]==15,"single real Fifteen victory and prize"):quit(1);return
 var accent=t.get_node_or_null("VictoryAccent")
 if not ck(is_instance_valid(accent) and accent.mouse_filter==Control.MOUSE_FILTER_IGNORE,"non-blocking animated accent"):quit(1);return
 accent.age=.65;accent.queue_redraw()
 if graphics:
  t.toggle_guard_breaker("breaker_7");t.toggle_guard_breaker("breaker_8")
  t.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
  await RenderingServer.frame_post_draw
  await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  var out:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
  if not ck(img.save_png(out.path_join("01_fifteen_victory.png"))==OK,"actual native screenshot"):quit(1);return
 var prior:Dictionary=h.record.state.duplicate(true)
 t.close_guard_overlay()
 for i in 6:await process_frame
 deadline=Time.get_ticks_msec()+8000
 while t.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
 if not ck(venue.open_carried(),"re-open same solved board"):quit(1);return
 for i in 30:await process_frame
 ck(wins.size()==1 and venue.host.record.state==prior,"reopening solved board never double credits")
 # Central rule helper has the same supported statuses as actual stats.
 ck(CardStats.human_won({"state":{"status":"won"},"human_seat":0}),"solo terminal win")
 ck(not CardStats.human_won({"state":{"status":"playing"},"human_seat":0}),"unfinished is not victory")
 ck(not CardStats.human_won({"state":{"status":"lost"},"human_seat":0}),"loss not victory")
 # Zero-stake Durak retains replay and never invokes money transfer.
 var night={"seconds":0.0,"finished":false};var wallet=[100,0]
 var stake=Stakes.new()
 var change:=func(delta:int):
  wallet[1]+=1;wallet[0]+=delta;return true
 stake.setup(night,func():return wallet[0],change,true)
 ck(not stake.begin(5,42) and stake.begin(0,42),"practice forbids real stake, starts zero")
 var rules=DurakRules.new();ck(stake.restore(rules) and wallet==[100,0] and stake.amount()==0,"practice state persists without wallet transaction")
 print("NIGHTSHIFT_VICTORY_TEST ", "OK" if failures==0 else "FAIL", " count=",wins.size())
 g.queue_free();await process_frame;await process_frame;quit(int(failures>0))
func _aim(t,head,walk,target:Vector3,pos:Vector3)->void:
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
