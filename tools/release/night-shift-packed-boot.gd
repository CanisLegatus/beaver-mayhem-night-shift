extends SceneTree
# External probe (excluded from exported game); load exactly the project main
# scene from the packed settings and exercise the real front menu, not a lab.
func _initialize()->void:
 call_deferred("_probe")

func _probe()->void:
 var main_path=ProjectSettings.get_setting("application/run/main_scene")
 if main_path!="res://scenes/main.tscn":
  printerr("FAIL wrong packed main scene: ",main_path)
  quit(1)
  return
 var main:PackedScene=load(main_path)
 if main==null:
  printerr("FAIL packed main scene missing")
  quit(1)
  return
 var instance=main.instantiate()
 root.add_child(instance)
 current_scene=instance
 for i in 12:
  await process_frame
 var menu=instance.get("menu")
 if instance.get("mode")!="menu" or not is_instance_valid(menu) or not menu.is_visible_in_tree():
  printerr("FAIL packed production menu not visible")
  instance.queue_free()
  await process_frame
  quit(1)
  return
 # The standalone guard is reached through the actual public menu signal.
 # The legacy JobPage fixtures cannot catch a broken host/audio contract.
 if not _check(instance.sound.music_player.stream!=null and instance.sound.music_player.stream.get_length()>1.0,"packed menu recording"):
  quit(1);return
 if not _check(instance.sound.music_player.stream.loop,"menu recording loops"):
  quit(1);return
 menu.start_requested.emit()
 if not await _enter_watch(instance):quit(1);return
 var table=instance.get("table")
 if not _check(instance.mode=="shift" and is_instance_valid(table),"packed real shift mounts"):
  quit(1);return
 var s=table.get("sound")
 if not _check(is_instance_valid(s) and s._available(),"packed guard sound host available"):
  quit(1);return
 if not _check(not instance.sound.music_player.playing,"menu music stops in shift"):
  quit(1);return
 for bus in [&"Master",&"Music",&"SFX",&"Ambience",s.bed_bus,s.traffic_bus]:
  if not _check(AudioServer.get_bus_index(bus)>=0,"packed audio bus "+str(bus)):quit(1);return
 if not _check(s.beds.size()==3 and s.beds.all(func(b):return b.stream!=null and b.stream.get_length()>0.),"all three recorded ambience beds loaded"):
  quit(1);return
 s._process(.5)
 if not _check(s.beds.any(func(b):return b.playing and b.volume_db>-70.),"unmuted ambience actually playing"):
  quit(1);return
 s.card_contact()
 if not _check(s.cards.playing and s.cards.stream!=null,"card foley started"):
  quit(1);return
 var props=table.supply.props
 props.hinge_start("front_door",true,props.door.position,-8.)
 if not _check(props.hinge_voices["front_door"].playing and props.hinge_voices["front_door"].stream!=null,"door foley started"):
  quit(1);return
 props.play_interaction("breaker",Vector3.ZERO)
 if not _check(props.interaction_voices["breaker"].playing,"breaker foley started"):
  quit(1);return
 s.call_zhuchka(100.)
 if not _check(s.player_whistle.playing and s.whistle_count==1,"spatial whistle started"):
  quit(1);return
 instance.sound.muted=true
 s._process(.2)
 if not _check(not s._available() and not s.cards.playing and not s.player_whistle.playing and not s.beds.any(func(b):return b.playing),"mute gates and stops guard sound"):
  quit(1);return
 instance.sound.muted=false
 s._process(.5)
 if not _check(s._available() and s.beds.any(func(b):return b.playing),"unmute resumes ambience"):
  quit(1);return
 s.set_focused(false)
 if not _check(not s._available() and not s.beds.any(func(b):return b.playing),"focus loss stops ambience"):
  quit(1);return
 s.set_focused(true)
 s._process(.5)
 if not _check(s._available() and s.beds.any(func(b):return b.playing),"focus recovery resumes ambience"):
  quit(1);return
 var previous_bus:StringName=s.bed_bus
 instance.show_menu()
 for i in 4:
  await process_frame
 if not _check(instance.mode=="menu" and instance.sound.music_player.playing and AudioServer.get_bus_index(previous_bus)<0,"menu resumes and private watch bus freed"):
  quit(1);return
 print("NIGHT_SHIFT_PACKED_AUDIO_OK")
 # Actual buttons, not a bypass of the menu signals: a saved shift never
 # disables New Shift. Cancellation must leave the entire save untouched.
 var prior:Dictionary=instance.shift
 var prior_serial:int=instance.serial
 var prior_money:int=instance.money
 var prior_completed:int=instance.completed
 var prior_stock:Dictionary=instance.guard_stock
 var prior_cards:Dictionary=instance.card_games
 if not _check(not instance.menu._new.disabled and not instance.menu._continue.disabled,"both new and continue enabled with save"):
  quit(1);return
 instance.menu._new.pressed.emit()
 if not _check(instance.mode=="menu" and instance.menu._detail_open and is_same(instance.shift,prior),"restart confirmation preserves saved watch"):
  quit(1);return
 instance.menu.find_child("Back",true,false).pressed.emit()
 if not _check(not instance.menu._detail_open and is_same(instance.shift,prior) and instance.serial==prior_serial,"cancel leaves saved watch intact"):
  quit(1);return
 instance.menu._new.pressed.emit()
 instance.menu.find_child("ConfirmNewShift",true,false).pressed.emit()
 if not await _enter_watch(instance):quit(1);return
 if not _check(instance.mode=="shift" and is_instance_valid(instance.table) and not is_same(instance.shift,prior) and instance.serial==prior_serial+1,"confirmed new watch starts"):
  quit(1);return
 if not _check(instance.money==prior_money and instance.completed==prior_completed and is_same(instance.guard_stock,prior_stock) and is_same(instance.card_games,prior_cards),"new watch preserves persistent profile"):
  quit(1);return
 print("NIGHT_SHIFT_PACKED_NEW_SHIFT_OK")
 # The real HUD is anchored to the expanded viewport's right edge. Start
 # the clock via the actual check-in transaction, then press real buttons.
 root.size=Vector2i(1200,540)
 for i in 4:await process_frame
 var watch=instance.table
 var head=watch.head_look;var walk=head.walk
 walk._reset_motion(Vector3(-1.55,.032,-3.18))
 walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(watch.CHECKIN_TARGET-eye,Vector3.UP),eye)
 watch.camera.transform=pose
 head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
 if not _check(head.tool=="checkin" and watch.check_in(),"real check-in for pause clock"):
  quit(1);return
 for i in 12:await process_frame
 var hud=instance.pause_hud
 var button:Button=hud.pause_button
 var box:Rect2=button.get_global_rect()
 if not _check(button.is_visible_in_tree() and box.position.x>=instance.size.x-70. and box.end.x<=instance.size.x and box.size.x>=44.,"pause button anchored within wide HUD"):
  quit(1);return
 var before:float=watch.night.seconds
 var same_shift:Dictionary=instance.shift
 var state_before:Dictionary=watch.night.duplicate(true)
 var stock_before:Dictionary=instance.guard_stock.duplicate(true)
 var camera_before:Transform3D=watch.camera.transform
 var audio=watch.sound
 audio._process(.5)
 var active_bed:AudioStreamPlayer=null
 for bed in audio.beds:
  if bed.playing:active_bed=bed;break
 if not _check(before>0. and is_instance_valid(active_bed),"live clock and ambience before pause"):
  quit(1);return
 button.pressed.emit()
 if not _check(paused and hud.shade.visible and not watch.can_process() and active_bed.stream_paused,"actual pause stops gameplay and recorded ambience"):
  paused=false;quit(1);return
 await create_timer(.4,true).timeout
 if not _check(watch.night==state_before and instance.guard_stock==stock_before and watch.camera.transform==camera_before,"clock, supplies, camera and events frozen"):
  paused=false;quit(1);return
 hud.resume_button.pressed.emit()
 if not _check(not paused and not hud.shade.visible and not active_bed.stream_paused and is_same(instance.shift,same_shift),"resume preserves same shift and restores audio"):
  quit(1);return
 for i in 12:await process_frame
 if not _check(watch.night.seconds>before,"clock restarts after resume"):
  quit(1);return
 hud.pause_button.pressed.emit()
 var menu_seconds:float=watch.night.seconds
 hud.menu_button.pressed.emit()
 for i in 4:await process_frame
 if not _check(not paused and instance.mode=="menu" and is_same(instance.shift,same_shift) and instance.shift.night.seconds==menu_seconds,"save and menu unpauses tree, preserves watch"):
  quit(1);return
 print("NIGHT_SHIFT_PACKED_PAUSE_OK")
 # Distinct profile reset. Simulate the reported physical carry and parked
 # board via the same authoritative store used by the guard venue.
 var store_script=load("res://scripts/intellectual/shared/store.gd")
 var pack:Dictionary=instance.inventory.intellectual_games
 # The former free cabinet was intentionally removed. Seed two genuinely
 # private owned kits through the same authoritative inventory API.
 var held_id:String=instance.inventory.grant_game_kit("rubik")
 var desk_id:String=instance.inventory.grant_game_kit("fifteen")
 var held_item:Dictionary=instance.inventory.game_kit(held_id)
 var desk_item:Dictionary=instance.inventory.game_kit(desk_id)
 if not _check(not held_item.is_empty() and not desk_item.is_empty() and not held_item.loan and not desk_item.loan,"private profile reset fixture kits"):quit(1);return
 if not _check(held_item.location=="inventory" and instance.inventory.place_game_kit(desk_id,"solo"),"fixture held and placed owned physical games"):quit(1);return
 instance.intellectual_select(held_item.id)
 desk_item.state={"marker":"unfinished"}
 instance.money=777;instance.completed=1;instance.guard_stock.tea=1
 instance.card_games.slots["guard:solo"]={"session":{"marker":"unfinished"},"escrow":0,"settled":false}
 instance.book_take("klondike");instance.inventory.mark_book("b.cards.klondike",4)
 instance.jigota_previous_maze="prior";instance.manual_bookmark=8
 instance.show_menu()
 for i in 4:await process_frame
 var pre_reset:Dictionary=instance.snapshot()
 var previous_bg:String=instance.backgammon_save_path()
 var new_game:Button=instance.menu.find_child("NewGame",true,false)
 if not _check(is_instance_valid(new_game) and not new_game.disabled,"new game distinct from new shift and continue"):quit(1);return
 new_game.pressed.emit()
 if not _check(instance.menu._detail_open and instance.snapshot()==pre_reset,"new game confirmation does not reset prematurely"):quit(1);return
 instance.menu.find_child("Back",true,false).pressed.emit()
 if not _check(not instance.menu._detail_open and instance.snapshot()==pre_reset,"cancelling new game preserves whole profile"):quit(1);return
 # Only an isolated temporary QA save may be written, never the default profile.
 var isolated:="user://night-shift-profile-qa-%d.dat"%Time.get_ticks_usec()
 instance.save_path=isolated;instance.saving_allowed=true
 instance._autosave()
 new_game.pressed.emit()
 instance.menu.find_child("ConfirmNewGame",true,false).pressed.emit()
 if not await _enter_watch(instance):quit(1);return
 if not _check(instance.mode=="shift" and instance.money==250 and instance.completed==0 and instance.serial==1 and instance.guard_stock==load("res://scripts/jobs/guard_supply.gd").fresh(),"fresh shift, wallet, stock and counters"):quit(1);return
 var fresh:Dictionary=instance.inventory.intellectual_games
 var issued:Dictionary=instance.campaign_loan_record()
 if not _check(store_script.held(fresh).is_empty() and store_script.at(fresh,"guard","workbench").is_empty() and instance.intellectual_selected().is_empty() and fresh.instances.size()==1 and issued.get("game")=="fifteen" and issued.get("location")=="company" and issued.get("loan",false) and issued.state==null and not is_instance_valid(instance.table.intellectual_venue.cabinet),"physical desk empty, only fresh company issue, no free cabinet"):quit(1);return
 if not _check(not instance.table._desk_occupied_by_intellectual() and instance.card_games.slots.is_empty() and not instance.inventory.owns_card_book("klondike") and instance.jigota_previous_maze.is_empty() and instance.manual_bookmark==0 and instance.kitchen_sim==null,"fresh card/reading/kitchen profile and real desk"):quit(1);return
 if not _check(instance.backgammon_save_path()!=previous_bg,"independent old narды save excluded from new profile"):quit(1);return
 instance.save_local()
 var cold=load("res://scripts/nightshift/root.gd").new()
 cold.save_path=isolated;cold.restore_local()
 if not _check(cold.money==250 and cold.completed==0 and cold.serial==1 and cold.backgammon_save_path()==instance.backgammon_save_path() and cold.card_games.slots.is_empty() and store_script.held(cold.inventory.intellectual_games).is_empty() and store_script.at(cold.inventory.intellectual_games,"guard","workbench").is_empty(),"cold load keeps new profile without old carry or parked game"):quit(1);return
 cold.free();instance.saving_allowed=false;DirAccess.remove_absolute(isolated)
 print("NIGHT_SHIFT_PACKED_NEW_GAME_OK")
 menu=null
 main=null
 instance.queue_free()
 current_scene=null
 instance=null
 for i in 6:
  await process_frame
 print("NIGHT_SHIFT_PACKED_BOOT_OK")
 quit(0)

func _enter_watch(instance)->bool:
 var apartment_deadline:=Time.get_ticks_msec()+60000
 while instance.mode=="apartment_warming" and Time.get_ticks_msec()<apartment_deadline:await process_frame
 if not _check(instance.mode=="apartment" and is_instance_valid(instance.home_room),"new shift enters warmed physical apartment"):return false
 var room=instance.home_room
 if not _check(room.warmup_report.get("ready",false) and room.enabled and not room.preparing,"packed first playable apartment prepared"):return false
 if not room.prologue_state.is_empty():
  if not await _finish_prologue(room):return false
 else:
  if not _check(absf(room._clock_hour()-18.)<.1,"packed established apartment begins at 18:00"):return false
 room.body.position=Vector3(-.84,0.,4.57);room.yaw=PI;room.pitch=0.;room._apply_look()
 await physics_frame;await physics_frame
 if not _check(room.interact(),"apartment door actual ray/action"):return false
 # The actual loading/warmup must finish before the chapter card appears.
 var deadline:=Time.get_ticks_msec()+60000
 while instance.mode in ["apartment","warming"] and Time.get_ticks_msec()<deadline:await process_frame
 if not _check(instance.mode=="intro" and is_instance_valid(instance.table) and not instance.table.has_meta("guard_warming"),"physical door opens chapter only after warmup"):return false
 deadline=Time.get_ticks_msec()+30000
 while instance.mode=="intro" and Time.get_ticks_msec()<deadline:await process_frame
 if not _check(instance.mode=="shift" and is_instance_valid(instance.table),"day title enters physical guard"):return false
 for i in 12:await process_frame
 return true

func _wait_prologue(pred:Callable,ms:=20000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()

func _focus_home(room,feet:Vector3,target:Vector3,key:String)->bool:
 room.reset_input();room.body.position=feet;room.foot_bob=0.
 var d:Vector3=(target-(feet+Vector3.UP*room.EYE)).normalized()
 room.yaw=atan2(-d.x,-d.z);room.pitch=asin(d.y);room._apply_look()
 await physics_frame;await physics_frame
 return room._context_target(room.surface.size*.5)==key and room.interact()

func _home_key(key:Key)->void:
 var e:=InputEventKey.new();e.keycode=key;e.pressed=true;root.push_input(e,true)
 await process_frame
 e=InputEventKey.new();e.keycode=key;e.pressed=false;root.push_input(e,true)
 await process_frame

func _finish_prologue(room)->bool:
 if not _check(room.prologue_state.phase=="bed" and absf(room._clock_hour()-9.)<.1 and room.story.in_bed,"packed Day 0 first playable bed at 09:00"):return false
 if not await _wait_prologue(func():return room.story.pose_mode.is_empty()):return false
 if not _check(room.interact() and await _wait_prologue(func():return room.prologue_state.phase=="unread" and not room.story.camera_owned()),"physical wake and stand"):return false
 if not _check(await _focus_home(room,Vector3(-.84,0.,4.57),Vector3(-.84,1.56,5.60),"door") and not room.exiting,"Day 0 door remains locked"):return false
 if not _check(await _focus_home(room,Vector3(-.46,0.,-.48),Vector3(-.23,1.162,-1.215),"computer"),"reach actual CRT"):return false
 if not await _wait_prologue(func():return room.story.pose_mode.is_empty()):return false
 for expected:String in ["inbox","letter1","letter2","inbox"]:
  await _home_key(KEY_1)
  if not _check(room.story.crt.page==expected,"packed TUI "+expected):return false
 if not _check(room.prologue_state.phase=="ringing","reading entire letter unlocks incoming call"):return false
 await _home_key(KEY_ESCAPE)
 if not await _wait_prologue(func():return not room.story.camera_owned() and room.story.ring.playing):return false
 if not _check(await _focus_home(room,Vector3(-.78,0.,4.34),Vector3(-1.46,.823,4.34),"home_phone"),"actual home phone answered"):return false
 if not _check(await _wait_prologue(func():return room.prologue_state.phase=="hired" and not room.story.camera_owned()),"EvoCorp remote call concludes"):return false
 if not _check(await _focus_home(room,Vector3(-.79,0.,-.25),Vector3(-1.65,.70,-.21),"bed"),"physical sleep action"):return false
 if not _check(await _wait_prologue(func():return room.prologue_state.phase=="complete" and room.story.in_bed and room.story.pose_mode.is_empty()),"wake on Day I; door unlocked"):return false
 if not _check(absf(room._clock_hour()-9.)<.1 and room.interact(),"next morning 09:00 and stand"):return false
 return await _wait_prologue(func():return not room.story.camera_owned())

func _check(ok:bool,label:String)->bool:
 if not ok:printerr("FAIL packed audio: ",label)
 return ok
