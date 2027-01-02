extends SceneTree
# Root profile lifecycle, actual technical menu and cold continuation. The
# full physical prologue and first paid watch are in the packed boot probe.
const Game=preload("res://scripts/nightshift/root.gd")
const P=preload("res://scripts/nightshift/prologue.gd")
var checks:=0
var failed:=0
var path:="user://prologue-resume-%d.dat"%Time.get_ticks_usec()
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failed+=1;printerr("FAIL PROLOGUE_RESUME ",label)
 else:print("PASS PROLOGUE_RESUME ",label)
 return ok
func wait_for(pred:Callable,ms:=60000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func _test()->void:
 root.size=Vector2i(1200,540)
 var g=Game.new();g.save_path=path;root.add_child(g);await process_frame
 g.saving_allowed=true;g.profile_started=true;g.money=746;g.serial=2;g.completed=1;g.campaign_day=2
 g.save_local();g.show_menu()
 var before:Dictionary=g.snapshot()
 var bytes:=FileAccess.get_file_as_bytes(path)
 g.menu.find_child("TechnicalMenu",true,false).pressed.emit()
 var button=g.menu.find_child("TestDay0",true,false)
 if not ck(is_instance_valid(button),"Day 0 is a real test menu item"):quit(1);return
 button.pressed.emit()
 if not ck(await wait_for(func():return g.mode=="apartment"),"test opens actual warmed apartment"):quit(1);return
 ck(g.technical_day==-1 and g.prologue_state==P.fresh() and g.campaign_day==1,"technical profile has its own Day 0")
 ck(g.pause_hud.test_badge.text=="ТЕСТ · ДЕНЬ 0","correct test HUD (not paid shift)")
 g.save_local();ck(FileAccess.get_file_as_bytes(path)==bytes,"test cannot overwrite ordinary save")
 g.pause_hud.pause_button.pressed.emit()
 ck(paused,"actual Day 0 pause works")
 g.pause_hud.menu_button.pressed.emit()
 if not ck(await wait_for(func():return g.mode=="menu" and not paused),"technical exit returns to ordinary menu"):quit(1);return
 ck(g.snapshot()==before and FileAccess.get_file_as_bytes(path)==bytes,"normal progress and disk bytes identical")
 g.menu.find_child("NewGame",true,false).pressed.emit()
 g.menu.find_child("ConfirmNewGame",true,false).pressed.emit()
 if not ck(await wait_for(func():return g.mode=="apartment"),"confirmed New Game enters Day 0"):quit(1);return
 ck(g.serial==0 and g.completed==0 and g.money==250 and g.home_room.story.in_bed,"fresh profile, nobody has worked a shift")
 if not ck(await wait_for(func():return g.home_room.story.pose_mode.is_empty()),"waking animation finishes"):quit(1);return
 ck(g.home_room.interact(),"real stand action")
 if not ck(await wait_for(func():return g.prologue_state.phase=="unread" and not g.home_room.story.camera_owned()),"standing checkpoint saved"):quit(1);return
 g.pause_hud.pause_button.pressed.emit();g.pause_hud.menu_button.pressed.emit()
 if not ck(await wait_for(func():return g.mode=="menu"),"leave apartment to title normally"):quit(1);return
 ck(g.menu._continue.text=="Продолжить историю" and not g.menu._continue.disabled and not g.menu._new.visible,"continue story visible; cannot skip via New Shift")
 var phase_before:Dictionary=g.prologue_state.duplicate(true)
 g.saving_allowed=false;g.queue_free();await process_frame;await process_frame
 var cold=Game.new();cold.save_path=path;cold.restore_local();cold.saving_allowed=false
 root.add_child(cold);await process_frame
 ck(cold.prologue_state==phase_before,"cold load restores exact durable chapter and hour")
 cold.menu._continue.pressed.emit()
 if not ck(await wait_for(func():return cold.mode=="apartment"),"Continue Story reopens warmed room"):quit(1);return
 ck(cold.home_room.prologue_state.phase=="unread" and not cold.home_room.story.in_bed and not cold.home_room.story.can_leave(),"letter pending; no replay of wake or unlock")
 cold.queue_free();await process_frame;DirAccess.remove_absolute(path)
 print("PROLOGUE_RESUME ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
