extends SceneTree
## The actual shift, physical safe keypad, guard tabletop and persistent kit.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
var passed:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 if ok:passed+=1;print("PASS physical loan: ",label)
 else:failed+=1;printerr("FAIL physical loan: ",label);quit(1)
 return ok
func wait_for(pred:Callable,ms:=20000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return bool(pred.call())
func tap(c:Control)->void:
 var point:=c.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=point;event.index=4;event.pressed=pressed
  root.push_input(event,true);await process_frame
 for i in 3:await process_frame
func aim(t,target:Vector3,pos:Vector3)->void:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func button(panel:Control,text:String)->Button:
 for n in panel.find_children("*","Button",true,false):
  if n.text==text:return n
 return null
func focus_safe(t)->bool:
 var at:Vector3=t.company_cell.target_position()
 for delta:Vector3 in [Vector3(-.78,0,.03),Vector3(-.90,0,.20),Vector3(-.86,0,-.18),Vector3(-1.03,0,.05)]:
  aim(t,at,Vector3(at.x,.032,at.z)+delta)
  if t.head_look.tool=="company_loan":return true
 return false
func focus_desk(t)->void:aim(t,t.board_world(Vector3(0.,.85,0.)),Vector3(.24,.032,-2.90))
func _test()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual front menu"):return
 for i in 8:await process_frame
 await tap(g.menu._new)
 if not ck(await wait_for(func():return g.mode!="menu"),"real new-shift menu button"):return
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t),"actual apartment door and warmed shift"):return
 Input.emulate_mouse_from_touch=false
 var head=t.head_look
 var id:String=g.campaign_loan_id()
 if not ck(not id.is_empty() and g.campaign_loan_record().location=="company","one company loan on day one"):return
 var private_id:String=g.inventory.grant_game_kit("cards52")
 aim(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 if not ck(head.tool=="checkin" and head.primary.visible,"actual check-in terminal target"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return Campaign.active(t.night)),"actual check-in touch"):return
 t.night.seconds=Campaign.CALL_AFTER
 if not ck(await wait_for(func():return Campaign.current(t.night).phase=="ringing"),"normal clock triggers phone"):return
 var phone:Vector3=t.supply.props.phone.global_position
 aim(t,phone,Vector3(-1.27,.032,-3.12))
 if not ck(head.tool=="phone" and head.primary.visible,"actual phone context"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return Campaign.current(t.night).phase=="assigned"),"actual phone touch assigns mission"):return
 if not ck(focus_safe(t) and head.primary.text=="Ввести код","safe reachable with physical targeting"):return
 await tap(head.primary)
 if not ck(t.guard_overlay_kind=="safe_code","actual touch opens keypad"):return
 var code:String=Loan.code(t.night)
 for digit:String in code:
  var key:=button(t.guard_overlay,digit)
  if not ck(is_instance_valid(key),"physical keypad digit"):return
  await tap(key)
 var enter:=button(t.guard_overlay,"✓")
 if not ck(is_instance_valid(enter),"keypad submit"):return
 await tap(enter)
 if not ck(await wait_for(func():return Loan.opened(t.night) and not t.guard_overlay_open()),"correct code opens original safe"):return
 if not ck(await wait_for(func():return t.company_cell.available()),"safe hinge completes before pickup"):return
 if not ck(focus_safe(t) and head.primary.text=="Взять футляр","physical case remains inside safe"):return
 await tap(head.primary)
 if not ck(g.inventory.game_kit(id).location=="inventory" and g.campaign_has_loan(),"pickup touch moves same loan into bag"):return
 focus_desk(t)
 if not ck(head.tool=="table_solo","actual desk target"):return
 await tap(head.primary)
 if not ck(t.guard_overlay_kind=="kit_picker","actual owned-kit selection"):return
 var pick:=button(t.guard_overlay,"Пятнашки · выдано")
 if not ck(is_instance_valid(pick),"loan from real inventory picker"):return
 await tap(pick)
 var venue=t.intellectual_venue
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not venue.host.busy()),"loan mounts physical Fifteen at table"):return
 var host=venue.host
 if not ck(host.record.id==id and g.inventory.game_kit_at("solo").id==id,"same physical ID on desk"):return
 var choices:Array=host.provider.legal_actions(host.record.state,0)
 if not ck(not choices.is_empty() and host.action_requested(choices[0]),"legal puzzle action through actual host"):return
 if not ck(await wait_for(func():return not host.busy()),"game worker completes"):return
 var state:Dictionary=host.record.state.duplicate(true)
 t.close_guard_overlay()
 if not ck(await wait_for(func():return not t.view_in_motion and is_instance_valid(venue.parked_host)),"actual close parks physical puzzle"):return
 focus_desk(t)
 if not ck(head.secondary.visible and head.secondary.text=="Забрать","standing at desk offers pickup"):return
 await tap(head.secondary)
 if not ck(g.inventory.game_kit(id).location=="inventory" and g.inventory.game_kit(id).state==state,"actual pickup preserves exact puzzle state"):return
 focus_desk(t);await tap(head.primary)
 if not ck(t.guard_overlay_kind=="kit_picker","reopen real kit picker"):return
 pick=button(t.guard_overlay,"Пятнашки · выдано")
 if not ck(is_instance_valid(pick),"same issued case remains selectable"):return
 await tap(pick)
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not venue.host.busy()),"same case remounts physical table"):return
 if not ck(venue.host.record.id==id and venue.host.record.state==state,"same instance and exact game state after re-place"):return
 t.close_guard_overlay();await wait_for(func():return not t.view_in_motion)
 g._return_to_front()
 if not ck(await wait_for(func():return g.mode=="menu" and is_instance_valid(g.menu)),"normal return to menu"):return
 g.start_shift()
 if not ck(await wait_for(func():return g.mode=="apartment"),"start next watch goes back to real apartment"):return
 if not ck(g.inventory.game_kit(id).is_empty() and not g.inventory.game_kit(private_id).is_empty(),"new normal watch withdraws only company loan, private kit retained"):return
 g.saving_allowed=false;g.queue_free();await process_frame;await process_frame
 print("PHYSICAL_LOAN_LIVE ",passed," passed, ",failed," failed")
 quit(int(failed>0))
