extends SceneTree
## Actual public menu entry, visible pointer clicks and native sizing.
const Style=preload("res://scripts/systems/service_menu_style.gd")
const Frame=preload("res://scripts/systems/full_frame.gd")
const Resolution=preload("res://scripts/systems/scene_resolution.gd")
var game:Control
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL BOARD ROOM UI ",label)
 return ok
func frames(n:=4)->void:
 for _i in n:await process_frame
func wait_for(pred:Callable,ms:=30000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func named_button(parent:Node,key:String)->Button:
 for node in parent.find_children(key,"Button",true,false):
  if node.is_visible_in_tree() and not node.disabled:return node
 return null
func click(b:Button)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=point;event.global_position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func visible_button(parent:Node,caption:String)->Button:
 for node:Button in parent.find_children("*","Button",true,false):
  if node.text==caption and node.is_visible_in_tree() and not node.disabled:return node
 return null
func check_room(id:String)->void:
 Input.emulate_mouse_from_touch=false
 var b:=named_button(game.menu,"Games")
 if not ck(b!=null,id+" catalog button"):return
 await click(b)
 await frames()
 b=named_button(game.menu,"Game_"+id)
 if not ck(b!=null,id+" visible public game"):return
 await click(b)
 if not ck(await wait_for(func():return game.mode==id and is_instance_valid(game.activity)),id+" actual activity opened"):return
 var room:Control=game.activity
 await frames(10)
 await create_timer(.95).timeout
 var layer:=room.get_node_or_null("SafeFrameUI") as Control
 ck(is_instance_valid(layer),id+" canonical safe frame")
 if is_instance_valid(layer):
  var safe:=Frame.local_safe(room)
  var footprint:=Rect2(layer.position,layer.size*layer.scale)
  ck(safe.grow(.5).encloses(footprint),id+" safe frame fits "+str(root.size))
 if id=="backgammon":
  ck(room.sub.size==Resolution.pixel_extent(room.surface),id+" physical viewport pixel extent")
  ck(is_equal_approx(room.stage.camera.size,maxf(9.55,15.8/(float(room.sub.size.x)/room.sub.size.y))),id+" camera aspect fitted")
  ck(room.layout.get_parent()==layer and room.surface.size.x>100.,id+" layout with interactive board")
  b=visible_button(room,"В меню")
 else:
  var start:=room.start_button as Button
  var sty:=start.get_theme_stylebox("normal") as StyleBoxFlat
  ck(sty.bg_color==Color("503c29") and sty.border_color==Style.AMBER and sty.corner_radius_top_left==5,id+" exact original primary style")
  ck(start.size.x>=290 and start.size.y==48 and start.focus_mode==Control.FOCUS_NONE,id+" touch target unchanged")
  ck(room.surface.size.is_equal_approx(room.size),id+" physical surface fills scene")
  b=visible_button(room,"Вернуться в дом") if id=="chess" else visible_button(room,"Встать")
 var capture:=OS.get_environment("BOARD_ROOM_UI_CAPTURE")
 if not capture.is_empty() and DisplayServer.get_name()!="headless":
  DirAccess.make_dir_recursive_absolute(capture)
  await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  ck(img.save_png(capture.path_join(id+"_"+str(root.size.x)+".png"))==OK,id+" rendered frame")
 if ck(b!=null and Frame.global_safe(room).grow(.5).encloses(b.get_global_rect()),id+" visible exit in safe rectangle"):
  await click(b)
 else:room.cancel()
 ck(await wait_for(func():return game.mode=="menu" and is_instance_valid(game.menu)),id+" return to production title")
 await frames()
func _test()->void:
 root.size=Vector2i(960,540)
 game=load("res://scenes/main.tscn").instantiate();game.saving_allowed=false;root.add_child(game)
 await frames()
 if not ck(game.mode=="menu","real title menu"):quit(1);return
 for dimensions in [Vector2i(960,540),Vector2i(1200,540)]:
  root.size=dimensions;await frames(6)
  for id in ["chess","go","backgammon"]:
   await check_room(id)
   if game.mode!="menu":quit(1);return
 game.queue_free();await frames()
 print("BOARD_ROOM_UI_REUSE ",checks-failures,"/",checks)
 quit(int(failures>0))
