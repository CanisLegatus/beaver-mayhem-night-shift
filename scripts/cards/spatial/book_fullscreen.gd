extends CanvasLayer
## Isolated full-screen view of the existing physical book, not a second reader.
## Only a visual mesh clone is mounted; page textures, leaf, progress and gestures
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
const BookGesture=preload("res://scripts/systems/book_gesture.gd")
var _book_gesture:=BookGesture.new(BookGesture.Profile.FULLSCREEN)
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
 stage.add_child(model_orbit)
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

func _press(p:Vector2)->bool:
 return _book_gesture.begin(book.fullscreen_hit(screen_from_local(p)),false)
func _drag(delta:Vector2)->void:
 _book_gesture.motion(delta,false)
func _release(p:Vector2,d:Vector2)->void:
 if not is_instance_valid(book):_book_gesture.cancel();return
 match _book_gesture.finish(d,0,false,book.is_transitioning(),true,input_surface.size.y):
  "close":book.close_to_inspection()
  "next":book.next_page()
  "prev":book.prev_page()
  "tap":book.choose_fullscreen(screen_from_local(p))
func cancel_gesture()->void:
 _book_gesture.cancel()
func _notification(what:int)->void:
 if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:cancel_gesture()
func _gesture(event:InputEvent)->void:
 if get_tree().paused:cancel_gesture();return
 if _book_gesture.route(event,func():return is_instance_valid(book) and not book.is_transitioning(),_press,_drag,_release,cancel_gesture,input_surface.accept_event):return
 if event is InputEventKey and event.pressed and not event.echo and is_instance_valid(book):
  cancel_gesture()
  match event.keycode:
   KEY_LEFT,KEY_PAGEUP:book.prev_page()
   KEY_RIGHT,KEY_PAGEDOWN:book.next_page()
   KEY_ESCAPE,KEY_ENTER:book.close_to_inspection()
   _:return
  input_surface.accept_event()
func discard()->void:
 cancel_gesture()
 if is_instance_valid(host_window) and host_window.get_meta("nightshift_book_fullscreen",0)==_token:host_window.remove_meta("nightshift_book_fullscreen")
 hide()
 queue_free()

func _exit_tree()->void:
 if is_instance_valid(host_window) and host_window.get_meta("nightshift_book_fullscreen",0)==_token:
  host_window.remove_meta("nightshift_book_fullscreen")
