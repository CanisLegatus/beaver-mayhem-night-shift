extends SceneTree
## The actual shift, physical safe keypad, guard tabletop and persistent kit.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
const Lights=preload("res://scripts/intellectual/logic/lights_out.gd")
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
func target_day()->int:return 1
func _test()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual front menu"):return
 for i in 8:await process_frame
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 if target_day()==1:await tap(g.menu._new)
 else:
  g.campaign_day=target_day();g.serial=target_day()-1;g.completed=target_day()-1
  g.menu.start_requested.emit()
 if not ck(await wait_for(func():return g.mode!="menu"),"real new-shift menu button"):return
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t),"actual apartment door and warmed shift"):return
 Input.emulate_mouse_from_touch=false
 var head=t.head_look
 var id:String=g.campaign_loan_id()
 if not ck(not id.is_empty() and g.campaign_loan_record().location=="company","one company loan on target day"):return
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
 if target_day()>1:
  var print_name:="Printed Mastermind lid" if target_day()==2 else "Printed Lights Out lid"
  var printed:MeshInstance3D=t.company_cell.kit.find_child(print_name,true,false)
  if not ck(is_instance_valid(printed) and t.company_cell.kit.find_child("Printed Fifteen lid",true,false)==null,"unique actual puzzle case with surface print"):return
  var actual:Image=printed.material_override.albedo_texture.get_image()
  var base:=Image.new()
  var svg:String=t.company_cell._mastermind_art() if target_day()==2 else t.company_cell._lights_art()
  base.load_svg_from_string(svg);base.convert(Image.FORMAT_RGBA8)
  var changed:=0
  for y in range(345,393):
   for x in range(46,138):
    if actual.get_pixel(x,y)!=base.get_pixel(x,y):changed+=1
  if not ck(changed>500,"actual UV albedo contains composited EvoCorp ink, %d pixels"%changed):return
 await tap(head.primary)
 if not ck(g.inventory.game_kit(id).location=="inventory" and g.campaign_has_loan(),"pickup touch moves same loan into bag"):return
 focus_desk(t)
 if not ck(head.tool=="table_solo","actual desk target"):return
 await tap(head.primary)
 if not ck(t.guard_overlay_kind=="kit_picker","actual owned-kit selection"):return
 var title:=["Пятнашки · выдано","Mastermind · выдано","Lights Out · выдано"][target_day()-1] as String
 var pick:=button(t.guard_overlay,title)
 if not ck(is_instance_valid(pick),"loan from real inventory picker"):return
 await tap(pick)
 var venue=t.intellectual_venue
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not venue.host.busy()),"loan mounts physical puzzle at table"):return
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
 pick=button(t.guard_overlay,title)
 if not ck(is_instance_valid(pick),"same issued case remains selectable"):return
 await tap(pick)
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not venue.host.busy()),"same case remounts physical table"):return
 if not ck(venue.host.record.id==id and venue.host.record.state==state,"same instance and exact game state after re-place"):return
 if target_day()>1:
  # Raised geometry must remain playable from the actual shared desk camera
  # at both phone aspect ratios. Verify physical ray picking after the reframe.
  for frame_size:Vector2i in [Vector2i(960,540),Vector2i(1200,540)]:
   root.size=frame_size
   await process_frame;await process_frame;g._fit_shift_frame()
   venue._reframe_table()
   if not ck(await wait_for(func():return not t.view_in_motion),"shared table camera settles at %s"%frame_size):return
   var surface:Node3D=venue.host.surface
   var camera:Camera3D=t.camera
   var bounds:=Rect2(Vector2(2,2),Vector2(t.viewport.size)-Vector2(4,4))
   var all_visible:=true
   var all_picked:=true
   for target:Dictionary in surface.targets:
    var r:Rect2=target.rect
    var center:=r.get_center()
    var point:=camera.unproject_position(surface.to_global(surface._pos(center,surface.board_height)))
    all_visible=all_visible and bounds.has_point(point)
    all_picked=all_picked and surface._point(point).distance_to(center)<.002
    for corner:Vector2 in [r.position,r.end,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y)]:
     all_visible=all_visible and bounds.has_point(camera.unproject_position(surface.to_global(surface._pos(corner,surface.board_height))))
   if not ck(all_visible and all_picked and not surface.targets.is_empty(),"all physical controls in frame and reachable at %s"%frame_size):return
 if target_day()==2:
  host=venue.host
  if not ck(host.record.variant=="code4" and host.record.state.n==4 and host.record.state.colors==6 and host.record.state.limit==10,"issued Mastermind uses classic 4×6, ten guesses"):return
  if not ck(not host.begin("setter") and not host.begin("code5"),"issued kit cannot switch away from assigned variant"):return
  if not ck(g.campaign_status().wins==0,"attempts do not grant mission wins"):return
  while not host.record.state.draft.is_empty():
   if not ck(host.action_requested({"type":"back"}),"clear draft using actual legal action"):return
   await wait_for(func():return not host.busy())
  # Read solution only in QA, submit through normal physical game's async host.
  for color in host.record.state.secret.duplicate():
   if not ck(host.action_requested({"type":"peg","color":color}),"submit actual colored peg"):return
   await wait_for(func():return not host.busy())
  if not ck(host.action_requested({"type":"submit"}),"submit legal complete guess"):return
 elif target_day()==3:
  host=venue.host
  if not ck(host.record.variant=="4x4" and host.record.state.n==4 and host.record.state.level==2,"issued Lights Out classic 4×4"):return
  if not ck(not host.begin("5x5") and not host.begin("7x7"),"issued kit cannot switch away from assigned variant"):return
  if not ck(g.campaign_status().wins==0,"initial toggles do not grant mission wins"):return
  var proof:=Lights.solve(4,int(host.record.state.board))
  if not ck(proof.solvable and not proof.solution.is_empty(),"current board mathematically solvable"):return
  for cell in proof.solution:
   if not ck(host.action_requested({"type":"press","cell":cell}),"press puzzle lamp through actual host"):return
   await wait_for(func():return not host.busy())
  if not ck(host.record.state.board==0,"all physical lamps extinguished by legal moves"):return
 if target_day()>1:
  if not ck(await wait_for(func():return not host.busy() and g.campaign_status().wins==1),"real provider victory credits campaign once"):return
  if not ck(g.campaign_status().earned==15 and Campaign.report_ready(t.night),"earned 15, report required"):return
  t.close_guard_overlay()
  if not ck(await wait_for(func():return not t.view_in_motion and not t.has_meta("campaign_phone_busy"),60000),"original briefing ends before outbound report"):return
  aim(t,phone,Vector3(-1.27,.032,-3.12))
  await process_frame;head.refresh()
  if not ck(head.tool=="phone" and head.primary.text=="Отзвониться","actual report context on handset (%s / %s)"%[head.tool,head.primary.text]):return
  await tap(head.primary)
  if not ck(await wait_for(func():return Campaign.passed(t.night)) and Campaign.next_day(t.night,target_day())==3,"actual telephone report gives Day3 progression"):return
 t.close_guard_overlay();await wait_for(func():return not t.view_in_motion)
 g._return_to_front()
 if not ck(await wait_for(func():return g.mode=="menu" and is_instance_valid(g.menu)),"normal return to menu"):return
 g.start_shift()
 if not ck(await wait_for(func():return g.mode=="apartment"),"start next watch goes back to real apartment"):return
 if not ck(g.inventory.game_kit(id).is_empty() and not g.inventory.game_kit(private_id).is_empty(),"new normal watch withdraws only company loan, private kit retained"):return
 g.saving_allowed=false;g.queue_free();await process_frame;await process_frame
 print("PHYSICAL_LOAN_LIVE ",passed," passed, ",failed," failed")
 quit(int(failed>0))
