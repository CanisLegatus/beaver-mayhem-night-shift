extends "res://tests/nightshift/story_phone_graph_live.gd"
## Real Day 3 saved campaign, with authored events only (no test override).
const Night=preload("res://scripts/jobs/guard_night.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const Enemy=preload("res://scripts/nightshift/enemy_director.gd")
const Incident=preload("res://scripts/jobs/guard_coordinated_incident.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Config=preload("res://scripts/nightshift/day_config.gd")
const StoryClock=preload("res://scripts/jobs/guard_shift_policy.gd")
const BookNotes=preload("res://scripts/nightshift/handover_notes.gd")
const News=preload("res://scripts/nightshift/newspaper_issue.gd")
const Layout=preload("res://scripts/nightshift/newspaper_page_layout.gd")
var save_path:="user://day3-live-%d.dat"%Time.get_ticks_usec()
func actor(t)->Dictionary:
 for row:Dictionary in t.night.thief_group.actors:
  if Group.observer(row) and row.get("scene_role","")=="coordinator":return row
 return {}
func advance_watch(g,t,end:float)->void:
 while float(t.night.seconds)<end-.000001:
  var dt:=minf(.5,end-float(t.night.seconds))
  Night.tick(t.night,dt,t._direct_exposure(t.night,int(t.night.get("current_bag",0))))
  Radio.step(t.night)
  t._coordinated_incident_tick()
  t._raid_events()
  t.yard.observe(t.night,dt);t.raid_cast.sync(t.night,dt)
 g._process(.01)
func pose_roof_view(t,where:Vector3)->bool:
 var walk=t.head_look.walk
 walk.active=true;walk.suspended=false;walk._reset_motion(Vector3(0.,0.,-15.9));walk._set_outdoor(true);walk._supervise_view()
 t.supply.props._sync_rear_environment()
 t.camera.global_position=t.yard.to_global(Vector3(0.,1.58,-15.9))
 t.camera.look_at(t.yard.to_global(where),Vector3.UP)
 var query:=PhysicsRayQueryParameters3D.create(t.camera.global_position,t.yard.to_global(where),1<<25)
 return t.camera.is_position_in_frustum(t.yard.to_global(where)) and t.yard.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate()
 g.save_path=save_path;root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual title menu"):return
 # Start a normal profile at the third chapter, same entry as after Day2 checkout.
 g.campaign_day=3;g.serial=2;g.completed=2;g.saving_allowed=true;g.profile_id="0123456789abcdef0123456789abcdef"
 g.menu.start_requested.emit()
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t) and t.night.seconds==0. and t.night.campaign.day==3,"actual normal Day3 entry warmup"):return
 if not ck(Loan.game_for(t.night)=="lights_out" and Loan.record(t.night,g.inventory).get("locked_variant")=="4x4","physical company Lights Out 4x4 loan"):return
 if not ck(DayDirector.valid(t.night.day_director) and Night.valid(t.night) and Campaign.valid(t.night.campaign),"actual authored plans valid at mount"):return
 var pages:Dictionary=News.issue(3,3)
 if not ck(pages.day==3 and pages.pages.size()==8 and pages.pages[0].headline=="Контрольные листы поступили на участки" and BookNotes.issue(3,3).pages.size()==3,"actual Day3 newspaper and cumulative handover notes"):return
 var chars:=0
 for article:Dictionary in pages.pages:
  chars+=article.text.length()
  for pt:int in [36,44]:
   var printed:Array=Layout.paginate({"content":article,"title":article.headline,"chapter":"legacy","page":0},pt,960,1024,38,930)
   var all:Array[String]=[]
   var fits:=true
   for pg in printed:
    for column in pg.columns:
     if int(pg.body_start)+column.size()*int(pg.step)>930:fits=false
     for line:String in column:all.append(line)
   if not ck(fits and " ".join(all).replace(" ","").replace("\n","")==article.text.replace(" ","").replace("\n",""),"Day3 true column pagination "+article.headline):return
 if not ck(chars>5000,"full illustrated Day3 issue"):return
 if not ck(focus_terminal(t),"physical check-in reachable"):return
 await tap(t.head_look.primary)
 if not ck(not t.checkin_waiting(),"real check-in touch"):return
 t.set_process(false)
 advance_watch(g,t,Campaign.CALL_AFTER)
 var hud=g.campaign_hud
 if not ck(await wait_for(func():return g.campaign_status().phase=="ringing" and hud.ringing),"mandatory boss rings first"):return
 if not ck(focus_phone(t),"mandatory phone reachable"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.subtitle_panel.visible and hud.subtitle_text.text.contains(Loan.code(t.night))),"real mandatory safe-code briefing"):return
 if not ck(await wait_for(func():return t.sound.checkout_voice_count>0 and t.sound.checkout_voice.stream==t.sound.PhoneVoice),"original boss voice preserved"):return
 if not ck(await wait_for(func():return not t.has_meta("campaign_phone_busy"),14000),"boss receiver lowers"):return
 var start:float=StoryClock.at_clock("21:30",Night.duration(t.night),t.night.clock_profile)
 advance_watch(g,t,start-.001)
 if not ck(DayDirector.call_status(t.night).is_empty(),"Palych not early"):return
 advance_watch(g,t,start)
 if not ck(Night.clock(t.night)=="21:30" and DayDirector.call_status(t.night).id=="palych_hello","intro rings at exact civil time"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Снять трубку","real Palych pickup"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.graph_choices._buttons.size()==2),"actual branching friendly intro"):return
 if not ck(await wait_for(func():return view(t).presented and t.sound.checkout_voice.stream==t.sound.PalychVoices[0]),"approved voice #1 plays on physical receiver"):return
 await tap(hud.graph_choices._buttons[1])
 if not ck(await wait_for(func():return view(t).node=="cards" and hud.graph_choices._buttons.size()==1),"selected actual cards branch"):return
 if not ck(await wait_for(func():return view(t).presented and t.sound.checkout_voice.stream==t.sound.PalychVoices[1]),"different authentic Palych recording plays"):return
 if not ck(away_from_phone(t),"leave telephone reach"):return
 if not ck(await wait_for(func():return not hud.graph_active and not hud.receiver_raised),"parked conversation"):return
 if not ck(Night.valid(t.night) and g.campaign_status().wins==0,"paused node full watch valid; no money/mission grant"):return
 g.save_local()
 if not ck(not FileAccess.get_file_as_bytes(save_path).is_empty(),"actual persistent save written"):return
 var before_node:Dictionary=view(t).duplicate(true)
 await tap(g.pause_hud.pause_button);await tap(g.pause_hud.menu_button)
 if not ck(await wait_for(func():return g.mode=="menu" and is_instance_valid(g.menu)),"save and exit to title"):return
 g.shift={}
 g.restore_local()
 if not ck(not g.shift.is_empty() and g.shift.night.campaign.day==3 and DayDirector.dialogue_view(DayDirector.call_status(g.shift.night))==before_node,"disk restore actual Day3 branch"):return
 g.menu.continue_requested.emit()
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table) and not g.table.has_meta("guard_warming"),60000),"real continue after saved Day3"):return
 t=g.table;hud=g.campaign_hud;t.set_process(false)
 if not ck(focus_phone(t) and t.head_look.primary.text=="Продолжить разговор","physical resume parked exact branch"):return
 var count:int=t.sound.checkout_voice_count
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.graph_choices._buttons.size()==1),"restored intro branch resumes"):return
 await create_timer(.5).timeout
 if not ck(t.sound.checkout_voice_count==count and view(t).node=="cards","heard line not replayed"):return
 await tap(hud.graph_choices._buttons[0])
 if not ck(await wait_for(func():return view(t).node=="bye" and hud.graph_choices._buttons.is_empty()),"real other-side ending"):return
 advance_watch(g,t,float(t.night.seconds)+7.)
 if not ck(await wait_for(func():return story_status(t,"palych_hello")=="done" and not hud.graph_active),"Palych hangs up remotely"):return
 var warning:float=StoryClock.at_clock("02:00",Night.duration(t.night),t.night.clock_profile)
 advance_watch(g,t,warning-.001)
 if not ck(story_status(t,"palych_warning")=="pending" and actor(t).is_empty(),"warning and coordinator not early"):return
 advance_watch(g,t,warning)
 if not ck(Night.clock(t.night)=="02:00" and DayDirector.call_status(t.night).id=="palych_warning","exact 02:00 warning"):return
 if not ck(focus_phone(t) and t.head_look.primary.text=="Снять трубку","real warning pickup"):return
 await tap(t.head_look.primary)
 if not ck(await wait_for(func():return hud.graph_active and hud.graph_choices._buttons.size()==2),"warning branch visible"):return
 await tap(hud.graph_choices._buttons[0])
 if not ck(await wait_for(func():return view(t).node=="warn_detail" and hud.graph_choices._buttons.is_empty()),"chosen warning branch ends remotely"):return
 advance_watch(g,t,float(t.night.seconds)+7.)
 if not ck(await wait_for(func():return story_status(t,"palych_warning")=="done" and not hud.graph_active),"warning ends without invented player answer"):return
 var due:float=Enemy.events_of(t.night,"coordinator")[0].at
 var idx:int=t.yard.coordinator_route_ids()[posmod(hash([t.night.seed,"day3_neighbor_roof"]),t.yard.coordinator_route_ids().size())]
 var shape:Dictionary=t.yard.cautious_shape(idx,-1)
 # Real external viewpoint; the back-of-house path cannot materialize in view.
 var walk=t.head_look.walk
 walk.set_physics_process(false);t.head_look.set_process(false)
 pose_roof_view(t,shape.points[-1]+Vector3.UP*.85)
 advance_watch(g,t,due-.001)
 if not ck(actor(t).is_empty() and not t.night.has(Incident.KEY),"roof actor absent before appointment"):return
 advance_watch(g,t,due)
 if not ck(Night.clock(t.night)=="02:30" and t.night.thief_group.scout_plan.is_empty() and t.night[Incident.KEY].event_id=="day3_neighbor_roof","exact civil 02:30 due time"):return
 var first_spawn:=-1.
 var first_cue:=-1.
 var first_roof:=-1.
 for i in range(1200):
  var row:=actor(t)
  if not row.is_empty():
   if first_spawn<0:first_spawn=t.night.seconds
   var sample:Dictionary=t.yard.cautious_route_sample(row.route,-1,float(row.watch.progress))
   var model:Node3D=t.raid_cast.body(row.id)
   if row.mode=="look" and sample.position.y>3. and is_instance_valid(model):
    if first_roof<0:first_roof=t.night.seconds
    if t.night[Incident.KEY].phase=="signal" and t.supply.props.scout_cue_count==1:
     first_cue=t.night.seconds;break
  advance_watch(g,t,float(t.night.seconds)+.1)
 if not ck(first_spawn>=due and first_cue>=first_roof and first_roof>=first_spawn and not actor(t).is_empty(),"actual coordinator reaches neighboring roof and sends physical radio cue"):return
 print("ROOF_COORDINATOR due=",due," spawn=",first_spawn," roof=",first_roof," radio_cue=",first_cue," civil=",Night.clock(t.night))
 if not ck(Night.valid(bytes_to_var(var_to_bytes(t.night))) and t.night[Incident.KEY].radio_sent and t.supply.props.scout_cue_count==1,"one authored coordinator, radio cue, real save-valid"):return
 g.saving_allowed=false;g.queue_free();await process_frame;await process_frame;DirAccess.remove_absolute(save_path)
 print("NIGHTSHIFT_DAY3_LIVE ",checks,"/ ",checks)
 quit()
