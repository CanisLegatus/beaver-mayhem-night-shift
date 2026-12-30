extends "res://tests/guard_walk_runtime.gd"
## Real public test-job entry, original physical table and new host.
const Context=preload("res://tests/guard_context_fixture.gd")
const Store=preload("res://scripts/cards/shared/store.gd")
const Tray=preload("res://scripts/jobs/guard_durak_tray.gd")
func find_button(from:Node,caption:String)->Button:
 if not is_instance_valid(from):return null
 for node in from.find_children("*","Button",true,false):
  if node.text==caption and node.is_visible_in_tree() and not node.disabled:return node
 return null
func wait_page(host:Control,page:String)->void:
 var started:=Time.get_ticks_msec()
 while is_instance_valid(host) and host._page!=page and Time.get_ticks_msec()-started<12000:await process_frame
func spatial_swipe(delta:Vector2,from:=Vector2(470.,260.))->void:
 var start:=InputEventScreenTouch.new();start.index=8;start.position=from;start.pressed=true
 table._cards_spatial_input(start)
 for i in range(1,9):
  var drag:=InputEventScreenDrag.new();drag.index=8;drag.position=from+delta*float(i)/8.;drag.relative=delta/8.
  table._cards_spatial_input(drag);await wait(.025)
 var end:=InputEventScreenTouch.new();end.index=8;end.position=from+delta;end.pressed=false
 table._cards_spatial_input(end)
# Use actual card mesh-local corners after animating into position. This
# intentionally checks the full usable viewport rather than preserving a
# large strip of unused floor around the felt.
func await_card_settled()->void:
 var deadline:=Time.get_ticks_msec()+12000
 while Time.get_ticks_msec()<deadline:
  if not table.view_in_motion and table.card_spatial_surface._motion.is_empty():return
  await process_frame
 check(false,"physical card animation or camera did not settle")
func physical_felt_check(multi:bool)->void:
 # Exact authored table bounds measured in keeper-furnishings-r11.glb.
 # Test transformed current geometry, not an asserted size constant alone.
 var timber:=Rect2(Vector2(1.33,-2.56),Vector2(.64,.62)) if multi else Rect2(Vector2(-.995,-4.33),Vector2(1.99,.84))
 check(table.card_spatial_mat_nodes.size()==(1 if multi else 2),"authored cloth and edge identified in real scene")
 for mesh:MeshInstance3D in table.card_spatial_mat_nodes:
  var bounds:AABB=mesh.global_transform*mesh.get_aabb()
  var footprint:=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
  print("Physical mat ",mesh.name,": ",footprint," on tabletop ",timber)
  check(timber.grow(-.005).encloses(footprint),"no physical mat overhang; minimum 5 mm timber margin")
  if multi:check(absf(bounds.position.y-.406)<.002,"removable leaf rests on actual side tabletop")
func card_footprint(label:String)->void:
 var viewport_size:=Vector2(table.viewport.size)
 var scale:=viewport_size/Vector2(960.,540.)
 var bounds:=Rect2(Vector2(2.,2.)*scale,Vector2(956.,536.)*scale)
 var clipped:=0
 var overhang:=0
 var extent:Vector2=table.card_spatial_physical_extent
 var min_width:=INF
 var min_y:=INF
 var max_y:=-INF
 for node:Node3D in table.card_spatial_surface._active.values():
  if not node.visible:continue
  var left:Vector2=table.camera.unproject_position(node.to_global(Vector3(-.5,0,0)))
  var right:Vector2=table.camera.unproject_position(node.to_global(Vector3(.5,0,0)))
  min_width=minf(min_width,(left/scale-right/scale).length())
  for x:float in [-.5,.5]:
   for z:float in [-.70,.70]:
    var world:Vector3=node.to_global(Vector3(x,0,z))
    var physical:Vector3=table.card_spatial_surface.to_local(world)
    if absf(physical.x)>extent.x*.5+.002 or absf(physical.z)>extent.y*.5+.002:overhang+=1
    var at:Vector2=table.camera.unproject_position(world)
    if not bounds.has_point(at):clipped+=1
    min_y=minf(min_y,at.y/scale.y);max_y=maxf(max_y,at.y/scale.y)
 check(clipped==0 and min_width>=23.,label+": all physical cards inside viewport")
 check(overhang==0,label+": all card corners inside physical felt")
 print("Card projection ",label,": clipped corners=",clipped,", min width=",min_width,"px, y range=",min_y,"..",max_y," at 960×540")
func fullscreen_swipe(start:Vector2,finish:Vector2)->void:
 # Same window-relative input delivery as the verified native Book3D review.
 var down:=InputEventScreenTouch.new();down.index=12;down.position=start;down.pressed=true
 Input.parse_input_event(down);Input.flush_buffered_events();await process_frame;await process_frame
 for i in range(1,5):
  var event:=InputEventScreenDrag.new();event.index=12;event.position=start+(finish-start)*float(i)/4.;event.relative=(finish-start)/4.
  Input.parse_input_event(event);await process_frame
 var up:=InputEventScreenTouch.new();up.index=12;up.position=finish;up.pressed=false
 Input.parse_input_event(up);Input.flush_buffered_events();await process_frame;await process_frame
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
 check(is_instance_valid(table.card_library) and table.card_library.find_children("*","MeshInstance3D",true,false).size()==1,"authored real book shelf in scene")
 check(Context.checked_in(table),"paid check-in via original fixture")
 if graphics:table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 # Context.checked_in sets a deterministic desk view for unrelated tests.
 # Here actual seated input is required to expose the live kit-picker action.
 walker._reset_motion(Vector3(.24,.032,-2.90));walker._set_outdoor(false);walker.active=true;walker.sit()
 var seat_deadline:=Time.get_ticks_msec()+15000
 while table.view_in_motion and Time.get_ticks_msec()<seat_deadline:await process_frame
 await wait(.18);head.refresh()
 var deck:String=g.inventory.grant_game_kit("cards")
 var multi_deck:String=g.inventory.grant_game_kit("cards52")
 var solo_slot:="guard:kit:%s:solo"%deck
 check(not deck.is_empty() and not multi_deck.is_empty() and head.tool=="table_solo","actual private cards and physical empty desk context")
 await button(head.primary)
 check(table.guard_overlay_kind=="kit_picker","physical owned-kit selection")
 if not is_instance_valid(table.guard_overlay):quit(1);return
 await button(find_button(table.guard_overlay,"Карты · 104"));await wait(.55)
 var host:Control=table.card_game_host
 check(is_instance_valid(host) and host.catalog.games.any(func(row):return row.id=="spider") and host.catalog.games.any(func(row):return row.id=="guard_freecell"),"104-card owned pack unlocks all solitaire choices and legacy FreeCell")
 if not is_instance_valid(host):quit(1);return
 await native_frame("cards-guard-catalog")
 var tile:Button
 for node in host.catalog.grid.get_children():
  if node is Button and node.tooltip_text=="Косынка":tile=node
 if not is_instance_valid(tile):check(false,"Klondike tile exists");quit(1);return
 await button(tile);await wait(.15)
 check(host.catalog.selected.id=="klondike","actual catalog selects Klondike")
 await button(host.catalog.launch);await wait_page(host,"game");await wait(.6)
 check(host._page=="game" and host.session.data.game=="klondike","actual seeded rules and view at work desk")
 check(is_instance_valid(table.card_spatial_surface) and table.card_spatial_surface.get_parent()==table.space and host.panel.board==table.card_spatial_surface and table.card_spatial_surface.visible and not table.cards.visible,"physical live same-world desk, no duplicate legacy cards or 2D board")
 if host._page!="game":quit(1);return
 var clock_before:float=table.night.seconds
 await wait(.40)
 check(table.night.seconds-clock_before>.30,"watch continues beneath card overlay")
 physical_felt_check(false)
 await native_frame("cards-guard-klondike")
 # The ten-column Spider provider is the real rule model, not an image.
 var p:Script=load("res://scripts/cards/classic/provider.gd")
 var spider:Dictionary=p.new_game("spider","1suit",827,{"mode":"random"})
 var saved_view:Dictionary=host.session.observe(0)
 if not spider.is_empty():
  table.card_spatial_surface.show_view(p.view(spider,0),false)
  await await_card_settled()
  var min_card_width:=9999.
  var visible_count:=0
  for mesh:Node3D in table.card_spatial_surface._active.values():
   if not mesh.visible:continue
   var left:Vector2=table.camera.unproject_position(mesh.to_global(Vector3(-.5,0,0)))
   var right:Vector2=table.camera.unproject_position(mesh.to_global(Vector3(.5,0,0)))
   min_card_width=minf(min_card_width,left.distance_to(right)*960./float(table.viewport.size.x))
   visible_count+=1
  card_footprint("10-column Spider")
  check(visible_count>50 and min_card_width>=23.,"real 10-column Spider cards readable at 960 pixels")
  print("Spider minimum card width at 960px ",min_card_width)
 else:check(false,"real Spider rules fixture")
 table.card_spatial_surface.show_view(saved_view,false);await await_card_settled()
 var clicked:=false
 for node:Node3D in table.card_spatial_surface._active.values():
  if int(node.get_meta("id",-1))<0 or bool(node.get_meta("down",true)):continue
  var projected:Vector2=table.camera.unproject_position(node.global_position)
  if not Rect2(Vector2.ZERO,Vector2(table.viewport.size)).has_point(projected):continue
  var pt:Vector2=projected/Vector2(table.viewport.size)*table.table_hit.size
  var start_touch:=InputEventScreenTouch.new();start_touch.index=7;start_touch.position=pt;start_touch.pressed=true
  var end_touch:=InputEventScreenTouch.new();end_touch.index=7;end_touch.position=pt;end_touch.pressed=false
  table._cards_spatial_input(start_touch);table._cards_spatial_input(end_touch)
  clicked=table.card_spatial_surface.selected_zone!="" or host.session.data.moves>0
  if clicked:break
 check(clicked,"viewport camera ray selects a real physical card by touch")
 await await_card_settled()
 card_footprint("Klondike")
 # The normal stock tap is now an unambiguous single action. Use the
 # actual projected physical deck, not a hidden control in the popup.
 if host.session.data.moves==0:
  table.card_spatial_surface.selected_zone=""
  table.card_spatial_surface.selected_card=-2
  for node:Node3D in table.card_spatial_surface._active.values():
   if node.get_meta("zone","")!="stock":continue
   var pt:Vector2=table.camera.unproject_position(node.global_position)/Vector2(table.viewport.size)*table.table_hit.size
   var press:=InputEventScreenTouch.new();press.index=7;press.position=pt;press.pressed=true
   var release:=InputEventScreenTouch.new();release.index=7;release.position=pt;release.pressed=false
   table._cards_spatial_input(press);table._cards_spatial_input(release)
   if host.session.data.moves>0:break
 check(host.session.data.moves==1,"physical stock/card tap commits one legal move")
 var saved:Dictionary=host.session.snapshot()
 var seat_before:Vector3=table.card_spatial_home.origin
 var look_clock:float=table.night.seconds
 await spatial_swipe(Vector2(330.,0.));await wait(.38)
 check(not table.card_spatial_focused and not host.panel.visible and not host.spatial_click(Vector2(table.viewport.size)*.5),"real swipe away hides contextual HUD and blocks physical click")
 check(table.camera.position.distance_to(seat_before)<.045 and host.session.data.state==saved.state,"away returns to physical chair and preserves exact hand")
 await native_frame("cards-guard-look-away")
 await spatial_swipe(Vector2(-330.,0.));await wait(.65)
 check(table.card_spatial_focused and host.panel.visible and table.camera.position.distance_to(table.card_spatial_table_pose.origin)<.025,"reverse swipe returns to overhead focus")
 check(host.session.data.state==saved.state and table.night.seconds>look_clock,"look around neither pauses the watch nor changes cards")
 await native_frame("cards-guard-look-return")
 await button(find_button(host.panel,"Книга"));await wait(.62)
 check(host._page=="book" and host.session.data.moves==1,"guide while playing preserves party")
 if is_instance_valid(host._physical_book):
  check(host._physical_book.is_inspecting(),"newly picked up book starts closed")
  await native_frame("cards-guard-book-cover")
  await spatial_swipe(Vector2(82.,-29.))
  await wait(.22)
  check(host._physical_book.is_inspecting(),"closed-cover drag rotates book, does not open it")
  var hit:Vector2=table.camera.unproject_position(table.card_spatial_book.global_position)/Vector2(table.viewport.size)*table.table_hit.size
  var book_press:=InputEventScreenTouch.new();book_press.index=9;book_press.position=hit;book_press.pressed=true
  var book_release:=InputEventScreenTouch.new();book_release.index=9;book_release.position=hit;book_release.pressed=false
  table._cards_spatial_input(book_press);table._cards_spatial_input(book_release);await wait(.82)
  check(not host._physical_book.is_inspecting() and host._physical_book.is_fullscreen(),"physical tap opens isolated fullscreen book")
  var before_page:int=host._physical_book.page_index
  await fullscreen_swipe(Vector2(root.size)*Vector2(.71,.5),Vector2(root.size)*Vector2(.29,.5));await wait(.85)
  check(host._physical_book.page_index!=before_page,"horizontal book swipe flips actual pages")
  host._physical_book.goto_page(mini(6,host._physical_book.page_count()-1));await wait(.75)
 await native_frame("cards-guard-book")
 check(is_instance_valid(host._physical_book) and host._physical_book.get_parent()==table.card_spatial_book and table.card_spatial_book.get_parent()==table.camera and not table.card_spatial_surface.visible,"actual 3D book in player hands, card meshes hidden")
 await fullscreen_swipe(Vector2(root.size)*Vector2(.73,.89),Vector2(root.size)*Vector2(.73,.997));await wait(.85)
 check(host._page=="book" and is_instance_valid(host._physical_book) and host._physical_book.is_inspecting() and not host._physical_book.is_fullscreen() and not root.has_meta("nightshift_book_fullscreen") and host.session.data.state==saved.state,"lower-edge down-swipe closes fullscreen to the original physical book")
 await fullscreen_swipe(Vector2(15.,root.size.y*.61),Vector2(15.,root.size.y*.94));await wait(.65)
 check(host._page=="game" and host.session.data.state==saved.state,"second down-swipe returns to same party")
 table.close_guard_overlay();await wait(.55)
 check(not table.guard_overlay_open() and table.card_games.slots[solo_slot].session.state==saved.state and not table.cards.visible and table.solo_parked() and table.card_parked_solo_surface.visible,"return restores live world and preserves the physical new solitaire")
 table.open_table_kit("solo")
 var resume_deadline:=Time.get_ticks_msec()+12000
 while (not is_instance_valid(table.card_game_host) or table.card_game_host.session==null) and Time.get_ticks_msec()<resume_deadline:await process_frame
 check(is_instance_valid(table.card_game_host) and table.card_game_host.session!=null and table.card_game_host.session.data.state==saved.state,"work desk resumes same saved session")
 table.close_guard_overlay();await wait(.18)
 # Actual side table entry: reposition only test fixture, then use reticle.
 walker.active=true;walker.suspended=false;walker._reset_motion(Vector3(.92,.032,-2.25));walker._set_outdoor(false)
 var eye:Vector3=walker.body.position+Vector3.UP*walker.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(Tray.SURFACE-eye,Vector3.UP),eye)
 table.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
 check(head.tool=="dog_cards","physical dog table context")
 await button(head.primary)
 check(table.guard_overlay_kind=="kit_picker","actual second-table owned-kit picker")
 await button(find_button(table.guard_overlay,"Карты · 52"));await wait(.65)
 host=table.card_game_host
 check(is_instance_valid(host) and host.catalog.games.any(func(row):return row.id=="whist") and host.catalog.games.any(func(row):return row.id=="zhuchka_durak"),"eligible multi titles plus original Zhuchka retained")
 check(is_instance_valid(table.card_spatial_leaf) and table.card_spatial_leaf.get_parent()==table.space and table.dog_view,"explicit dog chair mounts authored removable physical leaf")
 physical_felt_check(true)
 await native_frame("cards-guard-multi")
 var prefer:Script=load("res://scripts/cards/preferans/provider.gd")
 var pref_state:Dictionary=prefer.new_game("preferans","sochi",42,{})
 table.card_spatial_surface.show()
 table.card_spatial_surface.show_view(prefer.view(pref_state,0),false)
 await await_card_settled()
 var min_multi:=9999.
 for mesh:Node3D in table.card_spatial_surface._active.values():
  var left:Vector2=table.camera.unproject_position(mesh.to_global(Vector3(-.5,0,0)))
  var right:Vector2=table.camera.unproject_position(mesh.to_global(Vector3(.5,0,0)))
  min_multi=minf(min_multi,left.distance_to(right)*960./float(table.viewport.size.x))
 card_footprint("Preferans multi")
 check(table.card_spatial_surface._active.size()>=30 and min_multi>=20.,"multi table real 30 cards readable")
 print("Preferans minimum card width at 960px ",min_multi)
 table.close_guard_overlay();await wait(.20)
 check(table.night.seconds>clock_before and table.card_games.slots.has(solo_slot),"world and persistent slot survived")
 # Show physical authored bookshelf from a real camera with fixed position.
 if not pictures.is_empty():
  var from:=Vector3(1.,1.62,-2.2)
  var shelf_pose:=Transform3D(Basis.looking_at(table.CARD_LIBRARY_TARGET-from,Vector3.UP),from)
  table.camera.transform=shelf_pose;head.looking=true;head.wanted=shelf_pose;head._angles(shelf_pose.basis);table.camera.fov=56.
  await wait(.10)
  await native_frame("cards-guard-bookshelf")
 check(Store.restore(bytes_to_var(var_to_bytes(g.card_games))).slots.has(solo_slot),"native save preserves active card session")
 print("CARDS GUARD ENTRY ",checks-failure,"/",checks);g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
