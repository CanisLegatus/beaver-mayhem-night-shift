extends Control
## Global inventory entry for the same rich physical book used in guard rooms.
signal exercise_requested(exercise:Dictionary)
signal changed(page:int)
signal closed(page:int)
signal revealed
signal progress_changed(progress:Dictionary)
const BookModel=preload("res://scripts/cards/spatial/book_3d.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
var book:Node3D
var viewport:SubViewport
var surface:SubViewportContainer
var camera:Camera3D
var progress:Dictionary={}
var item_id:=""
var manuscript:Array=[]
var title_text:=""
var _legacy_style:Dictionary={}
var mark:int=0
var page_index:int=0
var _reading=false
var _closing=false
var effects_muted:bool=false:
 set(value):
  effects_muted=value
  if is_instance_valid(book):book.effects_muted=value
const BookGesture=preload("res://scripts/systems/book_gesture.gd")
var _book_gesture:=BookGesture.new(BookGesture.Profile.PORTABLE)
var _camera_target:=0.7
var _fit_points:=PackedVector3Array()
func setup(id:String,title:String,pages:Array,start_page:int,reading:Dictionary,style:Dictionary={})->void:
 item_id=id;title_text=title;manuscript=pages;mark=start_page;page_index=mark;progress=reading.duplicate(true);_legacy_style=style.duplicate()
func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 process_mode=Node.PROCESS_MODE_ALWAYS
 mouse_filter=MOUSE_FILTER_STOP
 surface=SubViewportContainer.new();surface.stretch=true;surface.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(surface);surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 viewport=SubViewport.new();viewport.disable_3d=false;viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 viewport.msaa_3d=Viewport.MSAA_2X;surface.add_child(viewport)
 var space:=Node3D.new();viewport.add_child(space)
 var env:=WorldEnvironment.new();env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#182823")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("#e4e6d5");env.environment.ambient_light_energy=.75
 space.add_child(env)
 for setting in [[Vector3(-32,-45,-20),Color("#ffe5bd"),1.1],[Vector3(-58,110,15),Color("#cfede1"),.65]]:
  var light:=DirectionalLight3D.new();light.rotation_degrees=setting[0];light.light_color=setting[1];light.light_energy=setting[2];space.add_child(light)
 camera=Camera3D.new();camera.position=Vector3(0,0,.68);camera.current=true;camera.fov=49.;space.add_child(camera)
 book=BookModel.new();space.add_child(book);book.rotation.x=PI*.5;book.effects_muted=effects_muted
 var ok:bool=book.setup(Catalog.rich_id(item_id),progress,camera,Vector2(.58,.42)) if Catalog.is_rich(item_id) else book.setup_legacy(item_id,title_text,manuscript,mark,progress,camera,Vector2(.58,.42),Catalog.ITEMS.get(item_id,_legacy_style))
 if not ok:
  _closing=true
  closed.emit.call_deferred(page_index)
  return
 book.changed.connect(_record)
 book.exercise_requested.connect(func(exercise):exercise_requested.emit(exercise))
 book.inspection_changed.connect(_inspection)
 book.begin_inspection();resized.connect(_fit)
 _fit(true);_fit.call_deferred(true)
 _record()
func _physical_envelope()->PackedVector3Array:
 if not is_instance_valid(book):return PackedVector3Array()
 if book.has_method("visual_fit_points"):
  return book.call("visual_fit_points")
 var e:Vector2=book.extent
 var m:Node3D=book.get("_model")
 if not is_instance_valid(m):return PackedVector3Array()
 # The closed book occupies one side of the spine. During the fold the
 # complete spread is bounded; physical scale is untouched by camera framing.
 var closed_only:bool=book.is_inspecting() and not book.is_transitioning()
 var xmin:float=-e.x*.025 if closed_only else -.5*e.x
 var xmax:float=.50*e.x
 var points:=PackedVector3Array()
 for x in [xmin,xmax]:
  for y in [-.003,e.y*.10]:
   for z in [-e.y*.51,e.y*.51]:
    points.append(m.to_global(Vector3(x,y,z)))
 return points
func _fit(immediate:bool=false)->void:
 if not is_instance_valid(camera) or not is_instance_valid(book) or book.is_fullscreen():return
 var aspect:=maxf(.1,size.x/maxf(1.,size.y))
 var tan_half:=tan(deg_to_rad(camera.fov*.5))
 _fit_points=_physical_envelope()
 var needed:=.16
 var margin_x:=.94
 var margin_y:=.92
 for p in _fit_points:
  var required:float=p.z+maxf(absf(p.x)/(aspect*tan_half*margin_x),absf(p.y)/(tan_half*margin_y))
  needed=maxf(needed,required)
 _camera_target=needed
 if immediate:camera.position.z=_camera_target
func _process(delta:float)->void:
 if not is_instance_valid(book) or not is_instance_valid(camera) or book.is_fullscreen():return
 if book.is_inspecting() or book.is_transitioning() or absf(camera.position.z-_camera_target)>.001:
  _fit()
  # Smoothly zoom, but never let fast rotation clip a physical corner.
  camera.position.z=lerpf(camera.position.z,_camera_target,1.-exp(-12.*delta))
  var safe:=.10
  var aspect:=maxf(.1,size.x/maxf(1.,size.y));var t:=tan(deg_to_rad(camera.fov*.5))
  for p in _fit_points:
   safe=maxf(safe,p.z+maxf(absf(p.x)/(aspect*t*.99),absf(p.y)/(t*.99)))
  camera.position.z=maxf(camera.position.z,safe)
func _screen_point(local:Vector2)->Vector2:
 return local*Vector2(viewport.size)/Vector2(maxf(size.x,1.),maxf(size.y,1.))
func _physical_rect()->Rect2:
 if _fit_points.is_empty():return Rect2()
 var p:=camera.unproject_position(_fit_points[0]);var bounds:=Rect2(p,Vector2.ZERO)
 for point in _fit_points:bounds=bounds.expand(camera.unproject_position(point))
 return bounds
func _at_dismiss_edge(p:Vector2,on_book:bool)->bool:
 if not on_book:return true
 var rect:=_physical_rect()
 return p.y>=rect.end.y-maxf(18.,rect.size.y*.12)
func _inspection(inspecting:bool)->void:
 _reading=not inspecting
 _fit()
 if _reading:revealed.emit()
func _record()->void:
 if not is_instance_valid(book):return
 page_index=book.legacy_page()
 progress=book.reading.duplicate(true)
 progress_changed.emit(progress)
 changed.emit(page_index)
func close_reader()->void:
 cancel_gesture()
 if _closing:return
 if is_instance_valid(book):
  if book.is_transitioning():return
  if not book.is_inspecting():book.close_to_inspection();return
 _closing=true;_record();closed.emit(page_index)
func _open_or_close()->void:
 if not is_instance_valid(book):return
 if book.is_inspecting():book.open_from_inspection()
 else:book.close_to_inspection()
func request_turn(direction:int)->void:
 if not _reading or not is_instance_valid(book):return
 if direction>0:book.next_page()
 elif direction<0:book.prev_page()
func _press(p:Vector2)->bool:
 return _book_gesture.begin(book.book_hit(_screen_point(p)),book.is_inspecting())
func _motion(delta:Vector2)->void:
 if not is_instance_valid(book):return
 var orbit:=_book_gesture.motion(delta,book.is_inspecting())
 if not orbit.is_zero_approx():book.inspect_drag(orbit)
func _release(p:Vector2,delta:Vector2)->void:
 if not is_instance_valid(book):_book_gesture.cancel();return
 var screen:=_screen_point(p)
 if _book_gesture.needs_inspect_release(book.is_inspecting()):book.inspect_release()
 match _book_gesture.finish(delta,0,book.is_inspecting(),book.is_transitioning(),book.hit_book(screen),size.y):
  "dismiss","close":close_reader()
  "next":request_turn(1)
  "prev":request_turn(-1)
  "tap":book.choose_screen(screen)
func cancel_gesture()->void:
 if is_instance_valid(book):
  if _book_gesture.needs_inspect_release(book.is_inspecting()):book.inspect_release()
  if book.is_fullscreen() and is_instance_valid(book._fullscreen):book._fullscreen.cancel_gesture()
 _book_gesture.cancel()
func _notification(what:int)->void:
 if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:cancel_gesture()
func _gui_input(event:InputEvent)->void:
 # Consume before a callback can synchronously close/detach the reader.
 if get_tree().paused:
  cancel_gesture();return
 _book_gesture.route(event,func():return is_instance_valid(book) and not book.is_transitioning(),_press,_motion,_release,cancel_gesture,accept_event)
func _unhandled_key_input(event:InputEvent)->void:
 if get_tree().paused:cancel_gesture();return
 if not event is InputEventKey or not event.pressed or event.echo:return
 if event.keycode not in [KEY_PAGEUP,KEY_LEFT,KEY_PAGEDOWN,KEY_RIGHT,KEY_ENTER,KEY_ESCAPE]:return
 cancel_gesture()
 # Escape must never propagate to root after closing the child: the same
 # physical Back press would then leave the apartment or reopen the menu.
 var vp:=get_viewport()
 if is_instance_valid(vp):vp.set_input_as_handled()
 match event.keycode:
  KEY_PAGEUP,KEY_LEFT:request_turn(-1)
  KEY_PAGEDOWN,KEY_RIGHT:request_turn(1)
  KEY_ENTER:_open_or_close()
  KEY_ESCAPE:close_reader()
