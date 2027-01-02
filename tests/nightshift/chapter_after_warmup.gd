extends SceneTree
# Test the production menu, apartment context, guard warm loader and chapter.
# Native mode never disables 3D or short-circuits the real render passes.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var game:Control
var checks:=0
var failed:=0
var out:String
var isolate:String
var passes_seen:Array[Vector2i]=[]
var native:=false

func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failed+=1;printerr("FAIL CHAPTER ORDER: ",label)
 else:print("CHAPTER ORDER PASS ",label)
 return ok
func wait_for(pred:Callable,ms:=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func frames(n:=2)->void:
 for i in n:await process_frame
func touch(index:int,p:Vector2,pressed:bool)->void:
 var event:=InputEventScreenTouch.new()
 event.index=index;event.position=p;event.pressed=pressed
 root.push_input(event,true);await process_frame
func tap(b:Button,index:=7)->void:
 var point:=b.get_global_rect().get_center()
 await touch(index,point,true);await touch(index,point,false)
func drag(index:int,p:Vector2,delta:Vector2)->void:
 var event:=InputEventScreenDrag.new()
 event.index=index;event.position=p;event.relative=delta
 root.push_input(event,true);await process_frame
func shot(name:String)->void:
 if not native:return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if expect(image!=null and not image.is_empty(),"real native frame "+name):expect(image.save_png(out.path_join(name+".png"))==OK,"saved "+name)
func durable_waiting()->bool:
 return not game.shift.is_empty() and float(game.shift.night.seconds)==0. and game.shift.night.checkin.phase=="waiting" and game.shift.night.campaign.phase=="awaiting"
func load_saved()->Dictionary:
 var f:=FileAccess.open(isolate,FileAccess.READ)
 if f==null:return {}
 var data:Variant=f.get_var(false)
 return data if data is Dictionary else {}
func door()->bool:
 if not await wait_for(func():return game.mode=="apartment" and is_instance_valid(game.home_room),60000):return false
 var room:Control=game.home_room
 room.body.position=Vector3(-.84,0.,4.57);room.yaw=PI;room.pitch=0.;room._apply_look()
 await physics_frame;await frames(2)
 if not expect(room.action.visible,"actual shared apartment door context"):return false
 await tap(room.action)
 return await wait_for(func():return game.mode!="apartment",15000)
func active_title(day:int)->bool:
 var title:Control=game.day_intro
 return game.mode=="intro" and is_instance_valid(game.table) and is_instance_valid(title) and title.day==day and title.day_label.text=="ДЕНЬ %d"%day and title.chapter_label.text==Campaign.title(day).to_upper()

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 native=DisplayServer.get_name()!="headless"
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://chapter-order"
 DirAccess.make_dir_recursive_absolute(out)
 game=load("res://scenes/main.tscn").instantiate()
 root.add_child(game);await frames(4)
 isolate="user://ns-chapter-order-%d.dat"%Time.get_ticks_usec()
 game.save_path=isolate;game.saving_allowed=true
 var before_exercise:Dictionary=game.inventory.snapshot().duplicate(true)
 game._intellectual_exercise({"game":"fifteen","seed":92,"variant":"","options":{}})
 expect(game.inventory.snapshot()==before_exercise,"standalone exercise cannot mint/alter owned game kits")
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var b:Button=game.menu.find_child("NewShift",true,false)
 if not expect(is_instance_valid(b) and not b.disabled,"real NewShift"):quit(1);return
 await tap(b)
 if not expect(await door(),"physical apartment door dispatch"):quit(1);return
 if native:
  if not await _native_order():quit(1);return
 else:
  if not await _headless_resume():quit(1);return
 game.saving_allowed=false;game.queue_free();await frames(4)
 DirAccess.remove_absolute(isolate)
 print("CHAPTER_ORDER_", "NATIVE " if native else "RESUME ", "OK" if failed==0 else "FAIL", " checks=",checks," failed=",failed)
 if paused:paused=false
 quit(0 if failed==0 else 1)

func _focus_company(t)->bool:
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

func _native_order()->bool:
 # No title exists when the real authored loading screen is doing work.
 if not expect(game.mode=="warming" and is_instance_valid(game.table) and not is_instance_valid(game.day_intro),"warmup first, no title yet"):return false
 var watch:Control=game.table
 var warm:Control=watch.find_child("GuardShiftLoading",true,false)
 if not expect(is_instance_valid(warm) and watch.has_meta("guard_warming") and not watch.can_process() and warm.planned_passes>0,"actual guarded loader and nonprocessing watch"):return false
 var planned:int=warm.planned_passes
 var initial:int=warm.completed_passes
 warm.pass_completed.connect(func(done:int,total:int):passes_seen.append(Vector2i(done,total)))
 expect(not is_instance_valid(game.pause_hud) and not is_instance_valid(game.campaign_hud) and durable_waiting(),"gameplay HUD and clock do not run under warmup")
 expect(not game.campaign_allows_wagers() and watch.durak_panel._stakes.practice,"campaign practice mode bound while warming")
 var foot:Vector3=watch.head_look.walk.body.position
 await touch(8,Vector2(140,400),true);await drag(8,Vector2(140,340),Vector2(0,-60));await touch(8,Vector2(140,340),false)
 expect(watch.head_look.walk.body.position==foot and durable_waiting(),"raw warmup input consumed without movement/check-in")
 if not expect(await wait_for(func():return is_instance_valid(warm) and warm.completed_passes>=4,120000),"real loading progress advances"):return false
 expect(game.mode=="warming" and not is_instance_valid(game.day_intro) and warm.bar.value==float(warm.completed_passes),"progress before title from actual pass count")
 await shot("01_real_warmup")
 if not expect(await wait_for(func():return game.mode=="intro",380000),"real final warm pass triggers chapter"):return false
 if not expect(active_title(1) and game.table==watch and not watch.has_meta("guard_warming"),"day one title after warming, same watch"):return false
 expect(passes_seen.size()==planned-initial and not passes_seen.is_empty() and passes_seen.back()==Vector2i(planned,planned),"all actual render passes completed before title")
 var consecutive:=true
 for i in passes_seen.size():
  if passes_seen[i]!=Vector2i(initial+i+1,planned):consecutive=false
 expect(consecutive,"exact consecutive pass plan without second warmup")
 expect(watch.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED and not watch.can_process() and durable_waiting(),"prepared framebuffer suspended beneath title")
 var arrival:Transform3D=watch.camera.transform
 expect(arrival.origin.distance_to(watch.head_look.walk.ARRIVAL+Vector3.UP*watch.head_look.walk.EYE_HEIGHT)<.05,"final warm pass restores physical arrival camera")
 expect(game.chapter_pending and load_saved().get("chapter_pending",false)==true,"unfinished arrival durable until chapter complete")
 var title:Control=game.day_intro
 if not expect(await wait_for(func():return is_instance_valid(title) and title.elapsed>=1.95 and title.elapsed<3.35,10000),"chapter fades in at normal time"):return false
 expect(title.day_label.modulate.a>.96 and title.chapter_label.modulate.a>.96,"fully revealed day and subtitle")
 await shot("02_day_after_warmup")
 await touch(9,Vector2(140,400),true);await drag(9,Vector2(140,340),Vector2(0,-60));await touch(9,Vector2(140,340),false)
 expect(watch.head_look.walk.body.position==foot and durable_waiting(),"title swallows stale FPS gestures")
 if not expect(await wait_for(func():return game.mode=="shift",15000),"chapter finishes directly into guard"):return false
 if not expect(game.table==watch and not is_instance_valid(game.day_intro) and not is_instance_valid(watch.find_child("GuardShiftLoading",true,false)),"no second mount or loading after title"):return false
 expect(watch.can_process() and watch.viewport.render_target_update_mode==game.chapter_view_update and durable_waiting() and not game.chapter_pending,"first playable frame restores exact viewport and awaits check-in")
 expect(is_instance_valid(game.pause_hud) and game.pause_hud.watch==watch and is_instance_valid(game.campaign_hud),"one shared gameplay HUD installed only now")
 expect(watch.durak_panel._stakes.practice and not game.campaign_allows_wagers(),"campaign restriction preserved after reveal")
 await shot("03_first_physical_frame")
 # Book-reader fullscreen arbitration: no genuine reader on this isolated
 # branch, but the exact shared root metadata must suppress raw HUD capture.
 var hud:Control=game.pause_hud
 var icon:Vector2=hud.pause_button.get_global_rect().get_center()
 root.set_meta("nightshift_book_fullscreen",true)
 await touch(7,icon,true);await touch(7,icon,false)
 expect(not paused and not hud._available(),"fullscreen reader metadata blocks raw pause")
 root.remove_meta("nightshift_book_fullscreen")
 await frames(2);await tap(hud.pause_button)
 if not expect(paused and hud.shade.visible,"real pause after chapter still works"):paused=false;return false
 await tap(hud.resume_button)
 expect(not paused and durable_waiting(),"resuming leaves shift unstarted")
 expect(Context.checked_in(watch),"physical terminal starts only after reveal")
 await frames(4)
 expect(float(watch.night.seconds)>0.,"shift time now advances")
 # Actual final integration captures the revised physical company plaque.
 if is_instance_valid(watch.get("company_cell")):
  watch.toggle_guard_breaker("breaker_7")
  if expect(_focus_company(watch) and watch.company_cell.available(),"real issued company tray target after check-in"):
   await frames(3);await shot("04_final_company_tray")
 return failed==0

func _headless_resume()->bool:
 # A headless executor has no GPU to warm; production headless loader
 # returns through the same completion signal. Native proof tests all passes.
 if not expect(await wait_for(func():return active_title(1),10000),"headless completed-loader handoff title"):return false
 var seed:int=game.shift.night.seed
 var serial:int=game.serial
 expect(game.chapter_pending and load_saved().get("chapter_pending",false)==true and durable_waiting(),"arrival persisted before title complete")
 # Escape is deliberately allowed to return to menu during title.
 var esc:=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=true;root.push_input(esc,true);await frames(2)
 esc=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=false;root.push_input(esc,true);await frames(2)
 if not expect(game.mode=="menu" and game.chapter_pending and not is_instance_valid(game.table),"interrupt title leaves pending same watch"):return false
 expect(load_saved().get("chapter_pending",false)==true and game.shift.night.seed==seed and game.serial==serial,"pending saved without creating new shift")
 var cold=load("res://scripts/nightshift/root.gd").new();cold.save_path=isolate;cold.restore_local()
 expect(cold.chapter_pending and cold.shift.night.seed==seed and cold.serial==serial,"cold restore preserves pending arrival")
 cold.free()
 var cont:Button=game.menu.find_child("Continue",true,false)
 if not expect(is_instance_valid(cont) and not cont.disabled,"actual Continue from pending arrival"):return false
 await tap(cont)
 if not expect(await wait_for(func():return active_title(1),10000),"pending Continue warms then replays same chapter"):return false
 var watch:Control=game.table
 expect(game.shift.night.seed==seed and game.serial==serial and durable_waiting(),"no duplicate shift on interrupted arrival")
 if not expect(await wait_for(func():return game.mode=="shift",10000),"same prepared room revealed"):return false
 expect(game.table==watch and not game.chapter_pending and not is_instance_valid(game.day_intro),"title consumed, same table")
 game._finish_save_worker()
 expect(load_saved().get("chapter_pending",true)==false,"consumed arrival persisted")
 var hud:Control=game.pause_hud
 root.set_meta("nightshift_book_fullscreen",true)
 # Test immediate GUI fallback before the frame that hides this icon.
 hud.pause_button.pressed.emit()
 expect(not paused and not hud._available(),"fullscreen reader blocks immediate GUI pause callback")
 var point:Vector2=hud.pause_button.get_global_rect().get_center()
 await touch(8,point,true);await touch(8,point,false)
 expect(not paused and not hud._available(),"fullscreen reader blocks actual raw pause touch")
 root.set_meta("nightshift_book_fullscreen",17)
 hud.pause_button.pressed.emit()
 expect(not paused and not hud._available(),"positive actual BookFullscreen ownership token blocks GUI pause")
 await touch(8,point,true);await touch(8,point,false)
 expect(not paused and not hud._available(),"positive token blocks actual raw pause touch")
 root.remove_meta("nightshift_book_fullscreen");await frames(2)
 await tap(hud.pause_button);await tap(hud.menu_button)
 if not expect(game.mode=="menu" and not paused and not game.chapter_pending,"actual save/menu after seen title"):return false
 await tap(game.menu.find_child("Continue",true,false))
 if not expect(await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table),12000),"ordinary Continue returns directly"):return false
 expect(not is_instance_valid(game.day_intro) and game.shift.night.seed==seed and game.serial==serial and durable_waiting(),"ordinary Continue never repeats consumed chapter")
 return failed==0
