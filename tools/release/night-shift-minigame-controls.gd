extends SceneTree
# Real production guard control path. Inject touch events through the root
# viewport; no pressed.emit shortcut for the world buttons under test.
const CardSession=preload("res://scripts/cards/shared/session.gd")
const CardStats=preload("res://scripts/cards/shared/stats.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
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
# Same common input pointer for Fifteen and solitaire. Pause via a second
# finger during a small gaze; releasing the interrupted finger must not act.
func pause_during_glance(g,t)->bool:
 var start:=Vector2(12.,255.)
 var press:=InputEventScreenTouch.new();press.index=9;press.position=start;press.pressed=true
 root.push_input(press,true);await process_frame
 var drag:=InputEventScreenDrag.new();drag.index=9;drag.position=start+Vector2(24,0);drag.relative=Vector2(24,0)
 root.push_input(drag,true);await process_frame
 if not ck(t.tabletop.pointer==9 and t.tabletop.glancing,"common pointer owns short gaze before pause"):return false
 await tap(g.pause_hud.pause_button)
 if not ck(paused and t.tabletop.pointer==t.tabletop.NONE,"actual pause cancels common pointer"):return false
 await tap(g.pause_hud.resume_button)
 if not ck(not paused and await wait_for(func():return not t.tabletop.glancing and not t.view_in_motion),"resume settles same tabletop"):return false
 var release:=InputEventScreenTouch.new();release.index=9;release.position=start+Vector2(24,0);release.pressed=false
 root.push_input(release,true);await process_frame
 return ck(t.tabletop.pointer==t.tabletop.NONE and not t.tabletop.glancing,"stale release after pause cannot own board")
func aim(t,target:Vector3,pos:Vector3)->void:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func settle(t)->bool:
 return await wait_for(func():return not t.view_in_motion,10000)
func no_hints(node:Node)->bool:
 for b:Node in node.find_children("*","Button",true,false):
  if not b.is_visible_in_tree():continue
  if str(b.text) in ["Подсказка","Решение","Авто","Собрать авто","Тупик?","Ход","Найти решение","Применить подсказку"]:return false
 return true
func buttons(t,label:String)->bool:
 t._refresh_watch()
 return ck(t.head_look.primary.is_visible_in_tree() and t.salt.toggle.is_visible_in_tree() and t.dogs_button.is_visible_in_tree() and not t.salt.toggle.disabled,label)
# Company issuance is tested separately; this fixture grants private copies,
# then performs the actual contextual picker touch to place each one.
func choose_kit(t,caption:String)->bool:
 if not await wait_for(func():return t.guard_overlay_kind=="kit_picker" and is_instance_valid(t.guard_overlay),8000):return false
 for node in t.guard_overlay.find_children("*","Button",true,false):
  if node is Button and node.text.begins_with(caption):
   await tap(node)
   return true
 return false
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual front menu"):return
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 if not ck(await wait_for(func():return g.mode=="apartment"),"actual apartment"):return
 var apt=g.home_room
 apt.body.position=Vector3(-.84,0.,4.57);apt.yaw=PI;apt.pitch=0.;apt._apply_look()
 await physics_frame
 if not ck(apt.interact(),"real door exits apartment"):return
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table),20000),"real shift mounted"):return
 var t=g.table
 if not ck(await wait_for(func():return not t.has_meta("guard_warming"),30000),"real shift prewarmed"):return
 var head=t.head_look;var walk=head.walk
 aim(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 if not ck(head.tool=="checkin" and t.check_in(),"actual check-in"):return
 # Physical tabletop Fifteen: own-kit picker, not deleted free cabinet.
 var venue=t.intellectual_venue
 var puzzle_id:String=g.inventory.grant_game_kit("fifteen")
 var rubik_id:String=g.inventory.grant_game_kit("rubik")
 var solo_deck:String=g.inventory.grant_game_kit("cards52")
 if not ck(not puzzle_id.is_empty() and not rubik_id.is_empty() and not solo_deck.is_empty(),"private owned kit fixtures granted without public cabinet"):return
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false);walk.active=true;walk.sit()
 if not ck(await settle(t),"seat settles"):return
 head.refresh()
 if not ck(head.tool=="table_solo","actual contextual desk action"):return
 await tap(head.primary)
 if not ck(await choose_kit(t,"Пятнашки"),"actual picker touch places owned Fifteen"):return
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not t.view_in_motion,12000),"physical Fifteen mounted"):return
 var puzzle=venue.host;var puzzle_state:Dictionary=puzzle.record.state.duplicate(true);var id:String=puzzle.record.id
 if not buttons(t,"Fifteen has radial dog/holster/stand"):return
 if not ck(no_hints(t.guard_overlay),"no solver controls in Fifteen"):return
 var eye0:Vector3=walk.body.position
 await swipe(150.)
 if not ck(venue.glancing and not puzzle.focused and not t.guard_overlay.visible and walk.body.position==eye0,"actual drag looks away with fixed body, game controls hidden"):return
 if not buttons(t,"Fifteen glancing has radial controls"):return
 await swipe(-150.)
 if not ck(await wait_for(func():return not venue.glancing and puzzle.focused and not t.view_in_motion),"actual gaze returns to same Fifteen"):return
 if not ck(puzzle.record.state==puzzle_state,"gaze did not move puzzle"):return
 if not await pause_during_glance(g,t):return
 if not ck(puzzle.record.state==puzzle_state,"pause preserves Fifteen state"):return
 # Genuine dog dispatch from the live game.
 if not ck(not t.dogs_button.disabled,"dog ready in active puzzle"):return
 await tap(t.dogs_button)
 if not ck(float(t.night.dogs)>0. and is_instance_valid(venue.host),"actual dog tap dispatches without closing solo puzzle"):return
 await tap(t.salt.toggle)
 if not ck(await wait_for(func():return t.salt.aimed and not t.guard_overlay_open()),"actual virtual rifle tap parks puzzle"):return
 if not ck(is_instance_valid(venue.parked_host) and venue.parked_host.record.id==id and venue.parked_host.record.state==puzzle_state,"same puzzle physically remains on desk"):return
 await tap(t.salt.toggle)
 if not ck(not t.salt.aimed,"actual holster tap"):return
 if not ck(venue.open_carried(),"resume parked physical puzzle"):return
 if not ck(await settle(t),"puzzle focus settles"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return walk.active and not t.guard_overlay_open()),"actual stand tap leaves puzzle physically parked"):return
 if not ck(venue.parked_host.record.state==puzzle_state,"standing preserves exact state"):return
 if not ck(t.take_table_kit("solo") and g.inventory.game_kit(puzzle_id).location=="inventory","put away same puzzle to bag"):return
 # Held Rubik: place the owned kit through the same contextual desk picker.
 var desk_target:Vector3=t.board_world(Vector3(0.,.85,0.))
 aim(t,desk_target,Vector3(.24,.032,-2.90))
 if not ck(head.tool=="table_solo","real desk target for held Rubik"):return
 await tap(head.primary)
 if not ck(await choose_kit(t,"Кубик Рубика"),"actual owned Rubik placed"):return
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session,12000),"held Rubik actual tap"):return
 var held_state:Dictionary=venue.host.record.state.duplicate(true);var held_pos:Vector3=walk.body.position
 if not buttons(t,"held puzzle has radial controls"):return
 await swipe(150.)
 if not ck(venue.glancing and not venue.anchor.visible and walk.body.position==held_pos,"held object lowers when looking away"):return
 await swipe(-150.)
 if not ck(await wait_for(func():return not venue.glancing and venue.anchor.visible and not t.view_in_motion),"held object returns on gaze"):return
 await tap(t.salt.toggle)
 if not ck(await wait_for(func():return walk.active and t.salt.aimed and not t.guard_overlay_open()),"held object parks to desk on virtual rifle tap"):return
 print("held resume delta=",walk.body.position-held_pos," state_same=",g.inventory.game_kit(rubik_id).state==held_state)
 if not ck(walk.horizontal(walk.body.position,held_pos)<.025 and absf(walk.body.position.y-held_pos.y)<.06 and g.inventory.game_kit(rubik_id).state==held_state,"held puzzle unchanged at same body position within support tolerance"):return
 await tap(t.salt.toggle)
 # The same placed item remains on the desk and is resumed there, not spawned from a deleted cabinet.
 aim(t,desk_target,held_pos)
 if not ck(head.tool=="table_solo" and g.inventory.game_kit_at("solo").id==rubik_id,"same held puzzle resumes from physical desk"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session),"actual carried puzzle resume tap"):return
 t._refresh_watch()
 await tap(head.primary)
 if not ck(walk.active and not t.guard_overlay_open() and walk.horizontal(walk.body.position,held_pos)<.025,"actual leave held puzzle does not move body"):return
 if not ck(t.take_table_kit("solo") and g.inventory.game_kit(rubik_id).state==held_state,"retrieve same held object to bag"):return
 # Real extended solitaire, opened from canonical store (not fake control).
 var solo=CardSession.new()
 if not ck(solo.start("freecell","classic",99,{"mode":"random"},CardStats.allocate(g.card_games.statistics)),"valid solitaire session"):return
 g.card_games.slots["guard:kit:%s:solo"%solo_deck]={"session":solo.data,"escrow":0,"settled":false}
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false);walk.active=true;walk.sit()
 if not ck(await settle(t),"seat for cards"):return
 head.refresh()
 if not ck(head.tool=="table_solo","physical card desk target"):return
 await tap(head.primary)
 if not ck(await choose_kit(t,"Карты · 52") and g.inventory.game_kit_at("solo").id==solo_deck,"owned solo deck selected and placed"):return
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and is_instance_valid(t.card_game_host.panel) and not t.view_in_motion,12000),"extended solitaire physically mounted"):return
 var solo_state:Dictionary=t.card_game_host.session.data.state.duplicate(true)
 if not buttons(t,"extended solitaire has all radial controls") or not ck(no_hints(t.card_game_host),"no hints/auto/deadlock in solitaire"):return
 await swipe(150.)
 if not ck(not t.card_spatial_focused and not t.card_game_host.panel.visible,"actual solitaire swipe looks away"):return
 await swipe(-150.)
 if not ck(await wait_for(func():return t.card_spatial_focused and t.card_game_host.panel.visible and not t.view_in_motion),"actual solitaire gaze returns"):return
 if not await pause_during_glance(g,t):return
 if not ck(t.card_game_host.session.data.state==solo_state,"pause preserves solitaire state"):return
 print("solo rifle before: rect=",t.salt.toggle.get_global_rect()," visible=",t.salt.toggle.is_visible_in_tree()," disabled=",t.salt.toggle.disabled," motion=",t.view_in_motion," head=",head.pointer," page=",t.card_game_host._page)
 await tap(t.salt.toggle)
 print("solo rifle after: aimed=",t.salt.aimed," parked=",t.solo_parked()," overlay=",t.guard_overlay_open()," card_kind=",t.card_spatial_kind," motion=",t.view_in_motion)
 if not ck(await wait_for(func():return t.salt.aimed and t.solo_parked()),"actual solitaire rifle tap parks physical cards"):return
 if not ck(g.card_games.slots["guard:kit:%s:solo"%solo_deck].session.state==solo_state and t.card_parked_solo_surface.visible,"same solitaire remains on felt"):return
 await tap(t.salt.toggle)
 t.open_card_games("solo")
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and is_instance_valid(t.card_game_host.panel) and not t.view_in_motion),"resume same solitaire"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return walk.active and t.solo_parked()),"actual solitaire stand keeps card board"):return
 # Shared multiplayer on Zhuchka's sideboard: use a real turn owned by human.
 var multi_deck:String=g.inventory.grant_game_kit("cards52")
 var multi=CardSession.new()
 if not ck(multi.start("whist","classic",99,{"mode":"random"},CardStats.allocate(g.card_games.statistics)),"valid Whist session"):return
 # Whist opens with the player after the dealer (seat 1 for the first
 # deal, independent of seed). Take actual legal AI moves to reach seat 0.
 for i in 3:
  var seat:int=multi.active_seat()
  if seat==0:break
  var actions:Array=multi.provider.call("legal_actions",multi.data.state,seat)
  if not ck(not actions.is_empty() and multi.apply_worker(actions[0],int(multi.data.revision),seat),"actual legal Whist opponent move"):return
 if not ck(multi.active_seat()==0,"real Whist session with human turn"):return
 g.card_games.slots["guard:kit:%s:multi"%multi_deck]={"session":multi.data,"escrow":0,"settled":false}
 # Distinct owned physical deck for the second table; first remains parked.
 if not ck(g.inventory.place_game_kit(multi_deck,"multi"),"independent multiplayer deck placement"):return
 t.open_card_games("multi")
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and is_instance_valid(t.card_game_host.panel) and not t.view_in_motion,12000),"physical sideboard mounted"):return
 var multi_state:Dictionary=t.card_game_host.session.data.state.duplicate(true)
 if not buttons(t,"multiplayer has radial controls"):return
 await swipe(150.)
 if not ck(not t.card_spatial_focused and not t.card_game_host.panel.visible,"multiplayer gaze away"):return
 await swipe(-150.)
 if not ck(await wait_for(func():return t.card_spatial_focused and t.card_game_host.panel.visible and not t.view_in_motion),"multiplayer gaze returns"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return walk.active and t.multi_parked()),"actual multiplayer stand keeps sideboard"):return
 if not ck(g.card_games.slots["guard:kit:%s:multi"%multi_deck].session.state==multi_state and t.card_parked_multi_surface.visible and t.solo_parked(),"both physical boards retained separately"):return
 t.open_card_games("multi")
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and is_instance_valid(t.card_game_host.panel) and not t.view_in_motion),"same multiplayer resumes"):return
 await tap(t.salt.toggle)
 if not ck(await wait_for(func():return t.salt.aimed and t.multi_parked()),"actual multiplayer rifle draw parks sideboard"):return
 await tap(t.salt.toggle)
 if not ck(t.take_table_kit("multi") and g.inventory.game_kit(multi_deck).location=="inventory","retrieve prior second-table deck without changing its deal"):return
 var durak_deck:String=g.inventory.grant_game_kit("cards36")
 if not ck(t._place_table_kit(durak_deck,"multi"),"place separate owned 36-card deck for Zhuchka"):return
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and is_instance_valid(t.card_game_host.catalog) and not t.view_in_motion,12000),"physical Durak catalog mounted"):return
 var catalog=t.card_game_host.catalog
 var durak_button:Button
 for node in catalog.grid.get_children():
  if node is Button and node.tooltip_text=="Дурак с Жучкой":durak_button=node
 if not ck(is_instance_valid(durak_button),"legacy Zhuchka Durak available to physical 36 deck"):return
 await tap(durak_button)
 if not ck(await wait_for(func():return is_instance_valid(catalog.launch) and catalog.launch.visible,5000),"legacy Durak launch from selected physical pack"):return
 await tap(catalog.launch)
 if not ck(await wait_for(func():return is_instance_valid(t.durak_panel) and t.durak_panel.visible and not t.view_in_motion),"legacy Durak opens on same chair"):return
 if not buttons(t,"legacy Durak has radial controls"):return
 var durak_home:Transform3D=t.camera.transform
 await swipe(150.)
 print("durak away trace: panel=",t.durak_panel.visible," flag=",head.durak_look_away," looking=",head.looking," yaw=",head.yaw," pitch=",head.pitch," origin delta=",head.wanted.origin.distance_to(t.durak_transform.origin)," camera dot=",t.camera.transform.basis.z.dot(durak_home.basis.z))
 if not ck(not t.durak_panel.visible and head.durak_look_away and t.camera.transform.basis.z.dot(durak_home.basis.z)<.98,"legacy Durak actual look-away with camera rotation"):return
 await swipe(-150.)
 if not ck(await wait_for(func():return t.durak_panel.visible and not head.durak_look_away and t.camera.transform.basis.z.dot(durak_home.basis.z)>.98),"legacy Durak gaze returns to camera’s physical board"):return
 await tap(t.salt.toggle)
 if not ck(await wait_for(func():return t.salt.aimed and not t.durak_panel.visible),"legacy Durak actual rifle tap preserves deal"):return
 print("NIGHTSHIFT_MINIGAME_CONTROLS_OK ",checks)
 g.queue_free();await process_frame;await process_frame;quit(0)
