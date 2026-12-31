extends SceneTree
# Company issue route. Uses the actual apartment exit ray, physical company tray,
# physical terminal/phone/door dispatch and accepted puzzle completion,
# but deterministically positions the walker and accelerates the late clock.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const CampaignLoan=preload("res://scripts/nightshift/campaign_loan.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var passed:=0
var capture_folder:=""

const Notes=preload("res://scripts/nightshift/handover_notes.gd")
const CardSession=preload("res://scripts/cards/shared/session.gd")
const CardStats=preload("res://scripts/cards/shared/stats.gd")
func _initialize()->void:call_deferred("_probe")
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
 return predicate.call()==true

func capture(name:String)->void:
 if capture_folder.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img!=null and not img.is_empty():img.save_png(capture_folder.path_join(name+".png"))

func frames(n:int=3)->void:
 for i in n:await process_frame
func tap(p:Vector2,index:int=0)->void:
 var ev=InputEventScreenTouch.new()
 ev.position=p;ev.index=index;ev.pressed=true;root.push_input(ev,true)
 await process_frame
 ev=InputEventScreenTouch.new()
 ev.position=p;ev.index=index;ev.pressed=false;root.push_input(ev,true)
 await process_frame
func swipe(a:Vector2,b:Vector2)->void:
 var t=InputEventScreenTouch.new()
 t.position=a;t.index=0;t.pressed=true;root.push_input(t,true)
 await process_frame
 var d=InputEventScreenDrag.new()
 d.index=0;d.position=b;d.relative=b-a;root.push_input(d,true)
 await process_frame
 t=InputEventScreenTouch.new()
 t.index=0;t.position=b;t.pressed=false;root.push_input(t,true)
 await process_frame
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


func focus_paper(t,key:String)->bool:
 var head=t.head_look;var walk=head.walk
 var at:Vector3=head._targets()[key][0]
 for delta:Vector3 in [Vector3(0,0,.62),Vector3(-.25,0,.72),Vector3(.25,0,.72),Vector3(0,0,.78)]:
  walk._reset_motion(Vector3(at.x,.032,at.z)+delta)
  walk.active=true;walk.suspended=false;walk._set_outdoor(false)
  var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
  var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
  t.camera.transform=pose
  head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
  if head.tool==key:return true
 return false

func back()->void:
 var ev:=InputEventKey.new();ev.keycode=KEY_ESCAPE;ev.pressed=true;root.push_input(ev,true)
 await process_frame
 ev=InputEventKey.new();ev.keycode=KEY_ESCAPE;ev.pressed=false;root.push_input(ev,true)
 await frames(4)

func read_guard(g,t,key:String,day:int)->bool:
 if not check(focus_paper(t,key),"actual desk target "+key):return false
 await capture("day%d-guard-%s-desk"%[day,key])
 await tap(t.head_look.primary.get_global_rect().get_center())
 if not check(t.has_open_periodicals() and t.guard_overlay_kind=="desk_reading","radial opens "+key):return false
 var reader=t.desk_reader;var book=reader.book
 if not check(book.is_inspecting(),"physical object held "+key):return false
 if key=="handover" and day==1 and not check(book.page_count()==1,"complete first note and signature fit one ruled page"):return false
 await capture("day%d-guard-%s-held"%[day,key])
 var p:Vector2=reader.get_global_rect().position+reader._physical_rect().get_center()*reader.size/Vector2(reader.viewport.size)
 await tap(p)
 if not await wait_for(func():return is_instance_valid(book) and book.is_fullscreen() and not book.is_transitioning()):return false
 if not check(book.is_fullscreen(),"actual touch opens full spread "+key):return false
 await capture("day%d-guard-%s-open"%[day,key])
 var before:int=book.page_index
 var viewport_size:=Vector2(root.size)
 await swipe(viewport_size*Vector2(.71,.5),viewport_size*Vector2(.29,.5))
 await wait_for(func():return not book.is_transitioning())
 if key=="newspaper" and not check(book.page_index>before,"swipe leaf and advance paper"):return false
 await capture("day%d-guard-%s-next"%[day,key])
 await back()
 await wait_for(func():return not book.is_transitioning())
 if t.has_open_periodicals():await back()
 if not check(not t.has_open_periodicals() and not t.guard_overlay_open(),"actual Back returns to same watch"):return false
 return true

func _probe()->void:
 root.size=Vector2i(1200,540);Input.emulate_mouse_from_touch=false
 capture_folder=OS.get_environment("NS_DESK_CAPTURE_DIR")
 if not capture_folder.is_empty():DirAccess.make_dir_recursive_absolute(capture_folder)
 var day:=clampi(int(OS.get_environment("NS_LOAN_DAY")),1,2)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 await frames(5);g.saving_allowed=false
 var new_button=g.menu.find_child("NewShift",true,false)
 if not check(is_instance_valid(new_button),"actual menu"):return
 await tap(new_button.get_global_rect().get_center());await frames(8)
 if not check(g.mode=="apartment" and is_instance_valid(g.home_room),"actual home scene"):return
 g.campaign_day=day;g.serial=day-1
 var room=g.home_room
 room.configure(day,false,"dawn",day);await frames(4)
 var publication:Dictionary=room.newspaper_issue.duplicate(true)
 room.body.position=Vector3(-1.24,0.,1.21)
 var p:Vector3=room.newspaper_model.global_position+Vector3.UP*.012
 var ray:Vector3=(p-(room.body.position+Vector3.UP*room.EYE)).normalized()
 room.yaw=atan2(-ray.x,-ray.z);room.pitch=asin(ray.y);room._apply_look();await frames(3)
 if not check(room._context_target(room.surface.size*.5)=="newspaper","home ray selects folded paper"):return
 await capture("day%d-home-folded"%day)
 await tap(room.action.get_global_rect().get_center());await frames(4)
 if not check(room.has_open_newspaper(),"home held paper"):return
 var reader=room.newspaper_reader;var book=reader.book
 if not check(is_instance_valid(book),"reader model compiles"):return
 var press:Vector2=reader.get_global_rect().position+reader._physical_rect().get_center()*reader.size/Vector2(reader.viewport.size)
 await tap(press)
 if not await wait_for(func():return is_instance_valid(book) and book.is_fullscreen() and not book.is_transitioning()):quit(1);return
 await capture("day%d-home-open"%day)
 await back();await wait_for(func():return not book.is_transitioning())
 if room.has_open_newspaper():await back()
 if not check(not room.has_open_newspaper(),"Back does not quit home"):return
 # Exact runtime mount, suppress only deferred software GL prewarm.
 g.serial=day;g.shift=Night.create_shift(0,1234567+day);g.shift.night[Campaign.KEY]=Campaign.create(day)
 g._mount_shift()
 var t=g.table
 var warm=t.find_child("GuardShiftLoading",true,false)
 if is_instance_valid(warm):
  warm.free();t.remove_meta("guard_warming");t.process_mode=Node.PROCESS_MODE_INHERIT
 await frames(4)
 if not check(is_instance_valid(t.desk_periodicals) and t.desk_periodicals.removed_triangles>0,"replace decorative copies on the actual desk"):return
 if not check(t.desk_periodicals.edition("newspaper").id==publication.id,"same physical daily edition at home/work"):return
 if not check(focus_terminal(t) and t.check_in(),"actual check-in"):return
 var personal_id:String=g.inventory.grant_game_kit("cards",false)
 var session=CardSession.new()
 if not check(not personal_id.is_empty() and session.start("freecell","classic",31337,{"mode":"random"},CardStats.allocate(g.card_games.statistics)),"genuine legal solitaire session"):return
 var slot:="guard:kit:%s:solo"%personal_id
 g.card_games.slots[slot]={"session":session.data,"escrow":0,"settled":false}
 var prior_cards:Dictionary=g.card_games.slots[slot].duplicate(true)
 var prior_money:int=g.money
 if not await read_guard(g,t,"newspaper",day):quit(1);return
 if not await read_guard(g,t,"handover",day):quit(1);return
 if not check(g.money==prior_money and g.card_games.slots.get(slot,{})==prior_cards,"reading has no monetary or card game mutation"):return
 var progress:Dictionary=g.book_reading()
 var inv=load("res://scripts/nightshift/local_inventory.gd").new();inv.restore(g.inventory.snapshot())
 if not check(inv.card_book_progress()==progress,"cold inventory restore reading progress"):return
 if not check(str(Notes.issue(day,day).pages[-1].heading)=="День %d"%day,"dated colleague's note"):return
 print("NIGHT_SHIFT_DESK_PERIODICALS_OK ",passed)
 g.queue_free();current_scene=null;g=null
 await frames(12)
 quit(0)
