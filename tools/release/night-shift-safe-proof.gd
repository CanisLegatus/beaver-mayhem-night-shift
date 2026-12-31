extends SceneTree
# Company issue route. Uses the actual apartment exit ray, physical company tray,
# physical terminal/phone/door dispatch and accepted puzzle completion,
# but deterministically positions the walker and accelerates the late clock.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const CampaignLoan=preload("res://scripts/nightshift/campaign_loan.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")
const PuzzleStore=preload("res://scripts/intellectual/shared/store.gd")
const Mechanical=preload("res://scripts/intellectual/mechanical/provider.gd")
const CardSession=preload("res://scripts/cards/shared/session.gd")
const CardStats=preload("res://scripts/cards/shared/stats.gd")
var passed:=0
var personal_puzzle_id:=""
var personal_deck_id:=""
var personal_solo:Dictionary={}
var capture_folder:=""

func _initialize()->void:
 call_deferred("_probe")

func check(ok:bool,label:String)->bool:
 if not ok:
  printerr("FAIL company route: ",label);quit(1)
 else:
  passed+=1;print("PASS company route: ",label)
 return ok

func wait_for(predicate:Callable,ms:int=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if predicate.call():return true
  await process_frame
 return bool(predicate.call())

func capture(name:String)->void:
 if capture_folder.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img!=null and not img.is_empty():img.save_png(capture_folder.path_join(name+".png"))

func focus_company(t)->bool:
 var cell=t.company_cell
 if not is_instance_valid(cell):return false
 var at:Vector3=cell.target_position()
 var head=t.head_look;var walk=head.walk
 for delta:Vector3 in [Vector3(-.78,0,.03),Vector3(-.90,0,.20),Vector3(-.86,0,-.18),Vector3(-1.03,0,.05)]:
  walk._reset_motion(Vector3(at.x,.032,at.z)+delta)
  walk.active=true;walk.suspended=false;walk._set_outdoor(false)
  var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
  var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
  t.camera.transform=pose
  head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
  if head.tool=="company_loan":return true
 return false

func cold_safe(instance,opened:bool,taken:bool)->bool:
 var save:="user://safe-proof-%d.dat"%Time.get_ticks_usec()
 instance.save_path=save;instance.saving_allowed=true;instance.save_local()
 var cold=load("res://scripts/nightshift/root.gd").new()
 cold.save_path=save;cold.restore_local()
 var ok:bool=not cold.shift.is_empty() and CampaignLoan.code(cold.shift.night)==CampaignLoan.code(instance.shift.night) and CampaignLoan.opened(cold.shift.night)==opened and CampaignLoan.taken(cold.shift.night,cold.inventory)==taken
 cold.free();instance.saving_allowed=false;DirAccess.remove_absolute(save)
 return ok

func tap_key(t,key:String)->bool:
 for node in t.guard_overlay.find_children("*","Button",true,false):
  if node is Button and node.text==key:node.pressed.emit();return true
 return false

func pick_company(instance,day:int)->bool:
 var t=instance.table
 var assigned_id:String=instance.campaign_loan_id()
 var code:=CampaignLoan.code(instance.shift.night)
 if not check(code.length()==4 and not instance.campaign_safe_open(),"registered code, closed safe"):return false
 if DisplayServer.get_name()=="headless" and not check(cold_safe(instance,false,false),"cold root restore locked safe"):return false
 if not check(focus_company(t) and t.head_look.primary.text=="Ввести код","safe target and keypad action"):return false
 await capture("day%d-closed"%day)
 t.head_look.primary.pressed.emit()
 if not check(t.guard_overlay_kind=="safe_code","keypad mounted"):return false
 await capture("day%d-keypad"%day)
 for digit in "0000":
  if not tap_key(t,digit):return false
 tap_key(t,"✓")
 if not check(not instance.campaign_safe_open() and instance.safe_display.text=="НЕВЕРНЫЙ КОД","wrong code rejected"):return false
 tap_key(t,"Отмена")
 if not check(not t.guard_overlay_open() and not instance.campaign_safe_open(),"cancel leaves safe locked"):return false
 if not check(focus_company(t),"refocus after cancel"):return false
 t.head_look.primary.pressed.emit()
 for digit in code:
  if not tap_key(t,digit):return false
 tap_key(t,"✓")
 if not check(instance.campaign_safe_open() and not t.guard_overlay_open(),"correct code opens safe"):return false
 if not check(await wait_for(func():return t.company_cell.available(),10000),"door fully opened before pickup"):return false
 if DisplayServer.get_name()=="headless" and not check(cold_safe(instance,true,false),"cold root restore open unclaimed safe"):return false
 if not check(focus_company(t),"open safe target"):return false
 await capture("day%d-open"%day)
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_loan_id()==assigned_id and instance.campaign_has_loan() and not t.company_cell.kit.visible,"physical pickup only after unlocking"):return false
 await capture("day%d-empty"%day)
 if not check(focus_company(t),"empty safe target"):return false
 t.head_look.primary.pressed.emit()
 if not check(not instance.campaign_safe_open(),"close empty safe"):return false
 if DisplayServer.get_name()=="headless" and not check(cold_safe(instance,false,true),"cold root restore empty closed safe"):return false
 return true

func own_ok(instance)->bool:
 var own_puzzle:Dictionary=instance.inventory.game_kit(personal_puzzle_id)
 var own_deck:Dictionary=instance.inventory.game_kit(personal_deck_id)
 return not own_puzzle.is_empty() and not own_deck.is_empty() and not bool(own_puzzle.get("loan",true)) and own_puzzle.get("state",{}).get("seed")==31337 and not bool(own_deck.get("loan",true)) and instance.card_games.slots.get("guard:kit:%s:solo"%personal_deck_id,{})==personal_solo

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
 if not check(await wait_for(func():return is_instance_valid(instance.table) or is_instance_valid(instance.day_intro),40000),"departure starts load and title transition"):return false
 if not check(instance.shift.night.campaign.day==day and instance.shift.night.seconds==0. and instance.shift.night.checkin.phase=="waiting","title precedes unmoving shift"):return false
 if not check(await wait_for(func():return instance.mode=="intro" and is_instance_valid(instance.day_intro) and is_instance_valid(instance.table),45000),"warmed watch title appears"):return false
 var prepared:Control=instance.table
 if not check(not prepared.has_meta("guard_warming") and not prepared.can_process() and prepared.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED and instance.day_intro.day==day and instance.day_intro.chapter_label.text==Campaign.title(day).to_upper(),"correct chapter on suspended prepared watch, after warm"):return false
 if not check(await wait_for(func():return instance.mode=="shift" and is_instance_valid(instance.table) and not instance.table.has_meta("guard_warming") and not is_instance_valid(instance.day_intro),45000),"title and genuine guard prewarm complete"):return false
 return check(instance.table==prepared and instance.table.is_visible_in_tree() and instance.shift.night.seconds==0. and not instance.chapter_pending,"first playable guard state before clock starts, no second mount")

func brief(instance)->bool:
 var t=instance.table
 if not check(focus_terminal(t) and t.check_in(),"real terminal accepted check-in"):return false
 if not check(instance.campaign_status().phase=="awaiting","objective not assigned instantly"):return false
 if not check(await wait_for(func():return instance.campaign_status().phase=="ringing",12000),"call rings after measured active-time delay"):return false
 if not check(focus_phone(t) and t.head_look.primary.text=="Снять трубку","physical phone has incoming action"):return false
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_status().phase=="assigned","answer actually assigns campaign"):return false
 return check(await wait_for(func():return not t.has_meta("campaign_phone_busy"),14000),"briefing handset released")

func place_company(t,caption:String)->bool:
 t.open_table_kit("solo")
 if not await wait_for(func():return t.guard_overlay_kind=="kit_picker" and is_instance_valid(t.guard_overlay),5000):return false
 for node in t.guard_overlay.find_children("*","Button",true,false):
  if node is Button and node.text.contains(caption) and node.text.contains("выдано"):
   node.pressed.emit()
   return true
 return false

func win_fifteen(instance)->bool:
 var t=instance.table
 var venue=t.intellectual_venue
 var loan_id:String=instance.campaign_loan_id()
 var record:Dictionary=instance.inventory.game_kit(loan_id)
 if not check(not record.is_empty() and record.get("location")=="inventory","real issued fifteen in bag"):return false
 # Legal one-move-left fixture: retain the original game provider, physical
 # item, mounted host, asynchronous apply path and actual victory signal.
 var state:=Mechanical.new_game("fifteen","4x4",777)
 state.tiles=range(1,15)+[0,15];state.proof=[15];state.moves=100
 record.variant="4x4";record.state=state;record.seed=777;record.moves=100;record.recorded=false
 if not check(Mechanical.validate(state),"legal fifteen physical instance"):return false
 var walk=t.head_look.walk
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false)
 walk.active=true;walk.suspended=false;walk.sit()
 if not check(await wait_for(func():return t.is_at_table() and not t.view_in_motion,5000),"physical chair seating completed"):return false
 if not check(await place_company(t,"Пятнашки"),"actual issued puzzle picker button places and opens loan"):return false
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
 if not check(instance.inventory.game_kit(loan_id).get("location")=="guard" and instance.inventory.game_kit(loan_id).get("anchor")=="workbench","issued puzzle stays physically laid after closing"):return false
 await capture("day1-placed-game")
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
 var loan_id:String=instance.campaign_loan_id()
 instance.card_games.slots["guard:kit:%s:solo"%loan_id]={"session":session.data,"escrow":0,"settled":false}
 var walk=t.head_look.walk
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false)
 walk.active=true;walk.suspended=false;walk.sit()
 if not check(await wait_for(func():return t.is_at_table() and not t.view_in_motion,5000),"day2 physical chair seated"):return false
 if not check(await place_company(t,"Карты"),"actual issued card picker button places loan deck"):return false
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
 if not check(instance.campaign_status().due_report and instance.card_games.slots.has("guard:kit:%s:solo"%loan_id),"issued solitaire isolated, report reminder"):return false
 await capture("day2-placed-deck")
 return true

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
 # The common FPS input refactor made walk.axis a read-only view. Drive
 # its real left joystick press/drag instead of assigning the old field.
 var press:=InputEventScreenTouch.new();press.index=7;press.position=Vector2(100,400);press.pressed=true
 var drag:=InputEventScreenDrag.new();drag.index=7;drag.position=Vector2(100,330);drag.relative=Vector2(0,-70)
 if not check(walk.input(press) and walk.input(drag) and walk.axis.y<-.9 and walk.pointer==7,"real shared touchscreen joystick claims movement"):return false
 var moved:=await wait_for(func():return instance.mode=="apartment",7000)
 if not moved and is_instance_valid(walk):
  print("EXIT_DIAG pos=",walk.body.position," previous=",walk.previous_position," axis=",walk.axis," active=",walk.active," can_move=",walk._can_move()," input_paused=",walk.input_paused," gate_open=",walk.gate_open," for_exit=",walk.gate_opened_for_exit," crossed=",walk.has_crossed_exit()," angle=",walk.gate.rotation.y," yaw=",head.yaw," overlay=",t.guard_overlay_kind," supply=",t.supply.mode," view=",t.view_in_motion," asleep=",t._guard_asleep()," mode=",instance.mode)
 return check(moved,"walking across physical exit returns home")

func _probe()->void:
 root.size=Vector2i(1200,540)
 capture_folder=OS.get_environment("NS_LOAN_CAPTURE_DIR")
 if not capture_folder.is_empty():DirAccess.make_dir_recursive_absolute(capture_folder)
 var day:=clampi(int(OS.get_environment("NS_LOAN_DAY")),1,2)
 var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
 var instance=main.instantiate();root.add_child(instance);current_scene=instance
 await process_frame
 instance.campaign_day=day
 instance.shift=Night.create_shift(0,1234567+day)
 instance.shift.night[Campaign.KEY]=Campaign.create(day)
 instance._mount_shift()
 var t=instance.table
 var warm=t.find_child("GuardShiftLoading",true,false)
 if is_instance_valid(warm):
  warm.free();t.remove_meta("guard_warming");t.process_mode=Node.PROCESS_MODE_INHERIT
 # This capture harness skips only deferred software GL prewarm.
 for i in 4:await process_frame
 if not check(focus_company(t) and not instance.campaign_pickup_loan(),"closed safe blocks pickup before briefing"):return
 if not check(focus_terminal(t) and t.check_in(),"actual check-in"):return
 t.night.seconds=Campaign.CALL_AFTER
 instance._process(.01)
 if not check(focus_phone(t) and t.head_look.primary.text=="Снять трубку","briefing telephone target"):return
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_status().subtitle.contains(CampaignLoan.code(t.night)),"briefing contains saved four-digit code"):return
 instance.campaign_hud.status_age=0.;instance.campaign_hud._process(.1)
 await capture("day%d-phone-code"%day)
 instance.campaign_hud._end_call()
 if not check(focus_phone(t) and t.head_look.primary.text=="Уточнить код","repeat code phone action"):return
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_status().subtitle.contains(CampaignLoan.code(t.night)),"repeat gives exact same code"):return
 instance.campaign_hud._process(.1)
 instance.campaign_hud._end_call()
 if not await pick_company(instance,day):return
 var copy:Dictionary=bytes_to_var(var_to_bytes(instance.shift.night))
 if not check(CampaignLoan.unlocked(copy) and not CampaignLoan.opened(copy) and CampaignLoan.code(copy)==CampaignLoan.code(instance.shift.night),"empty closed state persisted"):return
 print("NIGHT_SHIFT_SAFE_OK")
 instance.queue_free();current_scene=null
 await process_frame
 quit(0)

func _old_probe()->void:
 root.size=Vector2i(1200,540)
 var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
 var instance=main.instantiate()
 root.add_child(instance);current_scene=instance
 if not check(await wait_for(func():return instance.mode=="menu" and is_instance_valid(instance.menu)),"real front menu"):return
 if not check(not instance.saving_allowed,"isolated QA profile"):return
 capture_folder=OS.get_environment("NS_LOAN_CAPTURE_DIR")
 if not capture_folder.is_empty():DirAccess.make_dir_recursive_absolute(capture_folder)
 personal_puzzle_id=instance.inventory.grant_game_kit("fifteen",false)
 personal_deck_id=instance.inventory.grant_game_kit("cards",false)
 if not check(not personal_puzzle_id.is_empty() and not personal_deck_id.is_empty(),"personal copies granted separately"):return
 var own:Dictionary=instance.inventory.game_kit(personal_puzzle_id)
 own.variant="4x4";own.state=Mechanical.new_game("fifteen","4x4",31337);own.seed=31337
 var own_session=CardSession.new()
 if not check(own_session.start("freecell","classic",31337,{"mode":"random"},CardStats.allocate(instance.card_games.statistics)),"valid personal solitaire session"):return
 personal_solo={"session":own_session.data,"escrow":0,"settled":false}
 instance.card_games.slots["guard:kit:%s:solo"%personal_deck_id]=personal_solo.duplicate(true)
 instance.menu.start_requested.emit()
 if not await leave_apartment(instance,1):return
 if not await brief(instance):return
 if not await pick_company(instance,1):return
 var loan1:String=instance.campaign_loan_id()
 if not await win_fifteen(instance):return
 if not await report_win(instance):return
 # Persist to a disposable file and use the exact root restore path.
 var path:="user://night-shift-company-route-%d.dat"%Time.get_ticks_usec()
 instance.save_path=path;instance.saving_allowed=true;instance.save_local()
 var cold=load("res://scripts/nightshift/root.gd").new();cold.save_path=path;cold.restore_local()
 if not check(cold.campaign_day==1 and cold.shift.night.campaign.phase=="reported" and cold.shift.night.campaign.earned==15,"cold restore keeps report and credited win"):return
 if not check(CampaignLoan.prepare(cold.shift.night,cold.inventory,cold.card_games)==loan1 and cold.inventory.game_kit(loan1).get("location")=="guard" and own_ok(cold),"cold restore keeps same laid company item and own games"):return
 cold.free();instance.saving_allowed=false;DirAccess.remove_absolute(path)
 if not await checkout(instance,true,2):return
 if not check(not instance.inventory.game_kit(loan1).is_empty(),"item remains until actual exit"):return
 if not await cross_exit(instance):return
 if not check(instance.inventory.game_kit(loan1).is_empty() and own_ok(instance),"physical return removes only loan, preserves private kit and party"):return
 if not await leave_apartment(instance,2):return
 if not await brief(instance):return
 if not await pick_company(instance,2):return
 var loan2:String=instance.campaign_loan_id()
 if not check(loan2!=loan1,"next watch gets separate issue identity"):return
 if not await win_solitaire(instance):return
 if not await report_win(instance):return
 if not await checkout(instance,true,2):return
 if not await cross_exit(instance):return
 if not check(instance.inventory.game_kit(loan2).is_empty() and not instance.card_games.slots.has("guard:kit:%s:solo"%loan2) and own_ok(instance),"day2 loan and its own session vanish; personal session stays"):return
 if not await leave_apartment(instance,2):return
 if not await brief(instance):return
 if not await pick_company(instance,2):return
 var abandoned:String=instance.campaign_loan_id()
 instance.show_menu()
 if not check(instance.menu._new.visible and not instance.inventory.game_kit(abandoned).is_empty(),"abandoned watch still preserved by menu"):return
 instance.menu._new.pressed.emit()
 if not check(is_instance_valid(instance.menu.find_child("ConfirmNewShift",true,false)) and not instance.inventory.game_kit(abandoned).is_empty(),"real restart dialog cannot revoke loan before confirmation"):return
 instance.menu.find_child("Back",true,false).pressed.emit()
 if not check(instance.mode=="menu" and not instance.shift.is_empty() and not instance.inventory.game_kit(abandoned).is_empty() and own_ok(instance),"cancel preserves same loan and private games"):return
 instance.menu._new.pressed.emit()
 instance.menu.find_child("ConfirmNewShift",true,false).pressed.emit()
 if not check(await wait_for(func():return instance.mode=="apartment",10000),"confirmed new watch starts apartment"):return
 if not check(instance.inventory.game_kit(abandoned).is_empty() and own_ok(instance),"new shift discards only abandoned company loan"):return
 if not await leave_apartment(instance,2):return
 if not await brief(instance):return
 var failed_id:String=instance.campaign_loan_id()
 if not check(failed_id!=abandoned and instance.campaign_loan_record().get("location")=="company","repeat receives fresh loan without duplication"):return
 if not await checkout(instance,false,2):return
 if not await cross_exit(instance):return
 if not check(instance.inventory.game_kit(failed_id).is_empty() and own_ok(instance),"failed replay withdraws untouched loan and preserves private items"):return
 print("NIGHT_SHIFT_COMPANY_LOAN_ROUTE ",passed," passed")
 print("NIGHT_SHIFT_COMPANY_LOAN_ROUTE_OK")
 instance.queue_free();current_scene=null
 for i in 6:await process_frame
 quit(0)
