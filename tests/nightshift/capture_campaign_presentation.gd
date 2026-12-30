extends SceneTree
# Presentation verification on actual production watch, using a contract
# fixture ONLY for the campaign model until integrated branch tests it.
var out:String
var game:Control
var failed:=0
class MissionFixture extends Control:
 var state:Dictionary={"day":1,"title":"Знакомство","activity":"Пятнашки","wins":0,"required":1,"earned":0,"phase":"ringing","due_report":false,"active":true,"mission_passed":false,"subtitle":"","subtitle_id":""}
 var answer_count:=0
 var report_count:=0
 func campaign_status()->Dictionary:return state
 func campaign_answer_phone()->bool:
  if state.phase!="ringing":return false
  state.phase="assigned";state.subtitle_id="1:assigned"
  state.subtitle="Добрый вечер. Ваша задача на сегодня: собрать пятнашки один раз. После выполнения доложите по телефону."
  answer_count+=1
  return true
 func campaign_report()->bool:
  if not state.due_report:return false
  state.phase="reported";state.due_report=false;state.mission_passed=true
  state.subtitle_id="1:reported";state.subtitle="Отчёт принят. Продолжайте дежурство."
  report_count+=1
  return true

func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->bool:
 if not ok:failed+=1;printerr("FAIL CAMPAIGN UI: ",label)
 return ok
func frames(n:=2)->void:
 for i in n:await process_frame
func click_button(b:Button)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=point;event.global_position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func wait_for(pred:Callable,ms:=180000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func shot(key:String)->void:
 await frames(3)
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 expect(image!=null and not image.is_empty(),"root rendered frame")
 if image!=null:expect(image.save_png(out.path_join(key+".png"))==OK,"saved frame "+key)

func focus_phone(table:Control)->bool:
 var head=table.head_look;var walk=head.walk
 var at:Vector3=head._targets().phone[0]
 for delta:Vector3 in [Vector3(.58,0,.65),Vector3(-.60,0,.65),Vector3(.0,0,.82)]:
  walk._reset_motion(Vector3(at.x,.032,at.z)+delta)
  walk.active=true;walk.suspended=false;walk._set_outdoor(false)
  var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
  var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
  table.camera.transform=pose
  head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
  if head.tool=="phone" and head._campaign_phone_reachable():return true
 return false

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://campaign-ui"
 DirAccess.make_dir_recursive_absolute(out)
 var card:Control=load("res://scripts/nightshift/day_title.gd").new()
 card.setup(1,"Знакомство");root.add_child(card)
 var bus:StringName=card.rumble_bus
 expect(AudioServer.get_bus_index(bus)>0 and card.rumble.stream!=null and card.rumble.playing,"recorded title rumble and isolated bus")
 await create_timer(2.15).timeout
 expect(card.day_label.modulate.a>.99 and card.chapter_label.modulate.a>.99,"chapter fades in")
 await shot("01_day_title")
 expect(await wait_for(func():return card.ended,12000),"title ends")
 card.queue_free();await frames()
 expect(AudioServer.get_bus_index(bus)<0,"temporary rumble bus freed")
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false;root.add_child(game);await frames(4)
 var b:Button=game.menu.find_child("NewShift",true,false)
 if not expect(b!=null and not b.disabled,"menu NewShift"):quit(1);return
 await click_button(b)
 if not expect(await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table)),"actual shift mounted"):quit(1);return
 var table:Control=game.table
 if DisplayServer.get_name()!="headless" and table.has_meta("guard_warming"):table.viewport.disable_3d=true
 if not expect(await wait_for(func():return not table.has_meta("guard_warming"),240000),"shift warmup finished"):quit(1);return
 table.viewport.disable_3d=false
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 var fixture:=MissionFixture.new();game.add_child(fixture)
 table.card_book_board=fixture
 var context=load("res://tests/guard_context_fixture.gd")
 expect(context.checked_in(table),"physical check-in")
 table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 var hud:Control=load("res://scripts/nightshift/campaign_hud.gd").new()
 hud.setup(fixture,table);game.add_child(hud)
 await create_timer(.2).timeout
 var sound=table.sound
 expect(sound.checkout_ring_count>0 and hud.ringing and hud.objective.visible,"real geographic phone ring and status")
 var head=table.head_look;var walk=head.walk
 # Force the context name from far outdoors only to challenge the reach gate.
 walk._reset_motion(Vector3(0.,.032,4.))
 walk.active=true;walk._set_outdoor(true)
 head.tool="phone";head._activate()
 expect(fixture.answer_count==0,"cannot answer by distant stale target")
 if not expect(focus_phone(table),"aiming actual rotary phone"):quit(1);return
 head.refresh()
 expect(head.primary.visible and head.primary.text=="Снять трубку","physical contextual answer, not overlay button")
 await shot("02_phone_ringing")
 await click_button(head.primary)
 expect(fixture.answer_count==1 and fixture.state.phase=="assigned","physical answer routes to campaign model")
 expect(table.has_meta("campaign_phone_busy"),"immediate receiver lock")
 fixture.state.due_report=true
 head._activate()
 expect(fixture.report_count==0,"rapid second tap cannot skip briefing")
 fixture.state.due_report=false
 if not expect(await wait_for(func():return sound.checkout_voice_count>0,10000),"archival recording from handset"):quit(1);return
 expect(hud.subtitle_panel.visible and hud.subtitle_text.text==fixture.state.subtitle,"visible subtitle")
 expect(hud.objective.text.contains("Пятнашки"),"updated mission name")
 await shot("03_briefing")
 # The CI llvmpipe renderer can take seconds per 3D frame. Advance the
 # exact presentation clock deterministically, not real elapsed wall time.
 for i in 80:
  if not table.has_meta("campaign_phone_busy"):break
  hud._process(.1)
 if not expect(not table.has_meta("campaign_phone_busy"),"handset hangs up after recorded clip duration"):quit(1);return
 fixture.state.wins=1;fixture.state.due_report=true
 hud._process(.15)
 if not expect(focus_phone(table),"refocus physical phone for report"):quit(1);return
 expect(head.primary.text=="Отзвониться" and head.secondary.text=="Заказать","report and original supplier separately available")
 expect(hud.progress_line.text=="Отзвонитесь начальству","completion reminder")
 await shot("04_report_reminder")
 await click_button(head.primary)
 expect(fixture.report_count==1 and fixture.state.phase=="reported","physical report")
 for i in 15:
  if sound.checkout_voice_count>1:break
  hud._process(.1)
 if not expect(sound.checkout_voice_count>1,"actual report voice"):quit(1);return
 expect(hud.subtitle_panel.visible and hud.progress_line.text=="Отчёт принят","report confirmation visible")
 await shot("05_report")
 for i in 80:
  if not table.has_meta("campaign_phone_busy"):break
  hud._process(.1)
 if not expect(not table.has_meta("campaign_phone_busy"),"report receiver hangs up"):quit(1);return
 if not expect(focus_phone(table),"phone stays accessible after report"):quit(1);return
 expect(head.primary.text=="Заказать","original supplier restored")
 await click_button(head.primary)
 expect(table.supply.mode=="phone" and is_instance_valid(table.supply.control_service),"courier/PEST original phone panel remains")
 table.supply.close()
 table.card_book_board=game
 hud.queue_free();game.queue_free();await frames(4)
 print("CAMPAIGN_PRESENTATION ", "OK" if failed==0 else "FAIL", " calls=",fixture.answer_count if is_instance_valid(fixture) else 1)
 quit(0 if failed==0 else 1)
