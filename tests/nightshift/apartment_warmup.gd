extends SceneTree
# Native startup and return view exercise; headless additionally exercises
# the actual production guard exit dispatch with a completed-shift fixture.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Payroll=preload("res://scripts/jobs/guard_shift_ledger.gd")
var game:Control
var failed:=0
var checks:=0
var native:=false
func _initialize()->void:run.call_deferred()
func ck(ok:bool,message:String)->void:
 checks+=1
 if not ok:failed+=1
 print("APT_WARM ","PASS " if ok else "FAIL ",message)
func frames(n:=2)->void:
 for i in n:await process_frame
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func touch(p:Vector2,pressed:bool,index:=7)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=p;ev.index=index;ev.pressed=pressed;root.push_input(ev,true)
 await process_frame
func tap(button:Button)->void:
 var p:=button.get_global_rect().get_center()
 await touch(p,true);await touch(p,false)
func shot(name:String)->void:
 if not native:return
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 ck(img.save_png("res://apartment-warm-review/"+name+".png")==OK,"actual native "+name)
func verify_entry(hour:float,expected:Dictionary,label:String)->bool:
 if native:
  ck(game.mode=="apartment_warming" and is_instance_valid(game.active_loader),"opaque loader before "+label)
  ck(game.active_loader.heading=="Подготовка квартиры" and game.active_loader._caption.text=="Подготовка квартиры","actual apartment heading")
  if not await wait_for(func():return is_instance_valid(game.home_room) or game.mode=="apartment",45000):ck(false,"mounted apartment");return false
  var room:Control=game.home_room
  ck(room.preparing and not room.enabled and not is_instance_valid(game.pause_hud),"player locked during preparation")
  ck(room.elapsed==0. and not room.clock_audio.playing and not room.outside_audio.playing,"clock and ambience frozen")
  var start:Vector3=room.body.position
  var yaw:float=room.yaw
  await touch(Vector2(160,400),true,1)
  var drag:=InputEventScreenDrag.new();drag.index=1;drag.position=Vector2(160,340);drag.relative=Vector2(0,-60);root.push_input(drag,true)
  await process_frame
  await touch(Vector2(160,340),false,1)
  ck(room.body.position==start and room.yaw==yaw and not room.interact(),"real touch and interaction suppressed")
  if game.mode=="apartment_warming":await shot(label+"-loading")
 if not await wait_for(func():return game.mode=="apartment" and is_instance_valid(game.home_room),45000):ck(false,"warmup completed "+label);return false
 var r:Control=game.home_room
 var report:Dictionary=r.warmup_report
 ck(not r.preparing and r.enabled and not is_instance_valid(game.active_loader) and is_instance_valid(game.pause_hud),"exact apartment unlock and same HUD")
 ck(r.elapsed<.2 and absf(r._clock_hour()-hour)<.04,"starts at exact intended hour "+str(hour))
 ck(r.art.snapshot_layout()==expected,"saved fixture state survives all warm variants")
 ck(r.art.door_pivot.rotation.y==0.,"entrance leaf restored")
 ck(r.clock_audio.playing and r.room_audio.playing and r.outside_audio.playing,"ambience starts only on playable frame")
 ck(report.ready and int(report.audio_streams)>=18,"local recordings prepared")
 print("APT_WARM_REPORT ",JSON.stringify(report))
 if native:
  ck(report.drawn==11 and report.frames.size()==11 and report.frames[-1].name=="Первый кадр квартиры","11 genuine render passes, last is physical player view")
  ck(report.frames.all(func(v):return int(v.draw_calls)>0),"all actual render passes submit visible geometry")
  ck(r.viewport.render_target_update_mode==SubViewport.UPDATE_WHEN_VISIBLE,"real player viewport resumes ordinary render lifecycle")
 else:ck(report.headless and report.drawn==0,"headless accurately reports no GPU draws")
 await shot(label+"-first-playable")
 return true
func run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 native=DisplayServer.get_name()!="headless"
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://apartment-warm-review"))
 var guard_cover=load("res://scripts/nightshift/loading_screen.gd").new()
 root.add_child(guard_cover)
 ck(guard_cover.heading=="Подготовка смены" and guard_cover._caption.text=="Подготовка смены","guard loader default unchanged")
 guard_cover.queue_free();await process_frame
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false
 root.add_child(game);await frames(4)
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var start:Button=game.menu.find_child("NewShift",true,false)
 ck(is_instance_valid(start),"real public menu start button")
 await tap(start)
 var defaults={"doors":{"bedroom":true,"kitchen":true},"lights":{"bedroom":true,"entry":true,"kitchen":true}}
 if not await verify_entry(18.,defaults,"01-evening"):quit(1);return
 game.show_menu();await frames(3)
 var fixtures={"doors":{"bedroom":false,"kitchen":true},"lights":{"bedroom":true,"entry":false,"kitchen":false}}
 game.apartment_fixtures=fixtures.duplicate(true)
 if native:
  # Exact production return helper used by _guard_action("exit_shift").
  # Avoid the unrelated full guard GPU warm and 24-minute work cycle.
  game._show_apartment("dawn")
 else:
  # Real guard scene + actual leave_shift/dispatch checks. The receipt and
  # crossed gate are explicitly fixture values, not a simulated 24-minute shift.
  game.serial=1;game.shift=Watch.create_shift(13,13)
  var kit:String=game.inventory.grant_game_kit("cards52")
  game.inventory.place_game_kit(kit,"solo");game.shift.night.legacy_kit_id=kit
  game.continue_shift()
  if not await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table) and not game.table.has_meta("guard_warming"),20000):ck(false,"continued real guard scene");quit(1);return
  game.table.night[Payroll.KEY].checkout="receipt"
  game.table.head_look.walk.crossed_exit=true
  ck(game.table.leave_shift(),"actual guard exit dispatch accepted")
  ck(game.shift.is_empty(),"return has ended previous shift")
 if not await verify_entry(6.,fixtures,"02-dawn"):quit(1);return
 print("APT_WARM_CHECKS ",checks," FAIL ",failed)
 game.queue_free();await frames(2)
 quit(0 if failed==0 else 1)
