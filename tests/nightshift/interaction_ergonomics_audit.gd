extends SceneTree
## QA-only survey of the live room geometry and real target resolver.
## Tests reachable, non-overlapping standing positions (capsule collision
## query), not a claim that every sampled position is connected by a safe path.
const Resolver=preload("res://scripts/systems/context_target_resolver.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
var failures:=0
var checks:=0
func _initialize()->void:_run.call_deferred()
func _body_clear(body:CharacterBody3D,p:Vector3)->bool:
 var collider:CollisionShape3D
 for node in body.get_children():
  if node is CollisionShape3D:collider=node;break
 if not is_instance_valid(collider):return false
 var q:=PhysicsShapeQueryParameters3D.new()
 q.shape=collider.shape;q.transform=Transform3D(collider.basis,p+collider.position)
 q.collision_mask=body.collision_mask;q.exclude=[body.get_rid()]
 return body.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _sample(eye:Vector3,point:Vector3,pick:Callable)->Array:
 var basis:=Basis.looking_at(point-eye,Vector3.UP)
 var results:Array=[]
 for offset in [Vector2.ZERO,Vector2(3,0),Vector2(-3,0),Vector2(0,3),Vector2(0,-3),Vector2(6,0),Vector2(-6,0),Vector2(0,6),Vector2(0,-6),Vector2(9,0),Vector2(-9,0),Vector2(0,9),Vector2(0,-9)]:
  var b:=basis*Basis(Vector3.UP,deg_to_rad(offset.x))*Basis(Vector3.RIGHT,deg_to_rad(offset.y))
  results.append(str(pick.call(Transform3D(b,eye))))
 return results
func _survey(key:String,point:Vector3,body:CharacterBody3D,height:float,pick:Callable,radii:Array,region:Callable,near_y:float)->void:
 var samples:=0;var center:=0;var tolerance:=0;var tolerance6:=0;var total:=0
 var steals:Dictionary={};var best_score:=-1;var best=Vector3.ZERO;var worst_score:=999;var worst=Vector3.ZERO;var worst_results:Array=[]
 for radius:float in radii:
  for i in range(16):
   var theta:=TAU*float(i)/16.
   var p:=Vector3(point.x+radius*cos(theta),near_y,point.z+radius*sin(theta))
   if not region.call(p) or not _body_clear(body,p):continue
   var eye:=p+Vector3.UP*height
   var results:=_sample(eye,point,func(pose:Transform3D)->String:return str(pick.call(p,pose)))
   samples+=1
   if results[0]==key:
    center+=1
    var acc:=results.count(key)
    tolerance+=results.slice(1,5).count(key);tolerance6+=results.slice(5,9).count(key);total+=acc
    if acc>best_score:best_score=acc;best=p
    if acc<worst_score:worst_score=acc;worst=p;worst_results=results
   else:
    steals[results[0]]=int(steals.get(results[0],0))+1
 print("ERGONOMICS ",key," anchor=",point," clear=",samples," center=",center," ±3°=",tolerance,"/",center*4," ±6°=",tolerance6,"/",center*4," hits=",total," best=",best_score,"/13 at ",best," worst=",worst_score,"/13 at ",worst," worst_results=",worst_results," center_misses=",steals)
 checks+=1
 if samples>0 and center==0:failures+=1
func _tap(button:Button)->void:
 var at:=button.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=at;event.index=4;event.pressed=pressed
  root.push_input(event,true);await process_frame
 for i in 3:await process_frame
func _guard_aim(t,p:Vector3,point:Vector3,yaw_offset:=0.0)->void:
 var h=t.head_look;var w=h.walk
 w._reset_motion(p);w.active=true;w.suspended=false;w._set_outdoor(false)
 var eye:Vector3=p+Vector3.UP*w.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(point-eye,Vector3.UP)*Basis(Vector3.UP,deg_to_rad(yaw_offset)),eye)
 t.camera.transform=pose;h.wanted=pose;h.looking=true;h._angles(pose.basis)
 h.refresh()
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 g.saving_allowed=false
 for i in 12:await process_frame
 g.menu._new.pressed.emit()
 var deadline:=Time.get_ticks_msec()+60000
 while (g.mode!="apartment" or not is_instance_valid(g.home_room)) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.home_room):printerr("FAIL mount apartment");quit(1);return
 var a=g.home_room
 for i in 8:await physics_frame
 var apt_pick:=func(p:Vector3,pose:Transform3D)->String:
  a.body.position=p;a.camera.global_transform=pose
  return a._context_target(a.surface.size*.5)
 var apt_reg:=func(p:Vector3)->bool:return (p.z>-3.0 and p.z<5.4 and p.x>-2.4 and p.x<4.8)
 for key in a.art.switches:
  var row=a.art.switches[key]
  _survey("light:"+key,row.anchor,a.body,a.EYE,apt_pick,[.55,.8,1.05,1.3,1.5],apt_reg,.032)
 if is_instance_valid(a.newspaper_model):
  _survey("newspaper",a.newspaper_model.global_position,a.body,a.EYE,apt_pick,[.55,.8,1.05,1.3,1.5],apt_reg,.032)
 # Actual apartment newspaper radial (same stance as the native regression).
 a.body.position=Vector3(-1.24,0.,1.21)
 var aim:Vector3=(a.newspaper_model.global_position+Vector3.UP*.012)-(a.body.position+Vector3.UP*a.EYE)
 a.yaw=atan2(-aim.x,-aim.z);a.pitch=asin(aim.normalized().y);a._apply_look()
 for i in 3:await process_frame
 a._refresh_context()
 if a.action.visible and a.action.text=="Читать газету":await _tap(a.action)
 print("ERGONOMICS TOUCH apartment newspaper opened=",a.has_open_newspaper())
 if not a.has_open_newspaper():failures+=1
 if a.has_open_newspaper():
  a.close_newspaper()
  for i in 6:await process_frame
 if a.has_open_newspaper():a._newspaper_closed(0)
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not is_instance_valid(t) or not is_instance_valid(t.head_look):printerr("FAIL mount guard");quit(1);return
 var h=t.head_look;var w=h.walk
 w.active=true;w._set_outdoor(false)
 await physics_frame
 w.body.position=Vector3(.80,.032,-3.18)
 t.set_guard_power_available(false)
 var targets:Dictionary=h._targets(false)
 print("GUARD TARGETS ",targets)
 var gp:=func(p:Vector3,pose:Transform3D)->String:
  w.body.position=p;t.camera.global_transform=pose
  return h._pick_prop()
 var region:=func(p:Vector3)->bool:return p.x> -2.7 and p.x<2.7 and p.z>-4.55 and p.z<-.9
 for key in targets:
  if key in ["door","front_door","window_left","window_right","gate"] or key.begins_with("breaker_"):continue
  var point:Vector3=targets[key][0]
  _survey(key,point,w.body,w.EYE_HEIGHT,gp,[.4,.6,.8,1.,1.15],region,.032)
 # Print diagnostics for a known formerly inaccessible battery tray.
 var bpos:=Vector3(2.444843,.032,-3.987157)
 var bp:Vector3=targets.battery[0]
 var beye:Vector3=bpos+Vector3.UP*w.EYE_HEIGHT
 var baim:Vector3=(bp-beye).normalized()
 w.body.position=bpos;t.camera.global_transform=Transform3D(Basis.looking_at(baim,Vector3.UP),beye)
 var cabinet:Node3D=t.supply.props.cabinet
 var tray:Node3D=t.supply.props.battery_tray
 for node in [cabinet,tray]:
  var geometry:=Resolver.mesh_box(node,0.)
  print("ERGONOMICS PLACEMENT ",node.name," world=",geometry.pose*geometry.bounds)
 for mesh:MeshInstance3D in cabinet.find_children("*","MeshInstance3D",true,false):
  var world:=mesh.global_transform*mesh.get_aabb()
  if world.end.y>=1.68:
   print("ERGONOMICS PLACEMENT part=",mesh.name," world=",world)
 if h.has_method("_pick_boxes"):
  var block:float=Resolver.blocker_depth(t.camera,beye,baim,1<<25,2.30)
  print("ERGONOMICS BATTERY selected=",h._pick_prop()," blocker=",block," anchor depth=",(bp-beye).dot(baim))
  for k in ["battery","tea"]:
   for shape in h._pick_boxes(k):
    print("ERGONOMICS BATTERY ",k," shape=",shape," exact=",Resolver.ray_box(shape,beye,baim)," forgiving=",Resolver.ray_box(shape,beye,baim,true))
 # Exterior panel: neighboring physical levers are intentionally close.
 w._set_outdoor(true)
 w.body.position=Vector3(3.55,.032,-3.18)
 var outer:Dictionary=h._targets(true)
 for key in outer:
  if not key.begins_with("breaker_"):continue
  var point:Vector3=outer[key][0]
  _survey(key,point,w.body,w.EYE_HEIGHT,gp,[.4,.6,.8,1.,1.15],func(p:Vector3)->bool:return t.breaker_bank.near(p),.032)
 w._set_outdoor(false)
 t.set_guard_power_available(true)
 # Touch on the actual radial action, using a clear physical stance and
 # a controlled 3° aim error. The baseline intentionally misses clock here.
 var clock:Vector3=targets.clock[0]
 var clock_stance:=Vector3(-.425053,.032,-3.00846)
 _guard_aim(t,clock_stance,clock,3.)
 var clock_selected:bool=h.tool=="clock" and h.primary.visible
 if clock_selected:await _tap(h.primary)
 print("ERGONOMICS TOUCH clock +3° selected=",clock_selected," notice=",t.notice.text)
 if not clock_selected or not t.notice.text.begins_with("Будильник"):failures+=1
 # Open the safe using a valid campaign code fixture, then inspect both
 # sides of the actual hinged leaf and case from collision-clear positions.
 _guard_aim(t,Vector3(-1.55,.032,-3.18),t.CHECKIN_TARGET)
 print("ERGONOMICS SAFE check-in ",t.check_in()," target=",h.tool)
 Campaign.current(t.night).phase="assigned"
 if Loan.unlock(t.night,Loan.code(t.night)):
  t.company_cell.refresh()
  await create_timer(.8).timeout
  var leaf:Node3D=t.company_cell.door
  for local_side:float in [-1.,1.]:
   var point:=leaf.to_global(Vector3(.274,0,local_side*.022))
   var normal:=leaf.global_basis.z*local_side
   for distance:float in [.48,.65,.86,1.08]:
    for angle:float in [-60.,-30.,0.,30.,60.]:
     var stance:=point+normal.rotated(Vector3.UP,deg_to_rad(angle))*distance;stance.y=.032
     if not region.call(stance) or not _body_clear(w.body,stance):continue
     _guard_aim(t,stance,point)
     print("ERGONOMICS SAFE face ",local_side," distance=",distance," angle=",angle," stance=",stance," target=",h.tool," caption=",h.primary.text if h.primary.visible else "<none>"," leaf=",h.company_aims_door() if h.has_method("company_aims_door") else false)
  # Close through the real primary action on the inner surface while the
  # loan is still in the safe; it must not mistakenly take the case.
  var inside_stance:=Vector3(1.639024,.032,-2.741434)
  _guard_aim(t,inside_stance,leaf.to_global(Vector3(.274,0,-.022)))
  var inner_selected:bool=h.tool=="company_loan" and h.primary.visible and h.primary.text=="Закрыть сейф"
  if inner_selected:await _tap(h.primary)
  print("ERGONOMICS TOUCH safe inner selected=",inner_selected," closed=",not Loan.opened(t.night)," loan_location=",g.campaign_loan_record().get("location"))
  if not inner_selected or Loan.opened(t.night) or g.campaign_loan_record().get("location")!="company":failures+=1
 # Occlusion: the back of the booth wall must not expose interior
 # phone and cabinet interactions from physically outside.
 w.active=true;w._set_outdoor(true)
 for key in ["phone","tea","company_loan","food"]:
  var p:Vector3=targets[key][0]
  var stance:=Vector3(3.35,.032,p.z)
  var eye:Vector3=stance+Vector3.UP*w.EYE_HEIGHT
  var picked:String=gp.call(stance,Transform3D(Basis.looking_at(p-eye,Vector3.UP),eye))
  print("ERGONOMICS OUTSIDE ",key," target=",picked)
  if picked==key:failures+=1
 w._set_outdoor(false)
 # Seated viewpoints use actual table pose and do not teleport to a guessed camera.
 w.active=false
 for pose in [t.table_transform,t.durak_transform]:
  t.camera.transform=pose
  var seated:Dictionary=h._targets(true)
  var selected:Dictionary={}
  for key in seated:
   var p:Vector3=seated[key][0]
   t.camera.transform=Transform3D(Basis.looking_at(p-pose.origin,Vector3.UP),pose.origin)
   selected[key]=h._pick_prop()
  print("ERGONOMICS_SEATED pose=",pose.origin," center=",selected)
 # Actual battery interaction through radial, without spending a battery.
 _guard_aim(t,Vector3(2.162,.032,-3.87),targets.battery[0])
 var battery_selected:bool=h.tool=="battery" and h.primary.visible
 if battery_selected:
  for i in 10:h._pick_prop()
  var times:=PackedInt64Array()
  for i in 200:
   var began:=Time.get_ticks_usec()
   h._pick_prop()
   times.append(Time.get_ticks_usec()-began)
  times.sort()
  print("ERGONOMICS PERF warm 200 picks CPU us p50=",times[100]," p95=",times[190]," max=",times[-1])
  await _tap(h.primary)
 print("ERGONOMICS TOUCH battery selected=",battery_selected," mode=",t.supply.mode)
 if not battery_selected or t.supply.mode!="battery":failures+=1
 print("ERGONOMICS_AUDIT ",checks," surveyed, ",failures," failures (unreachable targets, touch or visibility); center misses may include wall-side poses, investigate individually")
 g.saving_allowed=false;g.queue_free();await process_frame
 quit(int(failures>0))
