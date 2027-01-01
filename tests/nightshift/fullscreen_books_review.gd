extends SceneTree
# Native actual menu/reader, physical guard card session and recorded touch gestures.
const Catalog=preload("res://scripts/books/catalog.gd")
var frames_dir:=""
var checks:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1
 print("BOOK_CHECK ",label," = ",ok)
 if not ok:printerr("FAIL BOOK ",label);quit(1)
 return ok
func wait_frames(n:=6)->void:
 for i in n:await process_frame
func snap(name:String)->void:
 if frames_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image!=null and not image.is_empty():image.save_png(frames_dir.path_join(name+".png"))
func touch(p:Vector2,pressed:bool,id:=5)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=p;ev.index=id;ev.pressed=pressed
 Input.parse_input_event(ev)
func cancel_touch(p:Vector2,id:=5)->void:
 touch(p,true,id);Input.flush_buffered_events()
 var ev:=InputEventScreenTouch.new()
 ev.position=p;ev.index=id;ev.pressed=false;ev.canceled=true
 Input.parse_input_event(ev);Input.flush_buffered_events()
 await wait_frames(2)
func gesture(from:Vector2,to:Vector2,id:=5)->void:
 touch(from,true,id);Input.flush_buffered_events()
 if from.is_equal_approx(to):
  # Real mobile tap is milliseconds: do not wait software-render frames
  # and accidentally invoke the inventory long-hold gesture.
  touch(to,false,id);Input.flush_buffered_events();await wait_frames(2);return
 await wait_frames(2)
 if not from.is_equal_approx(to):
  for i in range(1,5):
   var d:=InputEventScreenDrag.new()
   d.index=id;d.position=from+(to-from)*float(i)/4.;d.relative=(to-from)/4.
   Input.parse_input_event(d);await wait_frames(1)
 touch(to,false,id);Input.flush_buffered_events();await wait_frames(2)
func cover_point(b:Node3D,cam:Camera3D,target:Rect2)->Vector2:
 var world:Vector3=b._model.to_global(Vector3(b.extent.x*.25,b._base_y+.007,0.))
 return target.position+cam.unproject_position(world)*target.size/Vector2(cam.get_viewport().size)
func page_point(b:Node3D,u:float,v:float,right:=true)->Vector2:
 var center:float=b.extent.x*.5*.49*(1. if right else -1.)
 var world:Vector3=b._model.to_global(Vector3(center+(u-.5)*b._size_half.x,b._base_y+.001,(v-.5)*b._size_half.y))
 var l=b._fullscreen
 return l.camera.unproject_position(world)*Vector2(root.size)/Vector2(l.view.size)
func spread_turn(b:Node3D,prefix:String)->bool:
 var l=b._fullscreen;var start_size:float=l.camera.size;var start_pose:Transform3D=l.camera.transform
 var start_body:Transform3D=b._model.transform;var old:int=b.page_index
 var a:=Vector2(root.size)*Vector2(.76,.49);var z:=Vector2(root.size)*Vector2(.27,.49)
 await gesture(a,z)
 await create_timer(.13).timeout
 if not ck(b.is_transitioning() and l.camera.size==start_size and l.camera.transform==start_pose and b._model.transform==start_body,prefix+" fixed body and camera mid-leaf"):return false
 await snap(prefix+"-mid-turn")
 await create_timer(.68).timeout
 if not ck(b.page_index!=old and l.camera.size==start_size and l.camera.transform==start_pose and b._model.transform==start_body,prefix+" real swipe changed spread"):return false
 await snap(prefix+"-next-spread")
 return true
func close_spread(b:Node3D)->bool:
 var a:=Vector2(root.size)*Vector2(.73,.89);var z:=Vector2(root.size)*Vector2(.73,.997)
 await gesture(a,z);await create_timer(.75).timeout
 return ck(not b.is_fullscreen() and b.is_inspecting() and b._world_model.is_empty() and b._orbit.get_parent()==b and not root.has_meta("nightshift_book_fullscreen"),"downward returns original closed model; no duplicate overlay")
func _test()->void:
 Input.emulate_mouse_from_touch=false
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):frames_dir=arg.trim_prefix("capture=")
 if not frames_dir.is_empty():DirAccess.make_dir_recursive_absolute(frames_dir)
 root.size=Vector2i(1200,540)
 var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
 var game=main.instantiate();game.saving_allowed=false;root.add_child(game);current_scene=game
 await wait_frames(12)
 game.menu.game_requested.emit("library");await wait_frames()
 if not ck(game.mode=="library" and is_instance_valid(game.library),"production menu opens physical library"):return
 game.library.read_requested.emit("zamshel");await wait_frames(12)
 var r=game.activity
 if not ck(game.mode=="reading" and is_instance_valid(r) and is_instance_valid(r.book),"actual lore inventory reader"):return
 var book=r.book
 var closed:=cover_point(book,r.camera,r.get_global_rect())
 await snap("01-lore-closed-20x9")
 await cancel_touch(closed)
 if not ck(book.is_inspecting() and not book.is_transitioning() and r._book_gesture.pointer==-2,"canceled real touch never opens lore reader"):return
 await gesture(closed,closed);await create_timer(.9).timeout
 if not ck(book.is_fullscreen() and not book.is_inspecting(),"real closed cover tap opens lore fullscreen"):return
 if not ck(book._fullscreen.surface.size.is_equal_approx(root.get_visible_rect().size),"fullscreen overlay fills useful canvas"):return
 var ext:Vector2=book.extent;var projected_h:float=ext.y/book._fullscreen.camera.size
 var projected_w:float=ext.x/(book._fullscreen.camera.size*float(root.size.x)/root.size.y)
 if not ck(projected_h>.88 and projected_w>.79,"20:9 readable spread fills both axes"):return
 await snap("02-lore-open-20x9")
 var cancel_page:int=book.page_index
 await cancel_touch(Vector2(root.size)*Vector2(.76,.49))
 if not ck(book.page_index==cancel_page and not book.is_transitioning() and book._fullscreen._book_gesture.pointer==-2,"canceled real fullscreen touch never turns page"):return
 if not await spread_turn(book,"03-lore-20x9"):return
 var mark_key:String=book._mark_key(book.page_index-book.page_index%2+1)
 await gesture(page_point(book,.96,.976),page_point(book,.96,.976));await wait_frames()
 if not ck(mark_key in book._record().get("marks",[]),"printed bookmark hit"):return
 var prior_font:float=book.font_scale
 await gesture(page_point(book,.84,.976),page_point(book,.84,.976));await wait_frames()
 if not ck(book.font_scale>prior_font,"printed typography hit"):return
 await snap("04-lore-bookmark-20x9")
 if not await close_spread(book):return
 var dismiss0:=Vector2(12.,root.size.y*.61);var dismiss1:=Vector2(12.,root.size.y*.93)
 await gesture(dismiss0,dismiss1);await wait_frames(12)
 if not ck(game.mode=="library" and game.inventory.owns_book("zamshel"),"second downward returns actual library with ownership"):return
 game.library.closed.emit();await wait_frames(8)
 if not ck(game.mode=="menu","return to production menu"):return
 # Real 3D table path: seed a saved watch, use actual Continue entry, then
 # physical check-in and table seating. This fixture avoids waiting in apartment.
 root.size=Vector2i(960,540);await wait_frames(6)
 var Night=load("res://scripts/jobs/guard_night.gd")
 game.shift=Night.create_shift(13,13)
 game.continue_shift()
 await wait_frames(4)
 var table=game.table
 if not ck(is_instance_valid(table),"actual guard scene mounted"):return
 if DisplayServer.get_name()!="headless":table.viewport.disable_3d=true
 var deadline:=Time.get_ticks_msec()+180000
 while table.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame
 if not ck(not table.has_meta("guard_warming"),"guard warming complete"):return
 if DisplayServer.get_name()!="headless":table.viewport.disable_3d=false
 var head=table.head_look;var walk=head.walk
 walk._reset_motion(Vector3(-1.55,.032,-3.18));walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(table.CHECKIN_TARGET-eye,Vector3.UP),eye)
 table.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
 if not ck(head.tool=="checkin" and table.check_in(),"actual check-in"):return
 table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 walk._reset_motion(Vector3(0,.032,-3.18));walk._set_outdoor(false);walk.sit()
 deadline=Time.get_ticks_msec()+30000
 while table.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame
 await wait_frames(4)
 if not ck(table.is_at_table() and not table.view_in_motion and not table.guard_overlay_open(),"sat at existing desk, finished chair animation"):return
 print("GUARD gates: clock=",table.night.seconds," view_in_motion=",table.view_in_motion," checkin=",table.checkin_waiting()," desk=",table._desk_occupied_by_intellectual()," sleep=",table._guard_asleep()," aimed=",table.salt.aimed)
 # Current physical access: a real private deck record must be present on the table.
 var deck:String=game.inventory.grant_game_kit("cards52")
 if not ck(not deck.is_empty() and game.inventory.place_game_kit(deck,"solo"),"owned physical deck placed before opening active FreeCell"):return
 table.open_card_games("solo");await wait_frames(6)
 var host=table.card_game_host
 if not ck(is_instance_valid(host),"actual physical solitaire host"):return
 host._start_async("freecell","classic","random",13,0)
 deadline=Time.get_ticks_msec()+12000
 while host._page!="game" and Time.get_ticks_msec()<deadline:await process_frame
 await create_timer(.65).timeout
 if not ck(host._page=="game" and is_instance_valid(host.panel),"real card rules and physical board"):return
 var before:Dictionary=host.session.snapshot()
 var clock:float=table.night.seconds
 host.panel.book_requested.emit("freecell");await create_timer(.7).timeout
 var text_book=host._physical_book
 if not ck(is_instance_valid(text_book) and text_book.is_inspecting(),"physical card textbook over active game"):return
 await snap("05-textbook-closed-16x9")
 var screen:=cover_point(text_book,table.camera,table.table_hit.get_global_rect())
 await gesture(screen,screen,6);await create_timer(.85).timeout
 print("GUARD opened page=",host._page," alive=",is_instance_valid(text_book)," meta=",root.has_meta("nightshift_book_fullscreen"))
 if not ck(is_instance_valid(text_book) and host._page=="book" and text_book.is_fullscreen() and not text_book.is_inspecting() and text_book._world_model.orbit.get_parent()==text_book,"real guard cover tap opens isolated physical clone, original retained"):return
 var pause_at:Vector2=game.pause_hud.pause_button.get_global_rect().get_center()
 await gesture(pause_at,pause_at,6);await wait_frames(4)
 if not ck(not paused and text_book.is_fullscreen() and not game.pause_hud._available(),"real reader tap at old pause icon does not pause watch"):return
 await snap("06-textbook-open-16x9")
 if not await spread_turn(text_book,"07-textbook-16x9"):return
 if not await close_spread(text_book):return
 await gesture(Vector2(15.,root.size.y*.62),Vector2(15.,root.size.y*.94),6);await create_timer(.85).timeout
 if not ck(host._page=="game" and not is_instance_valid(host._physical_book) and host.session.data.state==before.state and host.session.data.moves==before.moves and table.night.seconds>clock,"return to exact same physical card game, watch continues"):return
 await snap("08-guard-game-restored-16x9")
 # Existing deliberate long hold still takes the physical book into the
 # inventory, distinct from opening; no live party or overlay survives it.
 host.panel.book_requested.emit("freecell");await create_timer(.7).timeout
 var borrow=host._physical_book
 if not ck(is_instance_valid(borrow) and not game.book_owned("freecell"),"unowned physical manual available for long hold"):return
 var borrow_at:=cover_point(borrow,table.camera,table.table_hit.get_global_rect())
 touch(borrow_at,true,7);Input.flush_buffered_events()
 # Input ownership intentionally measures monotonic wall time, not simulation
 # delta. --fixed-fps can advance a .85s SceneTree timer in ~114 real ms;
 # keep delivering ordinary frames while the physical finger remains held.
 var hold_until:=Time.get_ticks_msec()+850
 while Time.get_ticks_msec()<hold_until:await process_frame
 if not ck(table.tabletop.pointer==7 and Time.get_ticks_msec()-table.tabletop.started>=850,"actual monotonic hold duration and same pointer"):return
 touch(borrow_at,false,7);Input.flush_buffered_events();await create_timer(.7).timeout
 if not ck(game.book_owned("freecell") and host._page=="game" and not is_instance_valid(host._physical_book) and not root.has_meta("nightshift_book_fullscreen") and host.session.data.state==before.state,"actual long hold takes book and restores the same party"):return
 game.show_menu();await wait_frames(8)
 # Simulated external disposal while a reader is open (Android back/menu).
 var reader=load("res://scripts/books/portable_reader.gd").new()
 reader.setup("zamshel","Замшел",Catalog.pages("zamshel"),0,{})
 root.add_child(reader);await wait_frames(8)
 reader.book.open_from_inspection();await create_timer(.72).timeout
 reader.queue_free();await wait_frames(8)
 if not ck(not root.has_meta("nightshift_book_fullscreen"),"external close cleans fullscreen layer and input"):return
 game.queue_free();current_scene=null;await wait_frames(6)
 print("NIGHT_SHIFT_FULLSCREEN_BOOKS_OK ",checks)
 quit(0)
