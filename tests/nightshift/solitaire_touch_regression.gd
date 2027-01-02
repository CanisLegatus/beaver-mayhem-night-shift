extends SceneTree
# Real production guard control path. Inject touch events through the root
# viewport; no pressed.emit shortcut for the world buttons under test.
const CardSession=preload("res://scripts/cards/shared/session.gd")
const CardStats=preload("res://scripts/cards/shared/stats.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL "+label);quit(1)
 else:print("OK "+label)
 return ok
func wait_for(pred:Callable,ms:int=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return bool(pred.call())
func tap(b:Button)->void:
 var at:=b.get_global_rect().get_center()
 var e:=InputEventScreenTouch.new();e.index=7;e.position=at;e.pressed=true
 root.push_input(e,true);await process_frame
 var up:=InputEventScreenTouch.new();up.index=7;up.position=at;up.pressed=false
 root.push_input(up,true);await process_frame
func swipe(dx:float)->void:
 # Exterior left edge deliberately belongs to looking, not moving tiles.
 var start:=Vector2(12.,255.) if dx>0 else Vector2(220.,255.)
 var press:=InputEventScreenTouch.new();press.index=8;press.position=start;press.pressed=true
 root.push_input(press,true);await process_frame
 for i in range(1,8):
  var drag:=InputEventScreenDrag.new();drag.index=8;drag.position=start+Vector2(dx*float(i)/7.,0.);drag.relative=Vector2(dx/7.,0.)
  root.push_input(drag,true);await process_frame
 var release:=InputEventScreenTouch.new();release.index=8;release.position=start+Vector2(dx,0.);release.pressed=false
 root.push_input(release,true);await process_frame
func aim(t,target:Vector3,pos:Vector3)->void:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func settle(t)->bool:
 return await wait_for(func():return not t.view_in_motion,10000)
func touch_at(at:Vector2)->void:
 var ev:=InputEventScreenTouch.new();ev.index=12;ev.position=at;ev.pressed=true
 root.push_input(ev,true);await process_frame
 var up:=InputEventScreenTouch.new();up.index=12;up.position=at;up.pressed=false
 root.push_input(up,true);await process_frame

func project(t,at:Vector3)->Vector2:
 return t.table_hit.get_global_rect().position+t.camera.unproject_position(at)*t.table_hit.size/Vector2(t.viewport.size)

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual front menu"):return
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t),"actual shift mounted and prewarmed"):return
 var head=t.head_look;var walk=head.walk
 aim(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 if not ck(head.tool=="checkin" and t.check_in(),"actual check-in"):return
 var kit:String=g.inventory.grant_game_kit("cards52")
 var solo=CardSession.new()
 # Seed 102 is an authentic deterministic shuffle; ♥A, ♥2 and ♥3
 # are independently accessible through legal player moves.
 if not ck(solo.start("freecell","classic",102,{"mode":"random"},CardStats.allocate(g.card_games.statistics)),"authentic seeded FreeCell"):return
 var action:Dictionary={}
 for candidate:Dictionary in solo.provider.legal_actions(solo.data.state):
  if int(candidate.card)==13 and String(candidate.to)=="f1":action=candidate;break
 if not ck(not action.is_empty(),"authentic deal with legal opening Ace"):return
 g.card_games.slots["guard:kit:%s:solo"%kit]={"session":solo.data,"escrow":0,"settled":false}
 if not ck(g.inventory.place_game_kit(kit,"solo"),"owned deck placed"):return
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false);walk.active=true;walk.sit()
 if not ck(await settle(t),"seat settles"):return
 head.refresh()
 if not ck(head.secondary.visible and head.secondary.text=="Встать","occupied physical table gives explicit stand action"):return
 await tap(head.secondary)
 if not ck(await wait_for(func():return walk.active and not t.view_in_motion),"actual touch stands with occupied table"):return
 if not ck(g.inventory.game_kit_at("solo").id==kit,"standing keeps placed pack"):return
 aim(t,t.board_world(Vector3(0.,.85,0.)),Vector3(.24,.032,-2.90))
 await tap(head.primary)
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and is_instance_valid(t.card_game_host.panel) and not t.view_in_motion,12000),"placed saved deck enters same session directly from table"):return
 await create_timer(.4).timeout
 var surface=t.card_spatial_surface
 var card:Node3D=surface._active["c%d"%int(action.card)]
 var home:Dictionary={}
 var incorrect:Dictionary={}
 for zone:Dictionary in surface._zones:
  if zone.id==action.to:home=zone
  elif String(zone.id).begins_with("f"):incorrect=zone
 var suit:=int(action.card)/13
 if not ck(surface._foundation_ink[suit].is_visible_in_tree() and surface._foundation_ink[suit].text==["♠","♥","♣","♦"][suit],"fixed empty foundation has matching physical suit mark"):return
 var face_px:=project(t,card.to_global(Vector3(0,.005,0)))
 await touch_at(face_px)
 if not ck(surface.selected_zone==action.from and surface.selected_card==int(action.card),"real root touch selects exact printed card"):return
 var ribbon:Node3D=card._face.get_node_or_null("SelectionRibbon")
 if not ck(is_instance_valid(ribbon) and ribbon.is_visible_in_tree(),"visible above-face selection ribbon"):return
 await touch_at(project(t,surface.to_global(incorrect.position)))
 if not ck(surface.selected_card==int(action.card),"incorrect home leaves selection intact"):return
 await touch_at(project(t,surface.to_global(home.position)))
 if not ck(await wait_for(func():return t.card_game_host.session.data.state.zones[action.to].size()==1),"actual touch moves valid ace to correct home"):return
 if not ck(not ribbon.visible and not surface._foundation_ink[suit].visible,"selection and filled-slot ink clear after legal move"):return
 await tap(t.card_game_host.panel.undo_button)
 await create_timer(.48).timeout
 if not ck(t.card_game_host.session.data.state.zones[action.to].is_empty(),"undo restored same source and empty home"):return
 card=surface._active["c%d"%int(action.card)]
 face_px=project(t,card.to_global(Vector3(0,.005,0)))
 var home_px:=project(t,surface.to_global(home.position))
 var ev:=InputEventScreenTouch.new();ev.index=12;ev.position=face_px;ev.pressed=true
 root.push_input(ev,true);await process_frame
 for i in range(1,9):
  var dr:=InputEventScreenDrag.new();dr.index=12;dr.position=face_px.lerp(home_px,float(i)/8.);dr.relative=(home_px-face_px)/8.
  root.push_input(dr,true);await process_frame
 var up:=InputEventScreenTouch.new();up.index=12;up.position=home_px;up.pressed=false
 root.push_input(up,true);await process_frame
 if not ck(await wait_for(func():return t.card_game_host.session.data.state.zones[action.to].size()==1),"actual touch drag moves ace over felt, not camera"):return
 if not ck(t.card_spatial_focused,"drag keeps table view"):return
 # Continue to a nonempty foundation with two different legal cards.
 await create_timer(.48).timeout
 for rank in [2,3]:
  var next_card:Node3D=surface._active["c%d"%(int(action.card)+rank-1)]
  await touch_at(project(t,next_card.to_global(Vector3(0,.005,0))))
  if not ck(surface.selected_card==int(action.card)+rank-1,"touch picks printed "+str(rank)+"♥"):return
  var top:Node3D=surface._active["c%d"%(int(action.card)+rank-2)]
  await touch_at(project(t,top.to_global(Vector3(0,.005,0))))
  if not ck(await wait_for(func():return t.card_game_host.session.data.state.zones[action.to].size()==rank),"touch builds nonempty foundation rank "+str(rank)):return
  if not ck(not next_card._face.get_node("SelectionRibbon").visible,"highlight clears after rank "+str(rank)):return
  await create_timer(.4).timeout
 var run:Dictionary={}
 for candidate:Dictionary in t.card_game_host.session.provider.legal_actions(t.card_game_host.session.data.state):
  if int(candidate.count)>1:run=candidate;break
 if not ck(not run.is_empty(),"seeded position contains legal multi-card run"):return
 if not run.is_empty():
  var first:Node3D=surface._active["c%d"%int(run.card)]
  # Pick an exposed rank strip of the grouped run.
  await touch_at(project(t,first.to_global(Vector3(0,.005,-.55))))
  if not ck(surface.selected_card==run.card,"select exposed rank strip of legal run"):return
  var selected_count:=0
  for mesh:Node3D in surface._active.values():
   if mesh.is_highlighted:selected_count+=1
  if not ck(selected_count==int(run.count),"all selected run cards get edge ribbon"):return
  var target:=Vector3.ZERO
  var piles:Dictionary=t.card_game_host.session.data.state.zones
  if piles[run.to].is_empty():
   for zone:Dictionary in surface._zones:
    if zone.id==run.to:target=surface.to_global(zone.position);break
  else:target=surface._active["c%d"%int(piles[run.to].back())].to_global(Vector3(0,.005,0))
  var moves:int=t.card_game_host.session.data.state.moves
  await touch_at(project(t,target))
  if not ck(await wait_for(func():return t.card_game_host.session.data.state.moves==moves+1),"valid multi-card run moves by touch"):return
  await create_timer(.4).timeout
 # An oblique view can be explicitly resumed by tapping the same real
 # table, without applying a move on entry. A small flick returns itself.
 var before_glance:int=t.card_game_host.session.data.state.moves
 await swipe(30.)
 if not ck(await wait_for(func():return t.card_spatial_focused and not t.view_in_motion),"small gaze flick returns on release"):return
 await swipe(60.)
 if not ck(not t.card_spatial_focused,"oblique gaze remains outside return angle"):return
 var table_px:=project(t,surface.to_global(Vector3.ZERO))
 if not ck(t.table_hit.get_global_rect().has_point(table_px),"oblique felt remains visible"):return
 await touch_at(table_px)
 if not ck(await wait_for(func():return t.card_spatial_focused and not t.view_in_motion),"tap physical felt explicitly resumes game"):return
 if not ck(t.card_game_host.session.data.state.moves==before_glance,"entry tap never plays a card"):return
 # Blank surrounding area must still look away, not become a card drag.
 await swipe(150.)
 if not ck(not t.card_spatial_focused,"blank swipe turns head without sticky drag"):return
 await swipe(-150.)
 if not ck(await wait_for(func():return t.card_spatial_focused and not t.view_in_motion),"look back returns to same table"):return
 var state:Dictionary=t.card_game_host.session.data.state.duplicate(true)
 await tap(head.primary)
 if not ck(await wait_for(func():return walk.active and t.solo_parked() and not t.view_in_motion),"real stand touch parks exact physical game"):return
 if not ck(g.card_games.slots["guard:kit:%s:solo"%kit].session.state==state,"standing preserves card state"):return
 print("NIGHTSHIFT_SOLITAIRE_TOUCH_OK ",checks)
 g.queue_free();await process_frame;await process_frame;quit(0)
