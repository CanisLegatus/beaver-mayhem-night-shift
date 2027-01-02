extends SceneTree
# Real menu → apartment door → mounted watch → phone contextual taps.
# The director fixture authors calls only for this isolated watch.
const DayDirector=preload("res://scripts/nightshift/day_director.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
var checks:=0
func _initialize()->void:_test.call_deferred()
func ck(value:bool,label:String)->bool:
 checks+=1
 if not value:printerr("FAIL story phone ",label);quit(1)
 else:print("OK story phone ",label)
 return value
func wait_for(pred:Callable,ms:=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func tap(b:Button)->void:
 var at:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=at;event.index=7;event.pressed=pressed
  root.push_input(event,true);await process_frame
func focus(t,at:Vector3,pos:Vector3)->void:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func focus_terminal(t)->bool:
 focus(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 return t.head_look.tool=="checkin" and t.guard_terminal_reached()
func away_from_phone(t)->bool:
 focus(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 return not t.head_look._campaign_phone_reachable()
func focus_phone(t)->bool:
 var head=t.head_look
 var at:Vector3=head._targets().phone[0]
 for delta:Vector3 in [Vector3(.58,0.,.65),Vector3(-.60,0.,.65),Vector3(.30,0.,.82)]:
  focus(t,at,Vector3(at.x,.032,at.z)+delta)
  if head.tool=="phone" and head._campaign_phone_reachable():return true
 return false
func story_status(t,id:String)->String:
 for event:Dictionary in t.night[DayDirector.KEY].events:
  if event.id==id:return event.status
 return ""
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();g.saving_allowed=false;root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual title menu"):return
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t) and t.night.seconds==0.,"real shift prewarmed, clock stopped"):return
 t.night.erase(DayDirector.KEY)
 var plan:=DayDirector.ensure(t.night,{"calls":[
  {"id":"test1","time":"20:01","caller":"Сменщик","text":"Проверка связи.","answer":"Принято."},
  {"id":"test2","time":"20:01","caller":"Диспетчер","text":"Проверьте участок."},
  {"id":"test3","time":"20:01","caller":"Сосед","text":"Позвоню завтра.","answer":"Хорошо."},
  {"id":"test4","time":"20:01","caller":"Курьер","text":"Последний звонок."}]})
 if not ck(not plan.is_empty() and DayDirector.valid(plan),"four persisted director events at a real clock appointment"):return
 if not ck(focus_terminal(t),"physical check-in reachable"):return
 await tap(t.head_look.primary)
 if not ck(not t.checkin_waiting(),"actual check-in touch"):return
 var first_due:float=plan.events[0].at
 t.night.seconds=first_due;g._process(.01)
 if not ck(await wait_for(func():return DayDirector.call_status(t.night).get("id","")=="test1"),"first story queued at authored clock time"):return
 # Mandatory briefing has higher priority even when a story is already due.
 t.night.seconds=maxf(float(t.night.seconds),Campaign.CALL_AFTER);g._process(.01)
 var hud=g.campaign_hud
 if not ck(await wait_for(func():return g.campaign_status().phase=="ringing" and hud.ringing),"mandatory assignment rings first"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Снять трубку","physical mandatory phone target"):return
 await tap(t.head_look.primary)
 if not ck(g.campaign_status().phase=="assigned" and story_status(t,"test1")=="ringing","mission answer leaves story queued"):return
 if not ck(await wait_for(func():return hud.subtitle_panel.visible and hud.subtitle_text.text.contains(Loan.code(t.night))),"original code briefing on actual phone"):return
 if not ck(await wait_for(func():return not t.has_meta("campaign_phone_busy"),14000),"briefing receiver lowers"):return
 # An obligatory assignment was answered, but the optional outbound
 # code/report must not indefinitely block narrative incoming calls.
 if not ck(Campaign.record_win(t.night,"fifteen","story-test-win",15)==15,"valid mission credit fixture"):return
 if not ck(g.campaign_status().due_report and g.campaign_status().safe_repeat,"outbound code and report still pending"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Снять трубку" and t.head_look.secondary.text=="Заказать","optional story has physical incoming and existing supply actions"):return
 await tap(t.head_look.secondary)
 if not ck(await wait_for(func():return t.supply.mode=="phone" and not t.view_in_motion),"actual supply order phone opens"):return
 if not ck(await wait_for(func():return not hud.ringing) and story_status(t,"test1")=="ringing","busy supply handset defers bell, never consumes call"):return
 t.supply.close()
 if not ck(await wait_for(func():return not t.view_in_motion and not t.supply.open_now()),"supply closes normally"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Снять трубку","queued call resumes after supply"):return
 var voice_before:int=t.sound.checkout_voice_count
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return story_status(t,"test1")=="answered" and hud.story_id=="test1" and hud.receiver_raised),"actual story phone answer raises handset"):return
 if not ck(hud.subtitle_panel.visible and hud.subtitle_text.text=="Сменщик: Проверка связи.","authored caller text displayed"):return
 await tap(t.head_look.primary)
 if not ck(story_status(t,"test1")=="answered" and story_status(t,"test2")=="queued","duplicate press cannot answer next queued call"):return
 if not ck(await wait_for(func():return t.sound.checkout_voice_count==voice_before+1,5000),"one original recorded generic voice"):return
 await tap(g.pause_hud.pause_button)
 var remaining:float=hud.story_time
 await create_timer(.25,true).timeout
 if not ck(paused and is_equal_approx(hud.story_time,remaining) and t.sound.checkout_voice_count==voice_before+1,"story timer/audio pause together with shift"):return
 await tap(g.pause_hud.resume_button)
 if not ck(not paused,"actual resume"):return
 if not ck(await wait_for(func():return hud.story_stage=="reply",10000),"caller leads to optional hero reply"):return
 if not ck(hud.subtitle_text.text=="Вы: Принято." and t.sound.checkout_voice_count==voice_before+1,"hero reply appears without fabricated or replayed voice"):return
 if not ck(await wait_for(func():return story_status(t,"test1")=="done" and DayDirector.call_status(t.night).get("id","")=="test2",10000),"finished call advances one queued appointment"):return
 if not ck(not hud.receiver_raised and not t.has_meta("campaign_phone_busy"),"real handset released after full conversation"):return
 # An interrupted answered line is consumed once, not repeated later.
 if not ck(focus_phone(t),"second call physically reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.story_id=="test2"),"second queued call accepted"):return
 if not ck(away_from_phone(t),"leave actual phone reach"):return
 if not ck(await wait_for(func():return story_status(t,"test2")=="done" and DayDirector.call_status(t.night).get("id","")=="test3"),"moving away hangs up and preserves next queued call"):return
 if not ck(focus_phone(t),"third call reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.story_id=="test3" and story_status(t,"test3")=="answered"),"third caller accepted before save"):return
 await tap(g.pause_hud.pause_button)
 if not ck(paused,"pause before leaving shift"):return
 await tap(g.pause_hud.menu_button)
 if not ck(await wait_for(func():return g.mode=="menu" and is_instance_valid(g.menu)),"actual menu exit retains watch"):return
 if not ck(g.shift.night[DayDirector.KEY].events[2].status=="answered","accepted call persisted, no HUD disposal mutation"):return
 g.menu.continue_requested.emit()
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table) and not g.table.has_meta("guard_warming"),60000),"actual continue remounts saved watch"):return
 t=g.table;hud=g.campaign_hud
 if not ck(await wait_for(func():return story_status(t,"test3")=="done" and DayDirector.call_status(t.night).get("id","")=="test4"),"restore silently consumes answered event once and exposes next"):return
 if not ck(t.sound.checkout_voice_count==0 and not hud.receiver_raised and hud.story_id.is_empty() and not t.has_meta("campaign_phone_busy"),"no duplicate voice, handset or pending action on reload"):return
 # Last story has no hero reply. Once the incoming queue is exhausted,
 # actual report and safe code actions are again available, unchanged.
 if not ck(focus_phone(t) and t.head_look.primary.text=="Снять трубку","fourth incoming story still precedes optional report"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return story_status(t,"test4")=="done",12000),"story with no optional reply lowers receiver"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Отзвониться","outbound report available after story queue"):return
 await tap(t.head_look.primary)
 if not ck(g.campaign_status().mission_passed,"real report touch accepted after story calls"):return
 if not ck(await wait_for(func():return not t.has_meta("campaign_phone_busy"),14000),"report receiver lowers"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Уточнить код","actual safe-repeat action remains available"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.subtitle_panel.visible and hud.subtitle_text.text.contains(Loan.code(t.night)),5000),"repeat displays only exact saved safe combination"):return
 if not ck(away_from_phone(t),"leave phone after repeat"):return
 if not ck(await wait_for(func():return not hud.subtitle_panel.visible and not hud.subtitle_text.text.contains(Loan.code(t.night))),"leaving repeat clears secret code"):return
 if not ck(g.campaign_status().mission_passed and g.campaign_status().earned==15,"story calls never alter mission or financial credit"):return
 print("NIGHTSHIFT_STORY_PHONE_OK ",checks)
 g.queue_free();await process_frame;await process_frame;quit(0)
