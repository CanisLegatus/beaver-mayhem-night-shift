extends SceneTree
# Production menu -> actual booth and real touch responses; only the dialogue
# day-plan and test time/fixture pose are authored for this isolated watch.
const DayDirector=preload("res://scripts/nightshift/day_director.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var bad:=0
var save_path:="user://radio-dialogue-proof-%d.dat"%Time.get_ticks_usec()
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1
 if not ok:bad+=1;printerr("FAIL radio graph ",label);quit(1)
 else:print("OK radio graph ",label)
 return ok
func wait_for(pred:Callable,ms:=20000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func frames(n:=3)->void:
 for i in n:await process_frame
func tap(control:Control,index:=7)->void:
 if not is_instance_valid(control):return
 var p:=control.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=p;event.index=index;event.pressed=pressed
  root.push_input(event,true);await process_frame
 await frames()
func focus(t,at:Vector3,pos:Vector3)->void:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func focus_radio(t)->bool:
 var head=t.head_look
 var at:Vector3=head._targets().radio[0]
 for delta:Vector3 in [Vector3(-.5,0,.7),Vector3(.58,0.,.65),Vector3(.30,0.,.82)]:
  focus(t,at,Vector3(at.x,.032,at.z)+delta)
  if head.tool=="radio" and head._campaign_radio_reachable():return true
 return false
func away(t)->void:
 focus(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
func v(t)->Dictionary:return DayDirector.dialogue_view(DayDirector.radio_status(t.night))
func status(t,id:String)->String:
 for event in t.night[DayDirector.KEY].events:
  if event.id==id:return str(event.status)
 return ""
func button(t,i:int)->Button:
 return t.radio_reply.find_child("DialogueChoice%d"%i,true,false) as Button
func move_time(g,t,seconds:float)->void:
 t.night.seconds=seconds
 g._process(.01)
 t._radio_events()
 await frames()
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540) if not "standard" in OS.get_cmdline_user_args() else Vector2i(960,540)
 var g=load("res://scenes/main.tscn").instantiate()
 g.save_path=save_path;g.saving_allowed=false;root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual title menu"):return
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t) and t.night.seconds==0.,"real warmed guard"):return
 var warning:Dictionary={}
 for seed_value in range(1,100):
  var row:=Radio.plan(seed_value,[],true,1)
  if not row.is_empty() and row.warn_at>150. and row.warn_at<500.:
   warning=row;break
 if not ck(not warning.is_empty(),"valid isolated emergency warning fixture"):return
 # First graph has two explicit branches and a no-choice reply followed by
 # a second decision. Production default day profiles remain untouched.
 var graph:Dictionary={"start":"intro","nodes":{
  "intro":{"speaker":"Диспетчер","text":"Как обстановка?","choices":[{"id":"quiet","text":"Спокойно.","next":"quiet_end"},{"id":"noise","text":"Слышал шум.","next":"clarify"}]},
  "quiet_end":{"text":"Принято, наблюдайте."},
  "clarify":{"speaker":"Диспетчер","text":"Что именно?","choices":[{"id":"metal","text":"Стук металла.","next":"metal_end"},{"id":"shadow","text":"Видел тень.","next":"instruction"}]},
  "metal_end":{"text":"Проверю."},
  "instruction":{"speaker":"Начальство","text":"Не выходите за периметр.","duration":2.,"next":"confirm"},
  "confirm":{"speaker":"Начальство","text":"Приём?","choices":[{"id":"copy","text":"Вас понял.","next":""},{"id":"repeat","text":"Повторите.","next":"repeat_end"}]},
  "repeat_end":{"text":"Оставайтесь внутри."}}}
 var expiry_graph:Dictionary={"start":"wait","nodes":{"wait":{"text":"Есть кто на связи?","choices":[{"id":"yes","text":"Да.","next":""}]}}}
 t.night.erase(DayDirector.KEY)
 var plan:=DayDirector.ensure(t.night,{"radio":[
  {"id":"first","at":2.,"expires_after":150.,"caller":"Диспетчер","dialogue":graph},
  {"id":"expiry","at":40.,"expires_after":4.,"caller":"Сменщик","dialogue":expiry_graph},
  {"id":"urgent","at":float(warning.warn_at)-8.,"expires_after":30.,"caller":"Сменщик","dialogue":expiry_graph},
  {"id":"after_urgent","at":float(warning.warn_at)+9.1,"expires_after":30.,"caller":"Сменщик","dialogue":expiry_graph}
 ]})
 if not ck(DayDirector.valid(plan) and plan.events.size()==4,"compiled real day radio graph fixture"):return
 if not ck(Context.checked_in(t),"physical check-in transaction"):return
 await move_time(g,t,2.1)
 if not ck(await wait_for(func():return v(t).get("node","")=="intro" and t.supply.props.radio_story_count==1 and t.radio_caption.visible),"authored node appears and one recorded physical dispatch"):return
 if not ck(t.supply.props.radio_voice.get_parent()==t.supply.props.radio and t.supply.props.radio_voice.stream.resource_path.contains("thrashers_nasa"),"real spatial radio voice, not new source"):return
 if not ck(t.radio_caption.text=="Диспетчер · Как обстановка?" and not t.radio_reply.visible,"caption real text; no auto choice overlay"):return
 away(t)
 if not ck(not t.head_look._campaign_radio_reachable() and not g.campaign_radio_choose("first","intro","noise"),"distant reply rejected"):return
 if not ck(focus_radio(t) and t.head_look.primary.text=="Ответить по рации" and t.head_look.secondary.text=="Осмотреть рацию","physical contextual reply and original inspection"):return
 await tap(t.head_look.secondary)
 if not ck(await wait_for(func():return t.supply.mode=="radio" and not t.view_in_motion),"actual radio inspection remains available"):return
 if not ck(not t.radio_reply.visible and v(t).node=="intro" and not g.campaign_radio_choose("first","intro","noise"),"inspection never consumes or accepts the choice"):return
 t.supply.close()
 if not ck(await wait_for(func():return not t.supply.open_now() and not t.view_in_motion) and focus_radio(t),"normal inspection exit restores radio target"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return t.radio_reply.visible and is_instance_valid(button(t,0)) and is_instance_valid(button(t,1))),"real touch opens choices"):return
 var box:Rect2=t.radio_reply.get_global_rect()
 if not ck(root.get_visible_rect().encloses(box) and box.size.x<root.size.x*.45 and box.size.y<root.size.y*.55,"compact panel bounds"):return
 var capture:=OS.get_environment("RADIO_DIALOGUE_CAPTURE")
 if not capture.is_empty() and DisplayServer.get_name()!="headless":
  t.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
  await RenderingServer.frame_post_draw
  await process_frame
  await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  if not ck(img!=null and img.save_png(capture)==OK,"native Godot actual radio choice frame"):return
  if "capture-only" in OS.get_cmdline_user_args():
   g.saving_allowed=false;g.queue_free();await frames();print("RADIO_CAPTURE ",checks-bad,"/",checks);quit(0);return
 var old_count:int=t.supply.props.radio_story_count
 await tap(button(t,1))
 if not ck(v(t).get("node","")=="clarify" and v(t).serial==1 and t.supply.props.radio_reply_squelch_count==1,"selected second branch with real confirmation squelch"):return
 if t.supply.props.radio_reply_squelching():
  if not ck(t.supply.props.radio_voice.stream.resource_path.contains("radio_squelch") and not g.campaign_radio_choose("first","clarify","shadow"),"half-duplex prevents next answer during squelch"):return
 if not ck(await wait_for(func():return t.supply.props.radio_story_count==old_count+1 and is_instance_valid(button(t,1)) and not button(t,1).disabled and t.radio_caption.text.contains("Что именно?")),"next incoming line claimed exactly once"):return
 if not ck(not g.campaign_radio_choose("first","intro","quiet"),"stale choice rejected"):return
 await tap(g.pause_hud.pause_button)
 if not ck(paused and not t.radio_reply.visible and not g.campaign_radio_choose("first","clarify","shadow"),"pause parks choices and rejects input"):return
 await tap(g.pause_hud.resume_button)
 if not ck(not paused and v(t).node=="clarify","resume same node without lost selection"):return
 away(t);await frames()
 if not ck(not t.radio_reply.visible and not g.campaign_radio_choose("first","clarify","shadow"),"leave physical radio cancels choice panel"):return
 if not ck(focus_radio(t),"return to physical radio"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return t.radio_reply.visible and is_instance_valid(button(t,1))),"reopen exact pending branch"):return
 if not ck(t.supply.props.radio_story_count==old_count+1,"no line replay on reopen"):return
 # Persist exact branch and claimed audio serial to a disposable local file,
 # return to title through genuine pause, then restore and Continue.
 g.saving_allowed=true;g.save_local()
 if not ck(FileAccess.file_exists(save_path),"disposable save written"):return
 await tap(g.pause_hud.pause_button);await tap(g.pause_hud.menu_button)
 if not ck(await wait_for(func():return g.mode=="menu" and is_instance_valid(g.menu)),"real return to title"):return
 g.restore_local()
 if not ck(DayDirector.valid(g.shift.night[DayDirector.KEY]),"persistent graph state validated"):return
 g.menu.continue_requested.emit()
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table) and not g.table.has_meta("guard_warming"),60000),"actual Continue remounts saved watch"):return
 t=g.table
 if not ck(v(t).get("node","")=="clarify" and v(t).serial==1 and t.supply.props.radio_story_count==0,"restored claimed line not replayed"):return
 if not ck(focus_radio(t),"restored physical radio reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return t.radio_reply.visible and is_instance_valid(button(t,1))),"restored choices reopen by physical action"):return
 await tap(button(t,1))
 if not ck(v(t).get("node","")=="instruction" and not t.radio_reply.visible,"second branch selects no-choice instruction; no continue button"):return
 if not ck(await wait_for(func():return t.supply.props.radio_story_count==1 and t.radio_caption.text.contains("Не выходите")),"automatic incoming instruction after squelch"):return
 var line_at:float=DayDirector.radio_status(t.night).changed
 await move_time(g,t,line_at+2.01)
 if not ck(await wait_for(func():return v(t).get("node","")=="confirm" and t.supply.props.radio_story_count==2),"auto-progress exactly at authored duration"):return
 if not ck(focus_radio(t),"confirm reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return is_instance_valid(button(t,0)) and t.radio_reply.visible),"terminal options available"):return
 await tap(button(t,0))
 if not ck(v(t).get("finished",false) and v(t).selected_text=="Вас понял." and not t.radio_reply.visible,"terminal choice keeps player text, no duplicate prompt"):return
 if not ck(t.radio_caption.text=="Вы · Вас понял.","terminal reply caption"):return
 await move_time(g,t,40.1)
 if not ck(await wait_for(func():return DayDirector.radio_status(t.night).get("id","")=="expiry"),"next queued broadcast starts"):return
 if not ck(focus_radio(t),"expiry response physically reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return t.radio_reply.visible),"pending expiry choices"):return
 await move_time(g,t,44.1)
 if not ck(status(t,"expiry")=="done" and not t.radio_reply.visible and not g.campaign_radio_choose("expiry","wait","yes"),"expired unanswered choice closes without effect"):return
 # Force a valid genuine warning after the third story has begun.
 t.night.radio=warning.duplicate(true)
 await move_time(g,t,float(warning.warn_at)-7.9)
 if not ck(await wait_for(func():return DayDirector.radio_status(t.night).get("id","")=="urgent"),"third authored broadcast active"):return
 if not ck(focus_radio(t),"urgent fixture radio reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return t.radio_reply.visible),"urgent fixture choice visible"):return
 var voice_count:int=t.supply.props.radio_story_count
 # Late frame/seek crosses both the warning trigger and its nominal 9s window.
 t.night.seconds=float(warning.warn_at)+9.5
 if not ck(not g.campaign_radio_choose("urgent","wait","yes"),"due urgent warning blocks stale tap even before mixer frame"):return
 await move_time(g,t,float(warning.warn_at)+9.5)
 if not ck(t.night.radio.warned and status(t,"urgent")=="done" and not t.radio_reply.visible,"real urgent raid warning interrupted graph"):return
 if not ck(t.supply.props.radio_voice.playing and t.supply.props.radio_story_token.is_empty() and t.supply.props.radio_story_count==voice_count,"urgent recorded warning not stopped or replaced"):return
 if not ck(not g.campaign_radio_choose("urgent","wait","yes"),"interrupted choice cannot be answered"):return
 if not ck(t.supply.props.urgent_radio_playing() and status(t,"after_urgent")=="queued" and DayDirector.radio_status(t.night).is_empty(),"late warning tail blocks new graph even after nominal window"):return
 t.supply.props.radio_voice.stop() # isolated fixture completes the physical clip
 t._radio_events()
 if not ck(await wait_for(func():return DayDirector.radio_status(t.night).get("id","")=="after_urgent" and t.supply.props.radio_story_count==voice_count+1),"queued graph resumes after actual urgent clip ends"):return
 if not ck(focus_radio(t),"physical radio reachable for unilateral end"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return t.radio_reply.visible and t.radio_reply.end_button.visible),"compact end-connection action available"):return
 await tap(t.radio_reply.end_button)
 if not ck(status(t,"after_urgent")=="done" and not t.radio_reply.visible,"player ends radio by real touch without replying"):return
 if not ck(t.night.day_director.events.any(func(e):return e.id=="after_urgent" and e.dialogue_state.aborted=="hangup" and e.dialogue_state.history.is_empty()),"unilateral radio end does not invent a choice"):return
 g.saving_allowed=false;g.queue_free();await frames(12)
 DirAccess.remove_absolute(save_path)
 print("RADIO_GRAPH_LIVE ",checks-bad,"/",checks)
 quit(0 if bad==0 else 1)
