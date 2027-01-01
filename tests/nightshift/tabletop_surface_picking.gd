extends SceneTree
# Pure geometry equivalence + production menu standalone room touch path.
# For chess/Go, initialize a deterministic rules state without native engine
# process; the real board selection, camera, GUI dispatch and request are used.
const Pick=preload("res://scripts/systems/tabletop_interaction.gd")
const GoPosition=preload("res://scripts/go/position.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL "+label)
 else:print("OK "+label)
func wait_for(pred:Callable,ms:=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func frames(n:=3)->void:
 for i in n:await process_frame
func edge_touch(p:Vector2,pressed:bool,index:int,canceled:=false)->void:
 var event:=InputEventScreenTouch.new()
 event.position=p;event.index=index;event.pressed=pressed;event.canceled=canceled
 root.push_input(event,true);await process_frame
func tap(p:Vector2,index:=4)->void:
 await edge_touch(p,true,index)
 await edge_touch(p,false,index)
func mouse(p:Vector2,pressed:bool)->void:
 var event:=InputEventMouseButton.new()
 event.position=p;event.global_position=p;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
 root.push_input(event,true);await process_frame
func project(room,world:Vector3)->Vector2:
 return room.surface.get_global_rect().position+room.stage.camera.unproject_position(world)*room.surface.size/Vector2(room.sub.size)
func geometry()->void:
 var frame:=Transform3D(Basis(Vector3(1.,2.,3.).normalized(),.61).scaled(Vector3(.5,1.4,.8)),Vector3(.4,.6,-.2))
 for p:Vector3 in [Vector3.ZERO,Vector3(.99,0,.49),Vector3(-.99,0,-.49),Vector3(.15,0,-.25)]:
  var origin:=frame*(p+Vector3(.2,2.,-.3))
  var direction:Vector3=(frame*p-origin).normalized()
  var h:=Pick.ray_plane(origin,direction,frame,0.,Vector2(2.,1.))
  ck(Vector3(h.x,h.y,h.z).distance_to(p)<.00001 and absf(h.w-origin.distance_to(frame*p))<.00001,"scaled rotated physical plane preserves local point/world distance")
 ck(not is_finite(Pick.ray_plane(frame*Vector3(1.02,2.,0),frame.basis*Vector3.DOWN,frame,0.,Vector2(2.,1.)).w),"outside physical edge excluded")
 ck(not is_finite(Pick.ray_plane(Vector3(0,1,0),Vector3.RIGHT,Transform3D.IDENTITY).w),"parallel excluded")
 ck(not is_finite(Pick.ray_plane(Vector3(0,1,0),Vector3.UP,Transform3D.IDENTITY).w),"behind camera excluded")
 ck(Pick.ray_plane(Vector3(0,1,0),Vector3.UP,Transform3D.IDENTITY,0.,Vector2(INF,INF),.00001,false).w==-1.,"explicit infinite drag plane compatibility")
 var box:=AABB(Vector3(-.5,-.5,-.5),Vector3.ONE)
 var a:=frame*Vector3(0,2,0);var d:Vector3=(frame.origin-a).normalized()
 var hit=Pick.ray_aabb(a,d,frame,box)
 ck(hit!=null and hit.distance_to(frame*Vector3(0,.5,0))<.00001,"rotated scaled actual box hit")
 ck(Pick.ray_aabb(a,d,frame,box,.1)==null,"finite mechanical ray segment limit")
 ck(Pick.viewport_pixel(Vector2(300,135),Vector2(1200,540),Vector2(2400,1080))==Vector2(600,270),"renderer/native viewport scale")
func _test()->void:
 Input.emulate_mouse_from_touch=false
 geometry()
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();g.saving_allowed=false;root.add_child(g);current_scene=g
 if not await wait_for(func():return is_instance_valid(g.menu)):quit(1);return
 g.menu.game_requested.emit("chess")
 if not await wait_for(func():return g.mode=="chess" and is_instance_valid(g.activity)):quit(1);return
 var c=g.activity
 if not await wait_for(func():return c.phase=="menu"):quit(1);return
 c.phase="game";c.pending=false;c.active="w";c.colors="white";c.legal.assign(["e2e4","d2d4"]);c.menu.hide();c.surface.show();c.hud.show()
 for aspect:Vector2i in [Vector2i(960,540),Vector2i(1200,540)]:
  root.size=aspect;await frames(6)
  var e2:=project(c,c.stage._point("e2")+Vector3(.07,0,.03))
  var d2:=project(c,c.stage._point("d2")+Vector3(-.05,0,.04))
  ck(c.stage.square_at(Pick.viewport_pixel(e2-c.surface.get_global_rect().position,c.surface.size,Vector2(c.sub.size)))=="e2","chess real physical square and native projection "+str(aspect))
  c.selected=""
  await edge_touch(e2,true,4)
  await edge_touch(d2,true,6);await edge_touch(d2,false,6)
  ck(c.selected=="" and c.tabletop.pointer==4,"unrelated finger cannot select chess "+str(aspect))
  await edge_touch(e2,false,4)
  ck(c.selected=="e2","first finger selects through actual GUI "+str(aspect))
  await edge_touch(d2,true,4);await edge_touch(d2,false,4,true)
  ck(c.selected=="e2" and c.tabletop.pointer==Pick.NONE,"cancelled chess touch cannot move "+str(aspect))
  await edge_touch(d2,true,4);c.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
  await edge_touch(d2,false,4)
  ck(c.selected=="e2" and c.tabletop.pointer==Pick.NONE,"chess app pause clears held touch "+str(aspect))
  await mouse(d2,true);await mouse(d2,false)
  ck(c.selected=="d2","desktop mouse press behavior preserved "+str(aspect))
 c.cancel();await wait_for(func():return g.mode=="menu")
 if not is_instance_valid(g.menu):quit(1);return
 g.menu.game_requested.emit("go")
 if not await wait_for(func():return g.mode=="go" and is_instance_valid(g.activity)):quit(1);return
 var go=g.activity
 if not await wait_for(func():return go.phase=="menu"):quit(1);return
 go.menu.hide();go.surface.show();go.hud.show();go.stage.rebuild(9,true)
 go.board=GoPosition.new(9);go.phase="turn";go.player=1
 for aspect:Vector2i in [Vector2i(960,540),Vector2i(1200,540)]:
  root.size=aspect;await frames(6)
  go.phase="turn";go.move_token=""
  var center:=project(go,go.stage.stone_position(Vector2i(4,4)))
  await edge_touch(center,true,5)
  await edge_touch(center,false,7)
  ck(go.move_token=="" and go.tabletop.pointer==5,"Go wrong finger release ignored "+str(aspect))
  await edge_touch(center,false,5,true)
  ck(go.move_token=="" and go.tabletop.pointer==Pick.NONE,"Go cancellation no pending move "+str(aspect))
  await tap(center,5)
  ck(go.move_token==go.board.coordinate(Vector2i(4,4)) and go.phase=="reply","real Go touch requests exact intersection "+str(aspect))
  go.phase="turn";go.move_token=""
  await edge_touch(center,true,5);go.set_focused(false);await edge_touch(center,false,5);go.set_focused(true)
  ck(go.move_token=="" and go.tabletop.pointer==Pick.NONE,"Go focus cancellation clears held touch "+str(aspect))
  await mouse(center,true);await mouse(center,false)
  ck(go.move_token==go.board.coordinate(Vector2i(4,4)),"Go desktop mouse requests same intersection "+str(aspect))
  go.phase="result"
  var before:Vector2=go.camera_pan
  await edge_touch(center,true,5);await edge_touch(center+Vector2(70,0),false,5)
  ck(go.camera_pan!=before,"Go old pan-on-release preserved "+str(aspect))
 go._leave();await wait_for(func():return g.mode=="menu")
 if not is_instance_valid(g.menu):quit(1);return
 g.menu.game_requested.emit("backgammon")
 if not await wait_for(func():return g.mode=="backgammon" and is_instance_valid(g.activity)):quit(1);return
 var b=g.activity
 for aspect:Vector2i in [Vector2i(960,540),Vector2i(1200,540)]:
  root.size=aspect;await frames(6)
  b.session.reset(42);b.session.opening=false;b.session.player=1;b.session.rolled=[3,1];b.session.dice=[3,1];b.selected=-1;b.chosen_die=0;b.delay=0.;b._refresh()
  var m:Array=b.legal[0]
  var at:=project(b,b.stage.point_pos(m[0]))
  var to:=project(b,b.stage.point_pos(m[1]))
  await edge_touch(at,true,5)
  ck(b.selected==m[0],"backgammon actual press selects player stack "+str(aspect))
  await edge_touch(to,true,7);await edge_touch(to,false,7)
  ck(b.selected==m[0],"second finger cannot move backgammon "+str(aspect))
  b.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
  await edge_touch(at,false,5)
  ck(b.tabletop.pointer==Pick.NONE and b.selected==m[0],"backgammon focus cancellation preserves already selected stack "+str(aspect))
  var old:Dictionary=b.session.state.duplicate(true)
  await tap(to,5)
  ck(b.session.state!=old,"backgammon actual destination commits legal move "+str(aspect))
  await create_timer(.4).timeout
 b.cancel();await wait_for(func():return g.mode=="menu")
 if not is_instance_valid(g.menu):quit(1);return
 g.menu.game_requested.emit("billiards")
 if not await wait_for(func():return g.mode=="billiards" and is_instance_valid(g.activity)):quit(1);return
 var bill=g.activity
 # Neither camera placement nor the physical cue/strike path is changed.
 # Compare both playable billiards camera rays at actual cue-ball height.
 for aspect:Vector2i in [Vector2i(960,540),Vector2i(1200,540)]:
  root.size=aspect;await frames(6)
  bill.stage.cue_address(Vector2(-.45,0),Vector2.RIGHT,true)
  for overhead:bool in [false,true]:
   bill.stage.overhead(overhead)
   await frames()
   var point:=Vector3(.32,bill.stage.CLOTH+bill.stage.BALL,.15)
   var camera:Camera3D=bill.stage.view_camera()
   ck(bill.stage.aim_point(camera.unproject_position(point)).distance_to(Vector2(point.x,point.z))<.001,"billiards current physical aim plane "+str(aspect)+" overhead="+str(overhead))
 bill.stage.cue_address(Vector2.ZERO,Vector2.RIGHT,false)
 bill.cancel();await wait_for(func():return g.mode=="menu")
 g.queue_free();await frames()
 print("TABLETOP_SURFACE_PICKING ",checks-failures,"/",checks)
 quit(int(failures>0))
