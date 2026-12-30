extends Node
## Thin adapter over the actual guard-booth viewport, walking rig and inventory.
## No secondary room, no global pause or clock reset.
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Host=preload("res://scripts/intellectual/shared/host.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
var t
var data:Dictionary
var cabinet:Node3D
var host:Node
var anchor:Node3D
var parked_host:Node
var parked_anchor:Node3D
var multi_host:Node
var multi_anchor:Node3D
var active_table:="solo"
var held_id:=""
var pending_practice_id:=""
var _target_cache:Dictionary={}
var _targets_dirty:=true
var hidden:Array[Node3D]=[]
var _board_hidden:=false
var _board_was_visible:=true
var pos_before:Transform3D
var fov_before:=56.
var walking_before:=false
var look_before:=false
var focus_pose:Transform3D
var glance_pose:Transform3D
var focus_fov:=56.
var pointer:=-2
var last:=Vector2.ZERO
var start:=Vector2.ZERO
var started:=0
var board_hit:=false
var glancing:=false
var _glance_departed:=false
var _glance_started:=false
var _glance_yaw:=0.
var _glance_pitch:=0.
var command_bar:HBoxContainer
var _command_scroll:ScrollContainer
var _hint_button:Button
var _solution_button:Button
var _step_button:Button
var _auto_button:Button
var book_reader:Node3D
var book_anchor:Node3D
var book_only:=false
var book_gesture_origin:="outside"
var book_controls:Array[Control]=[]
func setup(table,store:Dictionary)->void:
 t=table;data=store
 _restore_parked.call_deferred("solo")
 _restore_parked.call_deferred("multi")
func _restore_parked(kind:String="solo")->void:
 var r:=Store.at(data,"guard","workbench" if kind=="solo" else "multi")
 if r.is_empty() or r.has("exercise_key") or is_instance_valid(host) and host.instance_id==r.id:return
 if kind=="solo" and is_instance_valid(parked_host) or kind=="multi" and is_instance_valid(multi_host):return
 var row:=Registry.row(r.game)
 var size:=Vector2(float(row.extent[0]),float(row.extent[1]))
 size*=minf(1.,minf((1.8 if kind=="solo" else .62)/size.x,.78/size.y))
 var world_anchor:=Node3D.new();world_anchor.name="ParkedIntellectualBoard";t.space.add_child(world_anchor)
 world_anchor.position=Vector3(0,.808,-3.865) if kind=="solo" else Vector3(1.65,.448,-2.25)
 if kind=="solo":_hide_old_cards()
 var saved_host:=Host.new();saved_host.setup(data,String(r.id),world_anchor,t.camera,size)
 saved_host.set_focus(false);add_child(saved_host)
 if kind=="solo":parked_anchor=world_anchor;parked_host=saved_host
 else:multi_anchor=world_anchor;multi_host=saved_host
 saved_host.ready_for_play.connect(func():
  if is_instance_valid(saved_host) and is_instance_valid(saved_host.surface):
   t.cozy.mark_room(saved_host.surface)
   if host==saved_host:_reframe_table.call_deferred())

func _hide_old_cards()->void:
 if _board_hidden:return
 _board_was_visible=t.board_space.visible;_board_hidden=true
 t.board_space.hide()
func _restore_old_cards()->void:
 if not _board_hidden:return
 t.board_space.visible=_board_was_visible;_board_hidden=false
func _clear_parked(kind:String="solo")->void:
 var old:Node=parked_host if kind=="solo" else multi_host
 var node:Node3D=parked_anchor if kind=="solo" else multi_anchor
 if is_instance_valid(old):old.suspend();old.queue_free()
 if is_instance_valid(node):node.hide();node.queue_free()
 if kind=="solo":
  parked_host=null;parked_anchor=null
  _restore_old_cards()
 else:multi_host=null;multi_anchor=null
func targets()->Dictionary:return {}
func can_return_at(_key:String)->bool:return false

func _record(id:String)->Dictionary:return data.get("instances",{}).get(id,{})
func title_for(_key:String)->String:return ""
func has_carry()->bool:return not held_id.is_empty() and not _record(held_id).is_empty()
func held_ready()->bool:return false
func select_slot(_key:String)->bool:return false
func return_to_cabinet()->bool:return false
func open_kit(id:String,kind:String)->bool:
 var r:=_record(id)
 if r.is_empty() or r.has("exercise_key") or r.location!="guard" or r.anchor!=("workbench" if kind=="solo" else "multi"):return false
 held_id=id;active_table=kind
 return open_carried()

func open_carried()->bool:
 if not has_carry() or t.checkin_waiting() or t.night.finished or t._guard_asleep() or t.guard_overlay_open() or t.salt.aimed or t.view_in_motion:return false
 var r:=_record(held_id)
 var row:=Registry.row(r.game)
 var is_held:bool=row.placement=="held"
 if not is_held:
  if r.location!="guard" or r.anchor!=("workbench" if active_table=="solo" else "multi"):return false
 pos_before=t.camera.transform;fov_before=t.camera.fov;look_before=t.head_look.looking
 walking_before=is_instance_valid(t.head_look.walk) and t.head_look.walk.active
 if walking_before:t.head_look.walk.suspend()
 t.head_look.looking=false;t.head_look.peeking=false
 t._make_guard_overlay("intellectual",Rect2(Vector2.ZERO,t.S),t.GOLD)
 t.guard_overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 t.guard_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
 anchor=Node3D.new();anchor.name="IntellectualPhysicalAnchor"
 var size:=Vector2(float(row.extent[0]),float(row.extent[1]))
 if is_held:
  t.camera.add_child(anchor);anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.38))
  focus_pose=pos_before;focus_fov=fov_before
 else:
  t.space.add_child(anchor);anchor.position=Vector3(0,.808,-3.865) if active_table=="solo" else Vector3(1.65,.448,-2.25)
  var scale_factor:=minf(1.,minf((1.8 if active_table=="solo" else .62)/size.x,.78/size.y));size*=scale_factor
  if active_table=="solo":_hide_old_cards()
  var aim:Vector3=anchor.position
  focus_fov=51.
  var height:=maxf(.60,size.y*.60/tan(deg_to_rad(focus_fov*.5)))
  var eye:=aim+Vector3(0,height,.23)
  focus_pose=Transform3D(Basis.looking_at(aim-eye,Vector3.UP),eye)
  _camera_focus(focus_pose,focus_fov)
 glance_pose=pos_before;glancing=false;_glance_departed=false
 if r.game=="domino" and r.get("state")==null and not r.has("initial_options"):r.initial_options={"zhuchka":true}
 var prior:Node=parked_host if active_table=="solo" else multi_host
 if is_instance_valid(prior) and prior.instance_id==held_id:
  anchor.queue_free();anchor=parked_anchor if active_table=="solo" else multi_anchor;host=prior
  if active_table=="solo":parked_host=null;parked_anchor=null
  else:multi_host=null;multi_anchor=null
  if is_held:
   anchor.reparent(t.camera,false);anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.38));anchor.show()
  host.set_focus(true)
 else:
  host=Host.new();host.setup(data,held_id,anchor,t.camera,size)
 host.allow_wagers=t.campaign_allows_wagers()
 if t.durak_wallet.size()==2:host.wallet=[t.durak_wallet[0],func(delta:int)->bool:
  if not bool(t.durak_wallet[1].call(delta)):return false
  t.Payroll.note_wallet(t.night,"cards_cash",delta)
  return true]
 if not host.has_meta("guard_controls_connected"):
  host.set_meta("guard_controls_connected",true)
  host.notice.connect(func(message):t._set_notice(message,t.AQUA))
  host.victory.connect(func(game:String,token:String,prize:int):t.game_victory.emit(game,token,prize))
  host.ready_for_play.connect(func():
   if is_instance_valid(host) and is_instance_valid(host.surface):
    t.cozy.mark_room(host.surface);_reframe_table.call_deferred())
  host.commands_requested.connect(_commands)
 if not host.is_inside_tree():add_child(host)
 elif host._ready_session:host._settle()
 if is_instance_valid(host.surface):_reframe_table.call_deferred()
 _button("К смене",Rect2(10,8,105,38),func():t.close_guard_overlay())
 _button("Учебник",Rect2(120,8,105,38),_open_book)
 _button("Забрать",Rect2(230,8,145,38),take_current)
 _button("Новая задача",Rect2(380,8,135,38),_variants)
 # Hints and solver playback are private tools, never in the play HUD.
 _command_scroll=ScrollContainer.new();t.guard_overlay.add_child(_command_scroll)
 _command_scroll.position=Vector2(12,t.S.y-52);_command_scroll.size=Vector2(t.S.x-24,48)
 _command_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;_command_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 command_bar=HBoxContainer.new();_command_scroll.add_child(command_bar);command_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 if is_instance_valid(host):_commands(host.last_commands)
 return true
func take_current()->void:
 if not is_instance_valid(host) or host.busy() or not has_carry():return
 var kind:=active_table
 t.close_guard_overlay()
 t.take_table_kit(kind)

func _reframe_table()->void:
 if not is_instance_valid(host) or not is_instance_valid(host.surface) or not is_instance_valid(anchor) or anchor.get_parent()!=t.space or glancing:return
 var boxes:Array[AABB]=[]
 for node in host.surface.find_children("*","VisualInstance3D",true,false):
  if node is VisualInstance3D and node.is_visible_in_tree() and node.has_method("get_aabb"):
   var raw:AABB=node.get_aabb()
   if raw.size.length_squared()>.000001:boxes.append(node.global_transform*raw)
 if boxes.is_empty():return
 var bound:=boxes[0]
 for box:AABB in boxes:bound=bound.merge(box)
 var center:=bound.get_center()
 var direction:=Vector3(0,1,.28).normalized()
 var basis:=Basis.looking_at(-direction,Vector3.UP)
 var tan_half:=tan(deg_to_rad(focus_fov*.5))
 var aspect:=float(t.viewport.size.x)/maxf(1.,t.viewport.size.y)
 var distance:=.25
 for i in 8:
  var p:=basis.inverse()*(bound.get_endpoint(i)-center)
  distance=maxf(distance,p.z+maxf(absf(p.x)/(aspect*tan_half*.94),absf(p.y)/(tan_half*.82))+.035)
 focus_pose=Transform3D(basis,center+direction*distance)
 _camera_focus(focus_pose,focus_fov)
func _camera_focus(pose:Transform3D,lens:float)->void:
 if t.camera_tween:t.camera_tween.kill()
 t.view_in_motion=true
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",pose,.27)
 t.camera_tween.parallel().tween_property(t.camera,"fov",lens,.27)
 t.camera_tween.tween_callback(func():
  t.view_in_motion=false;t.head_look.wanted=pose;t.head_look._angles(t.camera.basis)
  t._refresh_watch())
func _update_solver_controls()->void:
 pass # No player-accessible solver actions.
func _button(label:String,rect:Rect2,callback:Callable)->Button:
 return t._guard_overlay_button(label,rect,callback)
func _commands(actions:Array)->void:
 if not is_instance_valid(command_bar):return
 if is_instance_valid(_command_scroll):_command_scroll.visible=not actions.is_empty()
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
 for a in actions:
  var b=Button.new();b.text=str(a.get("label",a.get("title",a.get("type","Действие"))));command_bar.add_child(b)
  b.pressed.connect(func():if is_instance_valid(host):host.action_requested(a))
func _variants()->void:
 if not is_instance_valid(host) or host.busy():return
 var actions:Array=host.descriptor.get("variants",[])
 if is_instance_valid(_command_scroll):_command_scroll.visible=not actions.is_empty()
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
 for a in actions:
  var b=Button.new();b.text=str(a.get("title",a.get("label",a.id)));command_bar.add_child(b)
  b.pressed.connect(func():
   if not is_instance_valid(host):return
   if host.record.game=="domino":_domino_players(str(a.id))
   elif host.record.game in ["shogi","dai_shogi","xiangqi"]:_strategy_difficulty(str(a.id))
   else:host.begin(str(a.id)))
func _clear_commands()->void:
 if not is_instance_valid(command_bar):return
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
func _choice(label:String,callback:Callable)->void:
 if is_instance_valid(_command_scroll):_command_scroll.show()
 var b:=Button.new();b.text=label;command_bar.add_child(b);b.pressed.connect(callback)
func _strategy_difficulty(variant:String)->void:
 _clear_commands()
 for level in [1,2,3,4]:
  _choice(["Новичок","Любитель","Сильный","Эксперт"][level-1],func():
   if is_instance_valid(host):host.begin(variant,{"difficulty":level}))
func _domino_players(variant:String)->void:
 _clear_commands()
 var counts:=[2,4] if variant in ["kozel","sea_kozel","osel"] else [2,3,4]
 for count in counts:
  _choice("%d игрока"%count,func():_domino_difficulty(variant,count))
func _domino_difficulty(variant:String,players:int)->void:
 _clear_commands()
 for difficulty in [1,2,3]:
  _choice(["Новичок","Обычный","Сильный"][difficulty-1],func():_domino_stakes(variant,players,difficulty))
func _domino_stakes(variant:String,players:int,difficulty:int)->void:
 _clear_commands()
 for amount in ([0,2,5,10,20] if t.campaign_allows_wagers() else [0]):
  _choice("Без ставки" if amount==0 else "$%d"%amount,func():
   if is_instance_valid(host):host.begin(variant,{"zhuchka":true,"players":players,"difficulty":difficulty},amount))
func _open_book()->void:
 if not is_instance_valid(host) or host.busy() or is_instance_valid(book_reader):return
 if not _reader(String(host.record.get("game","")),false):t._set_notice("Учебник пока недоступен.",t.GOLD)
func open_slot_book(key:String)->bool:
 if not is_instance_valid(cabinet) or t.guard_overlay_open() or t._guard_asleep():return false
 var r:=_record(cabinet.instance_for(key))
 if r.is_empty():return false
 t._make_guard_overlay("intellectual_book",Rect2(Vector2.ZERO,t.S),t.GOLD)
 t.guard_overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 t.guard_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var ok:=_reader(String(r.game),true)
 if not ok and t.guard_overlay_open():t.close_guard_overlay()
 return ok
func _reader(game:String,standalone:bool)->bool:
 var item:=Catalog.item_for_intellectual(game)
 if item.is_empty():return false
 var progress:Dictionary={}
 if is_instance_valid(t.card_book_board):
  t.card_book_board.intellectual_book_take(item)
  progress=t.card_book_board.book_reading()
 var script=load("res://scripts/cards/spatial/book_3d.gd")
 if script==null:return false
 book_only=standalone
 book_anchor=Node3D.new();book_anchor.name="GuardIntellectualBookAnchor";t.camera.add_child(book_anchor)
 book_anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.70))
 book_reader=script.new();book_anchor.add_child(book_reader)
 if not book_reader.setup(Catalog.rich_id(item),progress,t.camera,Vector2(.58,.42)):
  _dismiss_book();return false
 if is_instance_valid(host):host.set_focus(false)
 if is_instance_valid(anchor) and anchor.get_parent()==t.camera:anchor.hide()
 book_reader.changed.connect(_save_book)
 book_reader.exercise_requested.connect(_exercise)
 book_reader.begin_inspection();t.cozy.mark_room(book_reader)
 book_controls.clear()
 for n in t.guard_overlay.get_children():
  if n is Control and n.visible:book_controls.append(n);n.hide()
 _save_book()
 return true
func _save_book()->void:
 if is_instance_valid(book_reader) and is_instance_valid(t.card_book_board):
  t.card_book_board.book_write_reading(book_reader.reading)
  t.card_book_board.intellectual_book_mark(Catalog.item_for_intellectual(String(book_reader.book_id)),int(book_reader.legacy_page()))
func _dismiss_book()->void:
 _save_book()
 if is_instance_valid(book_anchor):book_anchor.queue_free()
 book_anchor=null;book_reader=null;pointer=-2;book_gesture_origin="outside"
 if is_instance_valid(anchor):anchor.show()
 for n in book_controls:
  if is_instance_valid(n):n.show()
 book_controls.clear()
 _update_solver_controls()
 if book_only:
  book_only=false;t.close_guard_overlay()
 elif is_instance_valid(host):host.set_focus(not glancing)
func _process(_dt:float)->void:
 if not is_instance_valid(book_reader) or not is_instance_valid(book_anchor):return
 var pts:PackedVector3Array=book_reader.visual_fit_points()
 var aspect:=float(t.viewport.size.x)/maxf(1.,t.viewport.size.y)
 var tan_half:=tan(deg_to_rad(t.camera.fov*.5));var need:=.20
 for point in pts:
  var p:Vector3=t.camera.to_local(point)
  need=maxf(need,p.z-book_anchor.position.z+maxf(absf(p.x)/(aspect*tan_half*.94),absf(p.y)/(tan_half*.92)))
 book_anchor.position.z=-maxf(need,.25)
func _exercise(ex:Dictionary)->void:
 # A book never spawns a physical kit. Only the player's existing object may
 # be placed and used; reading instructions cannot mint free inventory.
 var game:=str(ex.get("game",""))
 t._set_notice("Для упражнения нужен свой комплект: "+String(Registry.row(game).get("title","игра")),t.AQUA)

func input(e:InputEvent)->void:
 if (not is_instance_valid(host) and not is_instance_valid(book_reader)) or t._guard_asleep() or t.view_in_motion:return
 var id:=-2;var at:=Vector2.ZERO;var press:=false;var drag:=false
 if e is InputEventScreenTouch:
  id=e.index;at=e.position;press=e.pressed
  if e.canceled:pointer=-2;return
 elif e is InputEventScreenDrag:id=e.index;at=e.position;drag=true
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION:id=-1;at=e.position;press=e.pressed
 elif e is InputEventMouseMotion and pointer==-1:id=-1;at=e.position;drag=true
 else:return
 var p:Vector2=at/t.table_hit.size*Vector2(t.viewport.size)
 if is_instance_valid(book_reader):
  if book_reader.is_transitioning():return
  if press:
   if pointer!=-2:return
   pointer=id;start=at;last=at;started=Time.get_ticks_msec();book_gesture_origin=book_reader.book_hit(p)
  elif pointer==id and drag:
   if book_gesture_origin=="body" and book_reader.is_inspecting():book_reader.inspect_drag(at-last)
   last=at
  elif pointer==id:
   var delta:=at-start
   if book_reader.is_inspecting():book_reader.inspect_release()
   if book_gesture_origin in ["lower_edge","outside"] and delta.y>45. and delta.y>absf(delta.x)*1.25:
    if book_reader.is_inspecting():_dismiss_book()
    else:book_reader.close_to_inspection()
   elif book_gesture_origin!="outside" and not book_reader.is_inspecting() and absf(delta.x)>40. and absf(delta.x)>absf(delta.y):book_reader.swipe_book(delta)
   elif book_gesture_origin!="outside" and delta.length()<12.:book_reader.choose_screen(p)
   pointer=-2
  return
 if press:
  if pointer!=-2:return
  pointer=id;start=at;last=at;started=Time.get_ticks_msec();_glance_started=glancing
  # The same exterior gesture works for both tabletop and held objects.
  # Inside the real object, the surface still owns its natural manipulation.
  var glance_edge:bool=at.x<24. or at.x>float(t.table_hit.size.x)-24. or at.y>float(t.table_hit.size.y)-18.
  board_hit=not glancing and not glance_edge and host.pointer_press(p)
 elif pointer==id and drag:
  var d:=at-last
  if board_hit:host.pointer_drag(p,d/t.table_hit.size*Vector2(t.viewport.size))
  elif glancing or start.distance_to(at)>14.:
   if not glancing:
    glancing=true;_glance_departed=false;host.set_focus(false);t.camera.transform=glance_pose;t.camera.fov=fov_before;t.head_look._angles(t.camera.basis)
    # Lower a held puzzle out of view, leave tabletop pieces physically
    # where they are, and remove only the game controls while looking away.
    if is_instance_valid(anchor) and anchor.get_parent()==t.camera:anchor.hide()
    if is_instance_valid(t.guard_overlay):t.guard_overlay.hide()
    _glance_yaw=t.head_look.yaw;_glance_pitch=t.head_look.pitch
    t._refresh_watch()
   t.head_look.yaw=wrapf(t.head_look.yaw-d.x*t.head_look.look_sensitivity(),-PI,PI)
   t.head_look.pitch=clampf(t.head_look.pitch-d.y*t.head_look.look_sensitivity(),-1.30,1.10)
   glance_pose.basis=Basis(Vector3.UP,t.head_look.yaw)*Basis(Vector3.RIGHT,t.head_look.pitch)
   t.camera.transform=glance_pose;t.head_look.wanted=glance_pose
   if _gaze_delta()>deg_to_rad(20.):_glance_departed=true
  last=at
 elif pointer==id:
  if board_hit:host.pointer_release(p,Time.get_ticks_msec()-started)
  elif glancing and _gaze_delta()<deg_to_rad(14.):
   glancing=false;_glance_departed=false
   if is_instance_valid(anchor):anchor.show()
   if is_instance_valid(t.guard_overlay):t.guard_overlay.show()
   host.set_focus(true);_camera_focus(focus_pose,focus_fov)
   # Preserve the physical seated pose; return to one original gaze only.
   glance_pose=pos_before
   t._refresh_watch()
  pointer=-2;board_hit=false
func _gaze_delta()->float:
 return maxf(absf(wrapf(float(t.head_look.yaw)-_glance_yaw,-PI,PI)),absf(float(t.head_look.pitch)-_glance_pitch))
func close()->void:
 if is_instance_valid(book_reader) and book_reader.is_inspecting():book_reader.inspect_release()
 pointer=-2;book_gesture_origin="outside"
 _save_book()
 if is_instance_valid(book_anchor):book_anchor.queue_free()
 book_anchor=null;book_reader=null;book_controls.clear()
 if book_only:book_only=false;return
 if not is_instance_valid(host):return
 if t.camera_tween:t.camera_tween.kill()
 t.view_in_motion=false
 if is_instance_valid(host) and is_instance_valid(anchor) and anchor.get_parent()==t.camera:
  anchor.reparent(t.space,false);anchor.transform=Transform3D(Basis.IDENTITY,Vector3(0,.808,-3.865));anchor.show()
  _hide_old_cards()
 if is_instance_valid(host) and is_instance_valid(anchor) and anchor.get_parent()==t.space:
  host.set_focus(false)
  if active_table=="solo":parked_host=host;parked_anchor=anchor
  else:multi_host=host;multi_anchor=anchor
 else:
  if is_instance_valid(host):host.suspend();host.queue_free()
  if is_instance_valid(anchor):anchor.queue_free()
  _restore_old_cards()
 host=null;anchor=null
 t.camera.transform=glance_pose if glancing else pos_before;t.camera.fov=fov_before
 t.head_look.wanted=t.camera.transform;t.head_look.looking=look_before or glancing;t.head_look._angles(t.camera.basis)
 if walking_before and is_instance_valid(t.head_look.walk):
  # Held objects never moved the body; resume at exactly the same standing
  # position and current eye rotation instead of tweening to the old gaze.
  var walker=t.head_look.walk
  walker.reset_input();walker.body.velocity=Vector3.ZERO
  walker.suspended=false;walker.active=true
  t.head_look.looking=true;t.head_look.peeking=false
  t.head_look.wanted=t.camera.transform
 glancing=false;pointer=-2;command_bar=null;_command_scroll=null
