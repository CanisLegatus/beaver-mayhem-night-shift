extends SceneTree
## Open the actual technical-day menu and warmed guard scene. No synthetic NPC
## or car is substituted: timing and audio are the production yard/mixer.
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var bad:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL quiet fence: ",label)
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func frames(n:=3)->void:
 for i in n:await process_frame
func tap(control:Control)->void:
 var at:=control.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=at;event.pressed=pressed;event.index=0;root.push_input(event,true)
  await process_frame
 await frames()
func _test()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 var game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false;root.add_child(game);await frames()
 var menu_button:Control=game.menu.find_child("TechnicalMenu",true,false)
 check(is_instance_valid(menu_button),"real test menu")
 if not is_instance_valid(menu_button):quit(1);return
 await tap(menu_button)
 var day_button:Control=game.menu.find_child("TestDay1",true,false)
 check(is_instance_valid(day_button),"real day button")
 if not is_instance_valid(day_button):quit(1);return
 await tap(day_button)
 var opened:=await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table) and not game.table.has_meta("guard_warming"))
 check(opened,"real warmed guard entry")
 if not opened:quit(1);return
 var table:Control=game.table
 check(Context.checked_in(table),"actual guard check-in")
 var site:Node3D=table.head_look.walk.site
 check(is_instance_valid(site.art) and is_instance_valid(site.district) and is_instance_valid(site.window_lights),"physical yard/district and pane lamps retained")
 check(site.actors.is_empty() and site.find_children("CivilianPasser_*","Node3D",true,false).is_empty(),"no initial background passer rigs")
 # More than two prior full ambience spawn/walk cycles, while the actual
 # site remains mounted, processing, and maintains its own district lights.
 for i in 120:site._process(1.0)
 check(site.actors.is_empty() and site.find_children("CivilianPasser_*","Node3D",true,false).is_empty(),"no delayed or recycled background passers")
 check(site.find_children("*","AudioStreamPlayer3D",true,false).is_empty(),"no civilian foley voices left")
 check(is_instance_valid(table.raid_cast) and not table.raid_cast.pool.is_empty(),"real thief/observer role cast retained")
 if is_instance_valid(table.radio_cast):check(not table.radio_cast.pool.is_empty(),"legacy radio role cast retained when allocated")
 else:check(table.raid_cast.pool.size()==5,"modern shared role cast retains radio-compatible slots")
 check(is_instance_valid(table.raccoons) and is_instance_valid(table.supply.props.courier),"real infestation and courier controllers retained")
 # Production road schedule, both directions, actual recorded clips, actual
 # central volume formula. Keep the scene mounted but avoid time stepping
 # while checking specific points of each physical pass.
 var yard:Node3D=table.yard
 var sound:Node=table.sound
 var others:=[sound.cards,sound.dog_voice,sound.one_shot,sound.checkout_voice,sound.player_whistle]
 var volumes:Array=[]
 for voice in others:volumes.append(voice.volume_db)
 var prior_duck:float=sound.duck_db
 sound.duck_db=-3.7
 for start:float in [17.5,100.5]:
  yard.update_traffic(start-.1);sound._update_traffic(.25)
  check(not yard.traffic.visible and not sound.traffic_voice.playing,"no phantom vehicle before scheduled pass")
  var x_start:float=0.
  var x_end:float=0.
  for offset:float in [0.1,1.3,2.6,4.8,5.1]:
   yard.update_traffic(start+offset);sound._update_traffic(.25)
   check(yard.traffic.visible,"production scheduled vehicle visible")
   var x:float=yard.traffic.position.x
   if offset==.1:x_start=x
   if offset==5.1:x_end=x
   var gate:=maxf(.001,1.-smoothstep(.76,1.,absf(x)/19.))
   var prior_db:float=-5.+linear_to_db(gate)+sound.duck_db
   check(absf(db_to_linear(sound.traffic_voice.volume_db-prior_db)-.5)<.00001,"exact half amplitude at x=%f"%x)
   check(sound.traffic_voice.playing and sound.traffic_voice.stream.resource_path.contains("road_car_"),"actual recorded road pass preserved")
  check((x_end>x_start)==(start<66.),"both original travel directions retained")
  yard.update_traffic(start+5.3);sound._update_traffic(.25)
  check(not yard.traffic.visible and not sound.traffic_voice.playing,"recording stops after actual pass")
 sound.duck_db=prior_duck
 var same:=true
 for i in others.size():same=same and others[i].volume_db==volumes[i]
 check(same,"unrelated dog/cards/radio/phone voices unchanged")
 game.queue_free();await frames(12);await create_timer(.2).timeout
 print("QUIET_FENCE_TRAFFIC ",checks-bad,"/",checks)
 quit(0 if bad==0 else 1)
