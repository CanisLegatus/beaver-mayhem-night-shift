extends CanvasLayer
## Isolated full-screen view of the existing physical book, not a second reader.
## Only the model is reparented; its page textures, leaf, progress and gestures
## remain owned by Book3D. Orthographic framing is constant during page turns.
var book:Node3D
var model_orbit:Node3D
var surface:SubViewportContainer
var input_surface:Control
var view:SubViewport
var camera:Camera3D
var stage:Node3D
var host_window:Window
var extent:=Vector2.ONE
var _pointer:=-2
var _start:=Vector2.ZERO
var _distance:=0.
var _region:="outside"
var _token:=0

func setup(owner_book:Node3D,orbit:Node3D,dim:Vector2)->void:
 book=owner_book;model_orbit=orbit;extent=dim

func _ready()->void:
 host_window=get_tree().root
 layer=120
 _token=get_instance_id()
 host_window.set_meta("nightshift_book_fullscreen",_token)
 var canvas:=Control.new();canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(canvas);canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 surface=SubViewportContainer.new();surface.stretch=true;surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
 canvas.add_child(surface);surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 view=SubViewport.new();view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 view.msaa_3d=Viewport.MSAA_2X;view.gui_disable_input=true;surface.add_child(view)
 var world:=Node3D.new();view.add_child(world)
 var env:=WorldEnvironment.new();env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#182329")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color("#fff9ee");env.environment.ambient_light_energy=.72
 world.add_child(env)
 for setting in [[Vector3(-18,-28,-15),Color("#fff5e3"),.30],[Vector3(10,25,0),Color("#eaf3ff"),.14]]:
  var light:=DirectionalLight3D.new();light.rotation_degrees=setting[0];light.light_color=setting[1];light.light_energy=setting[2];world.add_child(light)
 camera=Camera3D.new();camera.position=Vector3(0,0,1.30);camera.near=.04;camera.far=5.
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.keep_aspect=Camera3D.KEEP_HEIGHT
 world.add_child(camera);camera.current=true
 stage=Node3D.new();world.add_child(stage);stage.rotation.x=PI*.5
 model_orbit.reparent(stage,false)
 input_surface=Control.new();input_surface.mouse_filter=Control.MOUSE_FILTER_STOP;input_surface.focus_mode=Control.FOCUS_ALL
 canvas.add_child(input_surface);input_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 input_surface.gui_input.connect(_gesture);input_surface.grab_focus.call_deferred()
 surface.resized.connect(_fit)
 _fit();_fit.call_deferred()

func _fit()->void:
 if not is_instance_valid(camera) or not is_instance_valid(surface):return
 var rect:=surface.size
 if rect.x<2. or rect.y<2.:rect=host_window.get_visible_rect().size
 var aspect:=maxf(.1,rect.x/maxf(1.,rect.y))
 # Paper fills the available area while retaining the genuine paper aspect.
 # A leaf rotating towards the lens changes depth only, never this framing.
 camera.size=maxf(extent.y/.965,(extent.x+.008)/(aspect*.975))

func screen_from_local(p:Vector2)->Vector2:
 return p*Vector2(view.size)/Vector2(maxf(input_surface.size.x,1.),maxf(input_surface.size.y,1.))

func _press(id:int,p:Vector2)->void:
 if _pointer!=-2 or not is_instance_valid(book) or book.is_transitioning():return
 _pointer=id;_start=p;_distance=0.;_region=book.fullscreen_hit(screen_from_local(p))
func _drag(id:int,p:Vector2)->void:
 if id==_pointer:_distance=maxf(_distance,p.distance_to(_start))
func _release(id:int,p:Vector2)->void:
 if id!=_pointer:return
 _pointer=-2
 if not is_instance_valid(book) or book.is_transitioning():return
 var d:=p-_start
 var threshold:=maxf(24.,input_surface.size.y*.08)
 if d.y>=threshold and d.y>absf(d.x)*1.25 and _region in ["outside","lower_edge"]:
  book.close_to_inspection()
 elif absf(d.x)>=threshold and absf(d.x)>absf(d.y)*1.15 and _region!="outside":
  if d.x<0.:book.next_page()
  else:book.prev_page()
 elif maxf(_distance,d.length())<maxf(8.,input_surface.size.y*.012) and _region!="outside":
  book.choose_fullscreen(screen_from_local(p))

func _gesture(event:InputEvent)->void:
 if event is InputEventScreenTouch:
  if event.canceled:
   if _pointer==event.index:_pointer=-2
  elif event.pressed:_press(event.index,event.position)
  else:_release(event.index,event.position)
 elif event is InputEventScreenDrag:_drag(event.index,event.position)
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  if event.pressed:_press(-1,event.position)
  else:_release(-1,event.position)
 elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:_drag(-1,event.position)
 elif event is InputEventKey and event.pressed and not event.echo and is_instance_valid(book):
  match event.keycode:
   KEY_LEFT,KEY_PAGEUP:book.prev_page()
   KEY_RIGHT,KEY_PAGEDOWN:book.next_page()
   KEY_ESCAPE,KEY_ENTER:book.close_to_inspection()
   _:return
 else:return
 input_surface.accept_event()

func detach()->void:
 if is_instance_valid(model_orbit) and is_instance_valid(book):model_orbit.reparent(book,false)
 if is_instance_valid(host_window) and host_window.get_meta("nightshift_book_fullscreen",0)==_token:
  host_window.remove_meta("nightshift_book_fullscreen")
 if get_parent()!=null:get_parent().remove_child(self)
 queue_free()

func discard()->void:
 if is_instance_valid(host_window) and host_window.get_meta("nightshift_book_fullscreen",0)==_token:host_window.remove_meta("nightshift_book_fullscreen")
 hide()
 queue_free()

func _exit_tree()->void:
 if is_instance_valid(host_window) and host_window.get_meta("nightshift_book_fullscreen",0)==_token:
  host_window.remove_meta("nightshift_book_fullscreen")
