extends SceneTree
# Real menu → apartment door → mounted watch → branching phone choices.
# The director fixture authors calls only for this isolated watch.
const DayDirector=preload("res://scripts/nightshift/day_director.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
var checks:=0
func _initialize()->void:_test.call_deferred()
func ck(value:bool,label:String)->bool:
 checks+=1
 if not value:printerr("FAIL phone graph ",label);quit(1)
 else:print("OK phone graph ",label)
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
func view(t)->Dictionary:return DayDirector.dialogue_view(DayDirector.call_status(t.night))
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();g.saving_allowed=false;root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual title menu"):return
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t) and t.night.seconds==0.,"real shift prewarmed"):return
 t.night.erase(DayDirector.KEY)
 var graph:Dictionary={"start":"hello","nodes":{
  "hello":{"speaker":"Сменщик","text":"Как прошла смена?","choices":[{"id":"ok","text":"Всё спокойно.","next":"quiet"},{"id":"bad","text":"Были странности.","next":"odd"}]},
  "quiet":{"speaker":"Сменщик","text":"Хорошо, до завтра."},
  "odd":{"speaker":"Сменщик","text":"Что именно?","choices":[{"id":"noise","text":"Слышал шум.","next":"noise_reply"},{"id":"visitor","text":"Кто-то был у забора.","next":"visitor_reply"}]},
  "noise_reply":{"speaker":"Сменщик","text":"Проверьте помещение."},
  "visitor_reply":{"speaker":"Сменщик","text":"Не выходите один. Передам начальству.","next":"end"},
  "end":{"speaker":"Сменщик","text":"До связи."}}}
 var plan:=DayDirector.ensure(t.night,{"calls":[
  {"id":"branch1","time":"20:01","caller":"Сменщик","text":"Как прошла смена?","dialogue":graph},
  {"id":"branch2","time":"20:01","caller":"Сменщик","text":"Будете говорить?","choices":[{"id":"yes","text":"Да"},{"id":"no","text":"Нет"}]},
  {"id":"branch3","time":"20:01","caller":"Начальство","dialogue":{"start":"bye","nodes":{"bye":{"text":"Слушать приказ. Разговор окончен.","end":"remote","duration":2.5}}}}
 ]})
 if not ck(not plan.is_empty() and DayDirector.valid(plan),"branching event authored and compiled"):return
 if not ck(focus_terminal(t),"physical check-in reachable"):return
 await tap(t.head_look.primary)
 if not ck(not t.checkin_waiting(),"actual check-in touch"):return
 t.night.seconds=maxf(float(plan.events[0].at),Campaign.CALL_AFTER);g._process(.01)
 var hud=g.campaign_hud
 if not ck(await wait_for(func():return g.campaign_status().phase=="ringing" and hud.ringing),"mandatory assignment rings first"):return
 if not ck(focus_phone(t),"mandatory phone reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.subtitle_panel.visible and hud.subtitle_text.text.contains(Loan.code(t.night))),"existing coded briefing"):return
 if not ck(await wait_for(func():return not t.has_meta("campaign_phone_busy"),14000),"briefing receiver lowers"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Снять трубку","physical graph incoming action"):return
 # Production action accepted, then turn away synchronously before the HUD
 # reads its pending token. A graph must remain resumable, never be aborted.
 if not ck(t.head_look._campaign_phone_action() and away_from_phone(t),"pickup and immediately leave before HUD poll"):return
 if not ck(await wait_for(func():return not t.has_meta("campaign_phone_busy") and not hud.receiver_raised),"interrupted pickup parks handset"):return
 if not ck(story_status(t,"branch1")=="answered" and view(t).node=="hello" and not view(t).presented,"unheard first node preserved"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Продолжить разговор","unheard initial graph offers physical resume"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.receiver_raised and hud.graph_choices._buttons.size()==2),"graph offers two choices on physical answer"):return
 if not ck(hud.subtitle_text.text=="Сменщик: Как прошла смена?" and view(t).node=="hello", "first authored line and node"):return
 var box:Rect2=hud.subtitle_panel.get_global_rect()
 if not ck(root.get_visible_rect().encloses(box) and box.size.x<root.size.x*.65 and box.size.y<root.size.y*.65,"compact panel in viewport bounds"):return
 for action:Control in [t.flashlight_button,t.dogs_button,t.salt.toggle]:
  if is_instance_valid(action) and action.is_visible_in_tree():
   if not ck(not box.intersects(action.get_global_rect()),"dialogue panel does not overlap "+action.name):return
 await tap(g.pause_hud.pause_button)
 if not ck(paused,"real pause"):return
 await tap(hud.graph_choices._buttons[1])
 if not ck(view(t).node=="hello" and view(t).serial==0,"cannot choose through pause"):return
 await tap(g.pause_hud.resume_button)
 if not ck(not paused,"resume via actual pause menu"):return
 await tap(hud.graph_choices._buttons[1])
 if not ck(await wait_for(func():return view(t).node=="odd" and hud.graph_choices._buttons.size()==2 and hud.subtitle_text.text=="Сменщик: Что именно?"),"second option opens correct branch with new choices"):return
 if not ck(hud.graph_selection.visible and hud.graph_selection.text=="Вы: Были странности.","selected player's reply retained"):return
 if not ck(not g.campaign_story_choose("branch1","hello","ok") and view(t).node=="odd","stale choice rejected"):return
 if not ck(await wait_for(func():return bool(view(t).get("presented",false))),"next line genuinely started before testing no replay"):return
 if not ck(away_from_phone(t),"leave reach physically"):return
 if not ck(await wait_for(func():return not hud.graph_active and not hud.subtitle_panel.visible and not hud.receiver_raised),"leave reach parks graph and lowers receiver"):return
 if not ck(view(t).node=="odd" and view(t).serial==1 and story_status(t,"branch1")=="answered","no lost choice on departure"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Продолжить разговор","phone offers resume not duplicate answer"):return
 var count:int=t.sound.checkout_voice_count
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.graph_choices._buttons.size()==2),"resume exact parked choice"):return
 await create_timer(.60).timeout
 if not ck(t.sound.checkout_voice_count==count and view(t).node=="odd","saved line not replayed"):return
 await tap(hud.graph_choices._buttons[1])
 if not ck(await wait_for(func():return view(t).node=="visitor_reply" and hud.graph_choices._buttons.size()==1),"second choice reaches its own reply; continue on nonchoice node"):return
 if not ck(hud.subtitle_text.text.contains("Передам начальству") and hud.graph_selection.text=="Вы: Кто-то был у забора.","second selected reply shown"):return
 await tap(g.pause_hud.pause_button)
 if not ck(paused,"pause before save and exit"):return
 await tap(g.pause_hud.menu_button)
 if not ck(await wait_for(func():return g.mode=="menu" and is_instance_valid(g.menu)),"save and exit to actual title menu"):return
 g.menu.continue_requested.emit()
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table) and not g.table.has_meta("guard_warming"),60000),"restore through actual continue menu"):return
 t=g.table;hud=g.campaign_hud
 if not ck(view(t).node=="visitor_reply" and view(t).serial==2 and story_status(t,"branch1")=="answered" and not hud.receiver_raised,"restore parked exact node and history"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Продолжить разговор","restored phone offers continue"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.graph_choices._buttons.size()==1),"resume restored node with one continue"):return
 # Advance the actual reached handset, then leave before the next HUD/audio
 # callback. The chosen node is persisted but has never been presented.
 if not ck(g.campaign_story_next("branch1","visitor_reply") and view(t).node=="end" and not view(t).presented,"advance commits unpresented final line"):return
 if not ck(away_from_phone(t),"leave before line audio callback"):return
 if not ck(await wait_for(func():return not hud.graph_active and not hud.receiver_raised),"unheard line remains parked"):return
 if not ck(focus_phone(t),"physical resume for unheard line"):return
 var unheard_count:int=t.sound.checkout_voice_count
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.subtitle_text.text=="Сменщик: До связи."),"exact final authored line restored"):return
 if not ck(await wait_for(func():return view(t).presented and t.sound.checkout_voice_count==unheard_count+1),"previously unheard resumed line plays once"):return
 await tap(hud.graph_choices._buttons[0])
 if not ck(await wait_for(func():return story_status(t,"branch1")=="done" and not hud.graph_active and not hud.receiver_raised),"final continue closes actual phone"):return
 if not ck(focus_phone(t) and await wait_for(func():return t.head_look.primary.text=="Снять трубку"),"next queued story rings"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and t.head_look.primary.text=="Положить трубку"),"physical handset offers unilateral hangup"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return story_status(t,"branch2")=="done" and not hud.receiver_raised),"player hangs up without selecting reply"):return
 if not ck(t.night.day_director.events.any(func(e):return e.id=="branch2" and e.dialogue_state.aborted=="hangup" and e.dialogue_state.history.is_empty()),"player hangup preserves no fabricated answer"):return
 if not ck(focus_phone(t) and await wait_for(func():return t.head_look.primary.text=="Снять трубку"),"third queued remote-ending call"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.graph_choices._buttons.is_empty() and hud.subtitle_text.text.contains("Разговор окончен")),"remote ending presents no continue button"):return
 if not ck(await wait_for(func():return story_status(t,"branch3")=="done" and not hud.receiver_raised,10000),"other party ends phone automatically without tap"):return
 if not ck(g.campaign_status().wins==0 and g.campaign_status().earned==0,"dialogue never grants mission or money credit"):return
 print("NIGHTSHIFT_PHONE_GRAPH_OK ",checks)
 g.queue_free();await process_frame;await process_frame;quit(0)
