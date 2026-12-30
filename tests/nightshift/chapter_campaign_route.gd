extends SceneTree
# Integrated, noninteractive route. Uses the actual apartment exit ray,
# physical terminal/phone/door dispatch and accepted puzzle completion,
# but deterministically positions the walker and accelerates the late clock.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")
const PuzzleStore=preload("res://scripts/intellectual/shared/store.gd")
const Mechanical=preload("res://scripts/intellectual/mechanical/provider.gd")
const CardSession=preload("res://scripts/cards/shared/session.gd")
const CardStats=preload("res://scripts/cards/shared/stats.gd")
var passed:=0

func _initialize()->void:
 call_deferred("_probe")

func check(ok:bool,label:String)->bool:
 if not ok:
  printerr("FAIL campaign route: ",label);quit(1)
 else:
  passed+=1;print("PASS campaign route: ",label)
 return ok

func wait_for(predicate:Callable,ms:int=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if predicate.call():return true
  await process_frame
 return bool(predicate.call())

func focus_terminal(t)->bool:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(Vector3(-1.55,.032,-3.18))
 walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(t.CHECKIN_TARGET-eye,Vector3.UP),eye)
 t.camera.transform=pose
 head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
 return head.tool=="checkin" and t.guard_terminal_reached()

func focus_phone(t)->bool:
 var head=t.head_look;var walk=head.walk
 var at:Vector3=head._targets().phone[0]
 for delta:Vector3 in [Vector3(.58,0,.65),Vector3(-.60,0,.65),Vector3(.30,0,.82)]:
  walk._reset_motion(Vector3(at.x,.032,at.z)+delta)
  walk.active=true;walk.suspended=false;walk._set_outdoor(false)
  var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
  var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
  t.camera.transform=pose
  head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
  if head.tool=="phone" and head._campaign_phone_reachable():return true
 return false

func leave_apartment(instance,day:int)->bool:
 if not check(await wait_for(func():return instance.mode=="apartment" and is_instance_valid(instance.home_room)),"apartment mounted for day %d"%day):return false
 var apt=instance.home_room
 apt.body.position=Vector3(.56,0.,.85);apt.yaw=PI;apt.pitch=0.;apt._apply_look()
 await physics_frame
 if not check(apt.interact(),"real apartment door accepted"):return false
 if not check(await wait_for(func():return instance.mode=="intro",5000),"day title appears after completed headless warm handoff"):return false
 var prepared:Control=instance.table
 if not check(is_instance_valid(prepared) and not prepared.has_meta("guard_warming") and not prepared.can_process() and prepared.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"prepared watch stays suspended behind chapter"):return false
 if not check(instance.day_intro.day==day and instance.day_intro.day_label.text=="ДЕНЬ %d"%day and instance.day_intro.chapter_label.text==Campaign.title(day).to_upper(),"correct visible day and chapter"):return false
 if not check(instance.shift.night.campaign.day==day and instance.shift.night.seconds==0. and instance.shift.night.checkin.phase=="waiting","title precedes unmoving shift"):return false
 if not check(await wait_for(func():return instance.mode=="shift" and is_instance_valid(instance.table),15000),"title completes into guard site"):return false
 return check(instance.table==prepared and not prepared.has_meta("guard_warming") and not is_instance_valid(prepared.find_child("GuardShiftLoading",true,false)) and not instance.chapter_pending,"same watch, no second warm after title")

func brief(instance)->bool:
 var t=instance.table
 if not check(focus_terminal(t) and t.check_in(),"real terminal accepted check-in"):return false
 if not check(instance.campaign_status().phase=="awaiting","objective not assigned instantly"):return false
 if not check(await wait_for(func():return instance.campaign_status().phase=="ringing",12000),"call rings after measured active-time delay"):return false
 if not check(focus_phone(t) and t.head_look.primary.text=="Снять трубку","physical phone has incoming action"):return false
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_status().phase=="assigned","answer actually assigns campaign"):return false
 return check(await wait_for(func():return not t.has_meta("campaign_phone_busy"),14000),"briefing handset released")

func win_fifteen(instance)->bool:
 var t=instance.table
 var venue=t.intellectual_venue
 var record:=PuzzleStore.at(instance.inventory.intellectual_games,"guard","cabinet:fifteen")
 if not check(not record.is_empty(),"real persistent fifteen from cabinet"):return false
 # Legal one-move-left fixture: retain the original game provider, physical
 # item, mounted host, asynchronous apply path and actual victory signal.
 var state:=Mechanical.new_game("fifteen","4x4",777)
 state.tiles=range(1,15)+[0,15];state.proof=[15];state.moves=100
 record.variant="4x4";record.state=state;record.seed=777;record.moves=100;record.recorded=false
 if not check(Mechanical.validate(state) and venue.select_slot("int_slot_fifteen"),"take legal fifteen physical instance"):return false
 var walk=t.head_look.walk
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false)
 walk.active=true;walk.suspended=false;walk.sit()
 if not check(await wait_for(func():return t.is_at_table() and not t.view_in_motion,5000),"physical chair seating completed"):return false
 if not check(venue.open_carried(),"real placed puzzle opens"):return false
 if not check(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not venue.host.busy(),15000),"actual game host resumed"):return false
 var game=venue.host
 var legal:Array=Mechanical.legal_actions(game.record.state)
 var solve:Dictionary={}
 for action:Dictionary in legal:
  if action.get("type")=="slide" and action.get("args")==[15]:solve=action;break
 if not check(not solve.is_empty() and game.action_requested(solve),"legal winning move accepted"):return false
 if not check(await wait_for(func():return game.record.state.status=="won" and instance.campaign_status().wins==1,12000),"real victory awards mission once"):return false
 if not check(instance.campaign_status().earned==15 and instance.campaign_status().due_report,"payment accrued, not settled, report reminder active"):return false
 var earned:int=instance.campaign_status().earned
 t.close_guard_overlay()
 if not check(instance.campaign_status().earned==earned,"closing completed board does not duplicate reward"):return false
 if not check(venue.return_to_cabinet(),"completed puzzle safely returns to cabinet"):return false
 return true

func win_solitaire(instance)->bool:
 var t=instance.table
 # Real shared FreeCell session with a valid one-move-left layout. All
 # 52 actual card IDs remain conserved and provider validates the fixture.
 var session=CardSession.new()
 var id:=CardStats.allocate(instance.card_games.statistics)
 if not check(session.start("freecell","classic",99,{"mode":"random"},id),"real expanded FreeCell session"):return false
 var state:Dictionary=session.data.state
 for key:String in state.zones:
  state.zones[key]=[];state.hidden[key]=0
 for i in 3:state.zones["f%d"%i]=range(i*13,i*13+13)
 state.zones.f3=range(39,51);state.zones.t0=[51];state.score=51
 if not check(bool(session.provider.call("validate",state)),"legal final card fixture"):return false
 instance.card_games.slots["guard:solo"]={"session":session.data,"escrow":0,"settled":false}
 var walk=t.head_look.walk
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false)
 walk.active=true;walk.suspended=false;walk.sit()
 if not check(await wait_for(func():return t.is_at_table() and not t.view_in_motion,5000),"day2 physical chair seated"):return false
 if not is_instance_valid(t.card_game_host):t.open_card_games("solo")
 if not check(await wait_for(func():return is_instance_valid(t.card_game_host) and is_instance_valid(t.card_game_host.panel),12000),"physical solo host mounted"):return false
 var host=t.card_game_host
 var options:Array=host.session.provider.call("legal_actions",host.session.data.state,0)
 var finish:Dictionary={}
 for action:Dictionary in options:
  if action.get("from")=="t0" and action.get("to")=="f3":finish=action;break
 if not check(not finish.is_empty(),"legal final foundation move"):return false
 host.panel.action_requested.emit(finish)
 if not check(await wait_for(func():return instance.campaign_status().wins==1 and instance.campaign_status().earned==15,8000),"actual solitaire win credited once"):return false
 if t.guard_overlay_open():t.close_guard_overlay()
 return check(instance.campaign_status().due_report,"day2 report reminder")

func report_win(instance)->bool:
 var t=instance.table
 if not check(focus_phone(t) and t.head_look.primary.text=="Отзвониться","physical report action available"):return false
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_status().mission_passed,"actual report accepted"):return false
 return check(await wait_for(func():return not t.has_meta("campaign_phone_busy"),14000),"report handset released")

func checkout(instance,expect_success:bool,next_day:int)->bool:
 var t=instance.table;var n:Dictionary=t.night
 if not check(not n.finished,"still active before accelerated tail"):return false
 Night.tick(n,Night.duration(n)-float(n.seconds))
 if not check(n.finished and Night.valid(n,true),"model reaches valid end of shift"):return false
 t._begin_morning()
 var breakdown:=Ledger.breakdown(n);var money_before:int=instance.money
 if not check(Campaign.passed(n)==expect_success,"expected checkout mission result"):return false
 if not check((breakdown.mission_penalty==0) if expect_success else (breakdown.mission_penalty==roundi(float(breakdown.gross-breakdown.penalty)/2.0)),"extra penalty folded into full settlement"):return false
 if not check(focus_terminal(t) and t.check_out(),"real terminal accepted checkout"):return false
 if not check(instance.campaign_day==next_day and instance.money==money_before+Ledger.breakdown(n).paid,"campaign advances or repeats and paid exactly once"):return false
 if not check(not t.check_out(),"duplicate checkout rejected"):return false
 if not check(await wait_for(func():return t.shift_phone_ringing(),16000),"existing checkout phone still rings"):return false
 if not check(focus_phone(t) and t.answer_shift_phone(),"physical checkout phone still answers"):return false
 if not check(await wait_for(func():return n.payroll.checkout=="receipt",18000),"existing checkout receipt produced"):return false
 if not check(Ledger.receipt(n).contains("ЗАЧТЕНО · доклад принят") if expect_success else Ledger.receipt(n).contains("НЕ ЗАЧТЕНО"),"mission outcome on actual receipt"):return false
 if t.guard_overlay_open():t.close_guard_overlay()
 return true

func cross_exit(instance)->bool:
 var t=instance.table;var walk=t.head_look.walk;var head=t.head_look
 walk._reset_motion(Vector3(5.15,.032,-17.05));walk.active=true;walk.suspended=false;walk._set_outdoor(true)
 head.looking=true;head.yaw=0.;head.pitch=0.
 if not check(walk.gate_action_visible(),"exit gate action available"):return false
 walk.toggle_gate()
 if not check(await wait_for(func():return walk.gate_open and walk.gate.rotation.y>1.10,4000),"actual gate opened"):return false
 var press:=InputEventScreenTouch.new()
 press.index=7;press.position=Vector2(145,410);press.pressed=true
 var drag:=InputEventScreenDrag.new()
 drag.index=7;drag.position=Vector2(145,345);drag.relative=Vector2(0,-65)
 if not check(walk.input(press) and walk.input(drag) and walk.controls.move_axis.y<-.9,"real shared movement pad holds forward"):return false
 return check(await wait_for(func():return instance.mode=="apartment",7000),"walking across physical exit returns home")

func _probe()->void:
 root.size=Vector2i(1200,540)
 var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
 var instance=main.instantiate()
 root.add_child(instance);current_scene=instance
 if not check(await wait_for(func():return instance.mode=="menu" and is_instance_valid(instance.menu)),"real front menu"):return
 if not check(not instance.saving_allowed,"isolated QA profile"):return
 instance.menu.start_requested.emit()
 if not await leave_apartment(instance,1):return
 if not await brief(instance):return
 if not await win_fifteen(instance):return
 if not await report_win(instance):return
 # Persist to a disposable file and use the exact root restore path.
 var path:="user://night-shift-campaign-route-%d.dat"%Time.get_ticks_usec()
 instance.save_path=path;instance.saving_allowed=true;instance.save_local()
 var cold=load("res://scripts/nightshift/root.gd").new();cold.save_path=path;cold.restore_local()
 if not check(cold.campaign_day==1 and cold.shift.night.campaign.phase=="reported" and cold.shift.night.campaign.earned==15,"cold restore keeps report and credited win"):return
 cold.free();instance.saving_allowed=false;DirAccess.remove_absolute(path)
 if not await checkout(instance,true,2):return
 if not await cross_exit(instance):return
 if not await leave_apartment(instance,2):return
 if not await brief(instance):return
 if not await win_solitaire(instance):return
 if not await report_win(instance):return
 if not await checkout(instance,true,2):return
 if not await cross_exit(instance):return
 if not await leave_apartment(instance,2):return
 if not await brief(instance):return
 if not await checkout(instance,false,2):return
 if not await cross_exit(instance):return
 if not await leave_apartment(instance,2):return
 print("CHAPTER_CAMPAIGN_ROUTE ",passed," passed")
 print("CHAPTER_CAMPAIGN_ROUTE_OK")
 instance.queue_free();current_scene=null
 for i in 6:await process_frame
 quit(0)
