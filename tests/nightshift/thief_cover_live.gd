extends "res://tests/nightshift/thief_scenarios_live.gd"
## Regression of the actual v0.4.3 playtest: ordinary ground observer stops
## in the central yard and ignores the fictional game's shot event. The
## mounted production room, cast, collision, camera and action UI are reused.
func advance_seen(dt:float,eye:Vector3)->void:
 var walk=t.head_look.walk
 walk.active=true;walk.suspended=false;walk._reset_motion(eye-Vector3.UP*1.58);walk._set_outdoor(true)
 t.camera.global_position=eye
 n.front_guard=true;n.outside=true
 Night.tick(n,dt);Radio.step(n);t._raid_events();t.yard.observe(n,dt);t.raid_cast.sync(n,dt)
func _test()->void:
 root.size=Vector2i(960,450)
 folder=OS.get_environment("NIGHTSHIFT_SCENARIO_CAPTURE_DIR")
 if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
 var routes:=Routes.scenario_routes()
 for i in routes.size():
  if routes[i].role=="observe_only":scouts.append(25+i)
  else:ids.append(25+i)
 var route:=route_id("front_centre_stroll")
 var eye:=Vector3(0.,1.62,-8.)
 await mount(route,true)
 var row:Dictionary=n.thief_group.actors[0]
 var actor:Node3D=t.raid_cast.body(row.id)
 var shape:Dictionary=t.yard.cautious_shape(route,-1)
 await physics_frame
 ck(shape.looks.is_empty(),"former exposed 5s + 7s waypoint pauses removed")
 ck(not t.yard.visitor_covered(Vector3(-1.5,.0395,-12.),eye) and not t.yard.visitor_covered(Vector3(-1.8,.0395,-9.6),eye),"actual mounted geometry has no local cover at old standing points")
 var stopped:=0;var in_yard:=0;var prior:=Vector3.INF
 for _i in range(1500):
  advance_seen(.04,eye)
  if actor.position.z> -13. and actor.position.z< -8. and row.mode!="depart":
   in_yard+=1
   if row.mode=="look" or row.mode=="hide" or (prior.is_finite() and actor.position.distance_to(prior)<.0005):stopped+=1
   prior=actor.position
   if actor.position.z> -12.1:break
 ck(in_yard>12 and stopped==0 and row.mode=="travel","player sees uninterrupted transit through central yard, not a stationary checkpoint")
 await capture("10-central-ground-transit",eye,actor.global_position+Vector3.UP*.8,55.)
 var before_loss:int=n.lost;var before_index:int=n.index;var before_ammo:int=t.supply_stock.ammo
 t.camera.global_position=eye;t.camera.look_at(actor.global_position+Vector3.UP*.94,Vector3.UP)
 t.view_in_motion=false;t.salt.switch_aim();t.salt.blend=1.
 t.salt.bead=t.salt.size*.5
 ck(t.salt.ready_round(),"actual fictional game action is available after check-in")
 var before_pos:=actor.position
 t.salt.shoot()
 ck(t.supply_stock.ammo==before_ammo-1 and t.salt.effect_hit and t.salt.effect_actor==actor,"actual in-game action reaches the visible ordinary observer")
 ck(row.mode=="depart" and row.get("scared",false),"observer responds immediately rather than resume walking")
 for _i in 10:advance_seen(.04,eye)
 ck(actor.position.z<before_pos.z-.7 and actor.position.distance_to(before_pos)>1.,"same real model moves rapidly away after game reaction")
 ck(n.lost==before_loss and n.index==before_index and Night.valid(n),"ordinary observer reaction does not invent a sack loss or visit")
 await capture("11-same-ground-observer-departing",eye,actor.global_position+Vector3.UP*.8,55.)
 # A second independent mounted observer, deliberately not the selected
 # actor, still receives the existing game's ordinary sound event.
 await mount(route,true)
 row=n.thief_group.actors[0];actor=t.raid_cast.body(row.id)
 for _i in range(1500):
  advance_seen(.04,eye)
  if actor.position.z> -13. and actor.position.z< -9.:break
 before_pos=actor.position
 t.camera.global_position=eye;t.camera.look_at(Vector3(0.,2.2,-4.8),Vector3.UP)
 t.view_in_motion=false;t.salt.switch_aim();t.salt.blend=1.;t.salt.bead=t.salt.size*.5
 t.salt.shoot()
 ck(not t.salt.effect_hit and row.mode=="depart" and row.get("scared",false),"nearby miss/noise also frightens ordinary observer, without direct contact")
 for _i in 10:advance_seen(.04,eye)
 ck(actor.position.z<before_pos.z-.7 and n.lost==0,"ordinary observer leaves quickly even without contact")
 # A solid real wall beneath the window and the container interior remain
 # legitimate authored interactions; existing live fixture covers skeleton.
 await mount(route_id("left_window_listener"),true)
 row=n.thief_group.actors[0]
 for _i in range(1000):
  step(.1)
  if row.mode=="look":break
 ck(row.mode=="look" and row.look_pose=="hide","actual nearby wall listener retains crouched action")
 # The test fixture schedules a normal sack appointment while the observer
 # is at its genuine checkpoint. The production dispatcher, not direct
 # manipulation of the model, owns the additional physical actor.
 var g:Dictionary=n.thief_group
 n.raids[0][0]=int(ceil(float(n.seconds)))+1
 var until:=float(n.raids[0][0])+1.
 while n.seconds<until:step(.1)
 ck(g.actors.size()==2 and g.actors[0].slot!=g.actors[1].slot and is_instance_valid(t.raid_cast.body(g.actors[1].id)) and Night.valid(n),"two simultaneous physical NPCs keep separate slots and a valid watch")
 print("THIEF_COVER_LIVE ",checks-fails,"/",checks)
 t.get_parent().queue_free();await frames(2);quit(int(fails>0))
