extends "res://tests/guard_walk_runtime.gd"
const Context=preload("res://tests/guard_context_fixture.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
func target_desk()->void:
 var target:Vector3=table.board_world(Vector3(0.,.85,0.))
 walker.active=true;walker.suspended=false;walker._reset_motion(Vector3(.24,.032,-2.90));walker._set_outdoor(false)
 var eye:Vector3=walker.body.position+Vector3.UP*walker.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 table.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func pick_private(caption:String)->bool:
 if table.guard_overlay_kind!="kit_picker" or not is_instance_valid(table.guard_overlay):return false
 for node in table.guard_overlay.find_children("*","Button",true,false):
  if node is Button and node.text.begins_with(caption):
   await button(node);return true
 return false
func fullscreen_swipe(start:Vector2,finish:Vector2)->void:
 # Same window-relative input delivery as the verified native Book3D review.
 var down:=InputEventScreenTouch.new();down.index=12;down.position=start;down.pressed=true
 Input.parse_input_event(down);Input.flush_buffered_events();await process_frame;await process_frame
 for i in range(1,5):
  var event:=InputEventScreenDrag.new();event.index=12;event.position=start+(finish-start)*float(i)/4.;event.relative=(finish-start)/4.
  Input.parse_input_event(event);await process_frame
 var up:=InputEventScreenTouch.new();up.index=12;up.position=finish;up.pressed=false
 Input.parse_input_event(up);Input.flush_buffered_events();await process_frame;await process_frame
func await_host(venue)->void:
 var until:=Time.get_ticks_msec()+15000
 while Time.get_ticks_msec()<until:
  if is_instance_valid(venue.host) and venue.host._ready_session:return
  await process_frame
func await_camera_ready()->void:
 var deadline:=Time.get_ticks_msec()+5000
 while table.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
 await wait(.10)
 while table.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
func swipe_venue(venue,delta:Vector2,from:=Vector2(942.,505.))->void:
 var touch:=InputEventScreenTouch.new();touch.index=11;touch.position=from;touch.pressed=true;venue.input(touch)
 for i in range(1,7):
  var drag:=InputEventScreenDrag.new();drag.index=11;drag.position=from+delta*float(i)/6.;drag.relative=delta/6.;venue.input(drag);await wait(.025)
 var end:=InputEventScreenTouch.new();end.index=11;end.position=from+delta;end.pressed=false;venue.input(end)
func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=")
 g=Game.new();g.saving_allowed=false;root.add_child(g);await process_frame
 await button(g.menu._new)
 var graphics:=DisplayServer.get_name()!="headless";sparse_capture=graphics
 table=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,graphics)
 if not is_instance_valid(table):printerr("FAIL actual apartment door/guard warm handoff");quit(1);return
 head=table.head_look;flow=table.supply;walker=head.walk
 check(Context.checked_in(table),"original guard check-in")
 if graphics:table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 var venue=table.intellectual_venue
 check(is_instance_valid(venue) and not is_instance_valid(venue.cabinet) and venue.targets().is_empty(),"no free physical cabinet")
 if not is_instance_valid(venue):quit(1);return
 var id:String=g.inventory.grant_game_kit("rubik")
 var fifteen_id:String=g.inventory.grant_game_kit("fifteen")
 check(not id.is_empty() and not fifteen_id.is_empty() and g.inventory.game_kit(id).location=="inventory","private owned kit fixtures")
 target_desk()
 check(head.tool=="table_solo","actual camera context targets physical desk")
 await button(head.primary)
 check(await pick_private("Кубик Рубика"),"actual picker places owned Rubik")
 await await_host(venue)
 check(is_instance_valid(venue.host) and venue.host._ready_session,"mounted held object in same camera")
 if not is_instance_valid(venue.host) or not venue.host._ready_session:quit(1);return
 check(venue.anchor.get_parent()==table.camera and g.inventory.game_kit_at("solo").id==id,"same held owned item bound to physical desk")
 var host=venue.host;var before:Dictionary=host.record.state.duplicate(true)
 var choices:Array=host.provider.legal_actions(before,0)
 check(not choices.is_empty() and host.action_requested(choices[0]),"actual twisty action accepted")
 var deadline:=Time.get_ticks_msec()+8000
 while host.busy() and Time.get_ticks_msec()<deadline:await process_frame
 check(host.record.state!=before,"actual state changed")
 var saved:Dictionary=host.record.state.duplicate(true)
 var clock:float=table.night.seconds;await wait(.45)
 check(table.night.seconds>clock+.25,"shift clock continues with manipulation")
 await native_frame("intellectual-guard-rubik")
 venue._open_book();await wait(.3)
 check(is_instance_valid(venue.book_reader) and venue.book_reader.get_parent()==venue.book_anchor and venue.book_anchor.get_parent()==table.camera and not venue.anchor.visible,"same physical 3D reader, held cube not blocking book")
 if is_instance_valid(venue.book_reader):
  await native_frame("intellectual-guard-book")
  var point:Vector3=venue.book_reader._model.to_global(Vector3(.145,.012,0))
  var px:Vector2=table.camera.unproject_position(point)/Vector2(table.viewport.size)*table.table_hit.size
  var press:=InputEventScreenTouch.new();press.index=12;press.position=px;press.pressed=true;venue.input(press)
  var release:=InputEventScreenTouch.new();release.index=12;release.position=px;release.pressed=false;venue.input(release)
  var until:=Time.get_ticks_msec()+5000
  while venue.book_reader.is_transitioning() and Time.get_ticks_msec()<until:await process_frame
  check(not venue.book_reader.is_inspecting() and venue.book_reader.is_fullscreen(),"tap physical book cover opens isolated reader in same world context")
  await native_frame("intellectual-guard-book-open")
  await fullscreen_swipe(Vector2(root.size)*Vector2(.73,.89),Vector2(root.size)*Vector2(.73,.997))
  until=Time.get_ticks_msec()+5000
  while is_instance_valid(venue.book_reader) and venue.book_reader.is_transitioning() and Time.get_ticks_msec()<until:await process_frame
  check(is_instance_valid(venue.book_reader) and venue.book_reader.is_inspecting() and not venue.book_reader.is_fullscreen() and not root.has_meta("nightshift_book_fullscreen") and host.record.state==saved,"lower-edge downward gesture closes fullscreen to original physical book")
  await fullscreen_swipe(Vector2(15.,root.size.y*.61),Vector2(15.,root.size.y*.94))
  check(not is_instance_valid(venue.book_reader),"second downward gesture puts book away")
 await wait(.10)
 check(host.record.state==saved,"opening book did not destroy puzzle")
 table.close_guard_overlay();await await_camera_ready()
 check(venue.data.instances[id].state==saved,"close preserves exact instance state")
 check(table.take_table_kit("solo") and g.inventory.game_kit(id).location=="inventory","returned same instance to bag")
 target_desk();await wait(.25);head.refresh()
 check(head.tool=="table_solo","reacquire original physical kit at desk")
 await button(head.primary);check(await pick_private("Кубик Рубика"),"re-place original owned Rubik");await await_host(venue)
 check(is_instance_valid(venue.host) and venue.host.record.id==id and venue.host.record.state==saved,"same ID and state restored")
 table.close_guard_overlay();await await_camera_ready()
 check(table.take_table_kit("solo"),"returned held cube after second inspection")
 # Separate board kit placed on the existing guard desk, not a new room.
 target_desk()
 walker._reset_motion(Vector3(.24,.032,-2.90));walker._set_outdoor(false)
 walker.sit();await await_camera_ready()
 check(table.is_at_table(),"sat at actual existing desk")
 if table.is_at_table():
  head.refresh();check(head.tool=="table_solo" and head.primary.text=="Разложить игру","real desk context accepts owned board")
  await button(head.primary);check(await pick_private("Пятнашки"),"actual picker places owned Fifteen");await await_host(venue)
  check(is_instance_valid(venue.host) and is_instance_valid(venue.host.surface) and venue.anchor.get_parent()==table.space,"no duplicate viewport for tabletop")
  if not is_instance_valid(venue.host) or not is_instance_valid(venue.host.surface):quit(1);return
  await await_camera_ready()
  var board_id:String=venue.held_id
  var board_state:Dictionary=venue.host.record.state.duplicate(true)
  var body_before:Vector3=walker.body.position
  await swipe_venue(venue,Vector2(-120.,0.))
  print("glance=",venue.glancing," focused=",venue.host.focused," body_delta=",walker.body.position-body_before," board_hit=",table.tabletop.claimed," transition=",table.view_in_motion)
  check(venue.glancing and not venue.host.focused and walker.body.position.is_equal_approx(body_before),"edge swipe turns freely without moving the body")
  await swipe_venue(venue,Vector2(120.,0.),Vector2(810.,505.))
  await wait(.4)
  check(not venue.glancing and venue.host.focused and venue.host.record.state==board_state,"return gaze restores table and untouched state")
  await native_frame("intellectual-guard-fifteen")
  table.close_guard_overlay();await await_camera_ready()
  check(is_instance_valid(venue.parked_host) and is_instance_valid(venue.parked_host.surface) and venue.data.instances[board_id].anchor=="workbench","physical board remains on desk after game focus closes")
  head.refresh();check(head.tool=="table_solo" and g.inventory.game_kit_at("solo").id==board_id,"parked actual board has real resume context")
  await button(head.primary);await await_host(venue)
  check(venue.host.record.id==board_id and venue.host.record.state==board_state,"parked board same identity and state")
  table.night.finished=true
  table._begin_morning()
  await await_camera_ready()
  check(not table.guard_overlay_open() and is_instance_valid(venue.parked_host) and venue.data.instances[board_id].state==board_state,"morning leaves no modal or lost unfinished party")
  check(table.checkout_waiting() and not venue.open_carried(),"manual checkout remains required; finished shift cannot reopen game")
 check(Store.restore(bytes_to_var(var_to_bytes(venue.data))).instances.has(id),"native save preserves exact instance")
 print("INTELLECTUAL GUARD ENTRY ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
