extends "res://tests/nightshift/thief_scenarios_live.gd"
## Playtest regression: the guard steps onto an unobstructed approach.
## Actual production room, avatar, physical actor, cast, path, occluders and clock.
var preexisting_guard:=Vector3.INF
var early_lane:=Vector3.INF
func step(dt:float)->void:
 if preexisting_guard.is_finite():sim(dt,preexisting_guard)
 else:super.step(dt)

func sim(dt:float,local:Vector3)->void:
 var walk=t.head_look.walk
 walk.active=local.is_finite();walk.suspended=false
 walk._reset_motion(local if local.is_finite() else Vector3(0.,0.,-2.7));walk._set_outdoor(local.is_finite())
 t.camera.global_position=walk.body.global_position+Vector3.UP*1.58
 n.front_guard=local.is_finite()
 Night.tick(n,dt,t._direct_exposure(n,int(n.get("current_bag",0))));t._radio_events()
 t._raid_events();t.yard.observe(n,dt);t.raid_cast.sync(n,dt)

func exercise(route:int,p0:float,p1:float)->void:
 await mount(route,false);await physics_frame
 var row:Dictionary=n.thief_group.actors[0];var w:Dictionary=row.watch
 var actor:Node3D=t.raid_cast.body(row.id)
 var pos:=Vector3.INF
 for i in 2000:
  var was:=actor.position
  sim(.025,Vector3.INF)
  if w.stage!="approach" or w.progress>p1:break
  if w.progress<p0 or actor.position.distance_to(was)<.001 or absf(was.y-actor.position.y)>.005 or actor.position.y>1.:continue
  var test:=actor.position+(actor.position-was).normalized()*2.
  test.y=0.
  var clear:bool=t.yard.visitor_sees_guard(actor.position,test)
  if clear:pos=test;break
 ck(pos.is_finite(),"unobstructed ground encounter in requested route interval")
 if not pos.is_finite():return
 if route<0 and p0<.5:early_lane=pos
 var p:float=w.progress;var old:=actor.position;var d:=actor.position.distance_to(pos)
 sim(.025,pos)
 ck(w.progress<p and actor.position.distance_to(pos)>d and actor.position.distance_to(old)>.001,"first 25ms update moves model away, never toward avatar")
 for i in 280:sim(.025,pos)
 ck(w.stage=="approach" and w.progress<p and n.lost==0,"no U-turn toward guard after old 2.6s delay")
 ck(Night.valid(bytes_to_var(var_to_bytes(n))),"held encounter round trips validation")
 var low:float=w.progress
 for i in 800:
  sim(.025,Vector3.INF)
  if w.stage=="carry":break
 ck(w.stage=="carry","same actor resumes and reaches original sack")
 for i in 65:sim(.025,Vector3.INF)
 ck(Night.pickup_phase(w).get("has_contact",false),"same model lifted its reserved sack")
 for i in 250:sim(.025,pos)
 ck(n.lost==1 and w.stage!="approach","carrier escapes once, does not abandon sack or retry")
 print("CONFRONTATION route=",route," contact_progress=",p," held=",low," first_sample_ms=25")
# A real close pass does not have to lie in front of the current route
# tangent (the actor may have just turned). Keep the guard outside the
# narrow forward test at a collision-clear position inside the existing radius.
func exercise_flank(route:int,flank_m:=1.30,back_m:=.25,blocked:=false)->void:
 await mount(route,false);await physics_frame
 var row:Dictionary=n.thief_group.actors[0];var w:Dictionary=row.watch
 var actor:Node3D=t.raid_cast.body(row.id)
 var pos:=Vector3.INF
 var heading:=Vector3.ZERO
 for i in 1200:
  var was:=actor.position
  sim(.025,Vector3.INF)
  if w.stage!="approach" or w.progress>.88:break
  if w.progress<.25 or actor.position.distance_to(was)<.001 or absf(was.y-actor.position.y)>.005 or actor.position.y>.20 or row.mode!="travel":continue
  if route>=0:
   var shape:Dictionary=t.yard.cautious_shape(route,row.bag)
   if not blocked and Group._next_hide(shape,float(w.progress))<float(w.progress)+.035:continue
   if blocked and absf(Group._next_hide(shape,float(w.progress))-float(w.progress))<.02:continue
  heading=(actor.position-was).normalized();heading.y=0.;heading=heading.normalized()
  var offsets:Array[Vector3]=[]
  if blocked:
   for j in 12:
    var dir:=Vector3(cos(TAU*j/12.),0.,sin(TAU*j/12.))
    for dist:float in [3.,5.,7.,9.]:offsets.append(dir*dist)
  else:
   for side in [-1.,1.]:offsets.append(Vector3(-heading.z,0.,heading.x)*side*flank_m-heading*back_m)
  for offset:Vector3 in offsets:
   var test:Vector3=actor.position+offset;test.y=0.
   if body_clear(test) and t.yard.visitor_near_unblocked(actor.position,test)!=blocked:
    pos=test;break
  if pos.is_finite():break
 ck(pos.is_finite(),"reachable %s flank encounter in the actual yard"%("blocked" if blocked else "clear"))
 if not pos.is_finite():return
 var old_p:float=w.progress
 var old:=actor.position
 sim(.025,pos)
 if blocked:
  ck(w.progress>old_p and not w.get("withdrawing",false) and row.mode!="retreat","unseen outdoor guard does not trigger retreat through geometry")
 else:
  ck(w.progress<old_p and actor.position.distance_to(old)>.001,"visible side/back encounter withdraws in first 25 ms, irrespective of forward tangent")
  ck((w.get("withdrawing",false) if route<0 else row.mode=="retreat") and n.lost==0,"visible encounter initiates real retreat without theft or deletion")
 ck(Night.valid(bytes_to_var(var_to_bytes(n))),"flank reaction survives save validation")
 print("FLANK_CONFRONTATION route=",route," blocked=",blocked," distance=",pos.distance_to(old)," forward=",heading.dot(pos-old)," p_before=",old_p," p_after=",w.progress)

# Only stand in an actual accessible courtyard position (no inside booth,
# no body overlap with the real authored collision geometry).
func body_clear(p:Vector3)->bool:
 if absf(p.x)>7.70 or p.z< -18.4 or p.z>5.3 or t.head_look.walk._inside(p):return false
 var body:CharacterBody3D=t.head_look.walk.body
 var collider:CollisionShape3D
 for node in body.get_children():
  if node is CollisionShape3D:collider=node;break
 if not is_instance_valid(collider):return false
 var q:=PhysicsShapeQueryParameters3D.new()
 q.shape=collider.shape;q.transform=Transform3D(collider.global_basis,t.yard.to_global(p)+collider.position)
 q.collision_mask=body.collision_mask;q.exclude=[body.get_rid()]
 return body.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func exercise_hidden(route:int)->void:
 await mount(route,false);await physics_frame
 var row:Dictionary=n.thief_group.actors[0];var w:Dictionary=row.watch
 var actor:Node3D=t.raid_cast.body(row.id)
 # Choose a real authored hide with a reachable far/blocked and near/clear
 # pair, then reach it on the normal clock. The fixture never writes route
 # progress, hiding state or positions of the thief.
 var far:=Vector3.INF
 var near:=Vector3.INF
 var hide_at:float=-1.
 var shape:Dictionary=t.yard.cautious_shape(route,row.bag)
 var advance:=.025/Night.phase_seconds(w,"approach")
 for hp:float in shape.hides:
  var candidate:Vector3=t.yard.cautious_route_sample(route,row.bag,hp).position
  var prior:Vector3=t.yard.cautious_route_sample(route,row.bag,maxf(0.,hp-advance)).position
  if candidate.y>.35:continue
  near=Vector3.INF;far=Vector3.INF
  for j in 24:
   var dir:=Vector3(cos(TAU*j/24.),0.,sin(TAU*j/24.))
   for dist:float in [2.5,4.,6.,8.]:
    var p:=candidate+dir*dist;p.y=0.
    if body_clear(p) and t.yard.visitor_covered(candidate,p+Vector3.UP*1.58) and not t.yard.visitor_near_unblocked(prior,p):far=p;break
   var p:=candidate+dir*1.25;p.y=0.
   if body_clear(p) and t.yard.visitor_near_unblocked(candidate,p):near=p
   if near.is_finite() and far.is_finite():break
  if near.is_finite() and far.is_finite():hide_at=hp;break
 ck(near.is_finite() and far.is_finite(),"real hide with valid far blocked cover and accessible close side")
 if hide_at<0.:return
 for i in 1200:
  if Group.hidden(row):break
  if w.stage!="approach" or w.progress>hide_at+.005:break
  if float(w.progress)+advance>=hide_at-.00001:sim(.025,far)
  else:sim(.025,Vector3.INF)
 ck(Group.hidden(row) and absf(w.progress-hide_at)<.0001,"actor reached its actual covered hide through live movement")
 if not Group.hidden(row):return
 var old_p:float=w.progress
 for i in 20:sim(.025,far)
 ck(Group.hidden(row) and is_equal_approx(w.progress,old_p) and n.lost==0,"covered crouched visitor stays hidden with outdoor guard farther than 1.45m")
 sim(.025,near)
 ck(w.progress<old_p and row.mode=="retreat","covered visitor withdraws immediately when approached close with a clear line")
 ck(Night.valid(n),"hidden encounter remains save-valid")
 print("HIDDEN_CONFRONTATION route=",route," far=",far.distance_to(actor.position)," near=",near.distance_to(actor.position)," p_before=",old_p," p_after=",w.progress)

func already_outside()->void:
 preexisting_guard=early_lane
 await mount(-1,false);await physics_frame
 var row:Dictionary=n.thief_group.actors[0]
 var triggered:=false
 for i in 200:
  sim(.025,preexisting_guard)
  if row.watch.get("withdrawing",false):
   triggered=true;break
 ck(triggered and row.watch.progress<.52,"guard outside before dispatch: first exposed segment is interrupted")
 for i in 200:sim(.025,preexisting_guard)
 var id:int=row.id
 ck(row.watch.stage=="approach" and row.watch.progress<=.00001,"waits behind entry screen")
 # Still outdoors, but physically relocated to the opposite yard.
 for i in 600:
  sim(.025,Vector3(8.,0.,5.))
  if row.watch.stage=="carry":break
 ck(id==row.id and row.watch.stage=="carry","vacated lane resumes original appointment without going indoors")
 preexisting_guard=Vector3.INF

func legacy_clocks()->void:
 # A v0.4.4 save partway through the old continuous U-turn. Keep world
 # coordinates continuous on adoption, persist the retreat and permit an
 # overdue second visit without ever reversing shift time.
 var old:=Night.create(57);old.raids=[[32,12,10,0,1,-60,30],[70,12,10,1,1,-60,30]]
 Night.tick(old,40.);old.front_guard=true;Night.tick(old,.4)
 ck(old.has("presence_at") and Night.valid(old),"old serialized curve accepted")
 var before:float=old.progress
 Night.tick(old,.025,1)
 ck(old.progress<before and absf(old.progress-before)<.01 and Night.valid(old),"old approach converts without model jump")
 for i in 1200:Night.tick(old,.025,1)
 old=bytes_to_var(var_to_bytes(old))
 ck(Night.valid(old) and old.progress<=.00001 and old.lost==0,"legacy guard can hold across next appointment without corrupting save")
 old.front_guard=false
 var clock:float=old.seconds
 for i in 3000:
  Night.tick(old,.025,-1)
  if old.seconds<clock or not Night.valid(old):break
  clock=old.seconds
  if old.lost==2:break
 ck(clock==old.seconds and old.lost==2 and Night.valid(old),"both original legacy appointments clear normally once, clocks remain monotone")
 var parent:=Night.create(14);parent.raids=[];parent.radio=Radio.plan(14,[],true,1)
 var r:Dictionary=parent.radio
 parent.seconds=r.begin;Radio.step(parent)
 var a:Dictionary=r.actors[0].watch
 parent.seconds+=.75;Radio.step(parent,func(_w,_b):return -1)
 before=a.progress
 parent.seconds+=.025;Radio.step(parent,func(_w,_b):return 1)
 ck(a.progress<before and Radio.valid(r,parent.seconds),"old non-group radio actor uses per-actor exposure and preserves valid save")
func _test()->void:
 root.size=Vector2i(960,450)
 var routes:=Routes.scenario_routes()
 for i in routes.size():
  if routes[i].role=="observe_only":scouts.append(25+i)
  else:ids.append(25+i)
 var only:=OS.get_environment("NIGHTSHIFT_CONFRONTATION_ONLY")
 if only.is_empty():
  await exercise(-1,.03,.49)
  await exercise(-1,.65,.95)
  await exercise(route_id("front_green_bin_attempt"),.2,.9)
  await exercise_flank(-1)
  await exercise_flank(route_id("window_then_near_sack"))
  await exercise_flank(-1,3.4,.25)
  await exercise_flank(route_id("window_then_near_sack"),3.4,.25)
  await exercise_flank(-1,.5,3.0)
  await exercise_flank(route_id("window_then_near_sack"),.5,3.0)
 if only.is_empty() or only=="blocked":
  await exercise_flank(-1,3.4,.25,true)
  await exercise_flank(route_id("window_then_near_sack"),3.4,.25,true)
 if only.is_empty() or only=="hidden":await exercise_hidden(route_id("front_wire_cage_pause"))
 if only.is_empty():
  await already_outside()
  legacy_clocks()
 print("THIEF_CONFRONTATION_LIVE ",checks-fails,"/",checks)
 if is_instance_valid(t):t.get_parent().queue_free()
 await frames(2);quit(int(fails>0))
