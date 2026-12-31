extends Node3D
## Views of independent changes in the existing yard, not another yard or pickup simulation.
const Cast=preload("res://scripts/jobs/guard_chase_cast.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
var yard
var active_nodes:Dictionary={}
var pool:Dictionary={}
var dog_and_actor_id:=-1
var release_left:=0.0

func setup(parent:Node3D)->void:
 yard=parent
 yard.add_child(self)
 for id in 5:
  pool[id]=_create(id)
  pool[id].actor.hide()

func warm_bodies()->Array[Node3D]:
 var result:Array[Node3D]=[]
 for slot:Dictionary in pool.values():result.append(slot.actor)
 return result

func _create(id:int)->Dictionary:
 var style:=Cast.new()
 style.dog_route.assign(yard.cast.dog_route);style.booth_exit=yard.cast.booth_exit
 var thief:=style.make_thief(yard)
 thief.name="RaidVisitor_%d"%id
 return {"actor":thief,"cast":style,"has_contact":false,"held_at":Vector3.ZERO,"drop_age":0.0,"drop_from":Vector3.ZERO}

func body(id:int)->Node3D:
 return active_nodes.get(id,{}).get("actor") as Node3D

func target(n:Dictionary,camera:Camera3D,window_size:Vector2,reticle:Vector2)->Dictionary:
 var best:Dictionary={}
 var distance:=INF
 if not Radio.active(n):return best
 for row:Dictionary in n.radio.actors:
  if not Radio.armed(n,row):continue
  var node:=body(row.id)
  if not is_instance_valid(node) or not node.visible:continue
  var world:=node.global_position+Vector3.UP*.94
  if camera.is_position_behind(world):continue
  var display_size:=camera.get_viewport().get_visible_rect().size
  var projected:=camera.unproject_position(world)*window_size/display_size
  var score:=((reticle-projected)/Vector2(16,26)).length_squared()
  if score<distance:
   distance=score;best={"row":row,"actor":node,"screen":projected,"hit":score<=1.}
 return best

func sync(n:Dictionary,dt:float)->void:
 var r:Dictionary=n.get("radio",{})
 if r.is_empty() or not r.get("started",false):
  _clear();return
 var hot:=not bool(r.done)
 if r.dog_id>=0:dog_and_actor_id=r.dog_id
 for row:Dictionary in r.actors:
  var id:=int(row.id)
  if not active_nodes.has(id) and hot and row.watch.index==0:active_nodes[id]=pool[id]
  if not active_nodes.has(id):continue
  _present(row,active_nodes[id],dt,id==dog_and_actor_id)
 if not hot:
  release_left+=dt
  # The raid can end earlier than the physical return route. Keep driving
  # the same actor until process ownership is returned to the room rig.
  var working:Dictionary=active_nodes.get(dog_and_actor_id,{})
  if release_left>1.8 and (working.is_empty() or working.cast.dog_mode==0):_clear()
 else:release_left=0.

func _clear()->void:
 for slot:Dictionary in active_nodes.values():
  var node:Node3D=slot.actor
  if is_instance_valid(node):node.hide()
 active_nodes.clear();dog_and_actor_id=-1

func _present(row:Dictionary,vis:Dictionary,dt:float,leads_dog:bool)->void:
 if Group.observer(row):_present_observer(row,vis,dt);return
 var a:Dictionary=row.watch
 var stage:=String(a.stage) if a.index==0 else "quiet"
 var id:=int(row.bag)
 var thief:Node3D=vis.actor
 var style:Cast=vis.cast
 var active:=stage in ["approach","carry","flee","escaped"]
 thief.rotation.x=0.;thief.rotation.z=0.;thief.visible=active
 if not active:
  vis.hide_pose=false;vis.audio_climb=false;vis.audio_airborne=false
  style.tick("quiet","",0.,dt,thief,yard,-1.,false,-1.,leads_dog)
  return
 var p:=clampf(float(a.progress),0.,1.)
 var pattern:Array=a.raids[0]
 var entry:Vector3=yard.visitor_entrance(pattern[3])
 var exit:Vector3=yard.visitor_exit(pattern[4])
 var facing:float=yard._sack_yaw(id)
 var grip:Vector3=yard.sack_spots[id]+Basis(Vector3.UP,facing)*style.ground_sack_grip_local()
 var sack:=grip-Basis(Vector3.UP,facing)*style.pickup_grasp_local()
 sack.y=yard.HEAP_FLOOR
 var align:float=yard.PICKUP_ALIGNMENT if id<3 else -yard.PICKUP_ALIGNMENT
 var approach_curve:=float(pattern[5])*.01
 var exit_curve:=float(pattern[6])*.01
 var phase:=Watch.pickup_phase(a) if stage=="carry" else {}
 var bone_phase:=p
 var carry:bool=phase.get("has_contact",false)
 var presented:=stage
 var place:=entry
 var route:Dictionary={}
 var reaction:=Watch.presence_motion(a)
 var cautious:=int(row.get("route",-1))>=0
 var mode:=String(row.get("mode","travel")) if stage=="approach" else "travel"
 var outgoing:=stage!="approach" or reaction=="retreat" or (cautious and mode=="retreat")
 match stage:
  "approach":
   route=yard.cautious_route_sample(row.route,id,p) if cautious else yard.visitor_route_sample(entry,sack,p,approach_curve,align)
   if Watch.visitor_style(a)=="rush" and p<.85:presented="jog"
  "carry":
   bone_phase=float(phase.carry_progress)
   route=yard.scenario_exit_sample(row.route,id,bone_phase) if cautious else {}
   if route.is_empty():route=yard.visitor_route_sample(exit,sack,1.-bone_phase,exit_curve,align)
   if phase.is_lifting:
    presented="pickup";bone_phase=float(phase.pickup_progress)
   if a.has("sprint_at"):presented="escaped"
  "flee":
   var old:=Watch.interrupted_phase(a)
   if old.get("leg")=="approach":
    route=yard.cautious_escape_sample(row.route,id,float(old.approach_progress),p) if cautious else yard.visitor_route_sample(entry,sack,float(old.approach_progress)*(1.-p),approach_curve,align)
   else:
    route=yard.scenario_exit_sample(row.route,id,lerpf(float(old.get("carry_progress",0.)),1.,p)) if cautious else {}
    if route.is_empty():route=yard.visitor_route_sample(exit,sack,(1.-float(old.get("carry_progress",0.)))*(1.-p),exit_curve,align)
   if a.last in ["salt_miss","dogs_miss"]:presented="escaped"
  "escaped":
   var ending:Dictionary=yard.scenario_exit_shape(row.route,id) if cautious else {}
   if ending.is_empty():place=yard.visitor_escape(exit,p)
   else:
    var last:Vector3=ending.points[-1];var direction:Vector3=last-ending.points[-2];direction.y=0.
    place=last+direction.normalized()*1.5*p
 var climb:=float(route.get("climb",-1.))
 if stage=="approach" and (mode=="look" or Group.hidden(row)):climb=-1.
 # Acoustic contact flags describe actual visible animation, not guessed
 # global threat status. Roof facade climb is not a metal fence.
 vis.audio_climb=climb>=0.
 vis.audio_fence=climb>=0. and (not route.has("rail") or Vector3(route.rail).y<2.2)
 vis.audio_airborne=float(route.get("jump",-1.))>=0.
 if not route.is_empty():place=route.position
 var delta:=place-thief.position
 thief.position=place
 if reaction=="retreat" or (stage=="approach" and cautious and mode=="retreat"):presented="jog"
 elif reaction=="wait":presented="quiet"
 elif stage=="approach" and cautious and Group.hidden(row):presented="hide"
 elif stage=="approach" and cautious and mode=="look":presented="quiet"
 if float(route.get("jump",-1.))>=0.:presented="jog"
 if climb>=0.:
  var travel:Vector3=Vector3(route.dir)*(-1. if outgoing and not route.get("outbound",false) else 1.) if route.has("dir") else Vector3(float(route.side)*(1. if outgoing else -1.),0.,0.)
  thief.rotation.y=atan2(-travel.x,-travel.z)
 elif presented=="pickup":
  thief.rotation.y=facing
 elif cautious and mode=="look":
  var shape:Dictionary=yard.cautious_shape(row.route,id)
  var look_at:Vector3=shape.source.get("look_target",Vector3(0.,1.4,-3.6))
  var aim:=look_at-place;aim.y=0.
  if row.get("look_pose","")=="bin":
   # Long axis of the seated body follows the long axis of the real bin.
   aim=Vector3.LEFT
  if aim.length_squared()>.001:
   var yaw:=atan2(-aim.x,-aim.z)
   thief.rotation.y=yaw if row.get("look_pose","")=="bin" else lerp_angle(thief.rotation.y,yaw,clampf(dt*8.,0.,1.))
 elif Vector2(delta.x,delta.z).length_squared()>.0001:
  var yaw:=atan2(-delta.x,-delta.z)
  thief.rotation.y=lerp_angle(thief.rotation.y,yaw,clampf(dt*17.,0.,1.))
 var label:=String(a.last)
 if label=="dogs" and a.get("dog_slow",false):label="dogs_slow"
 if presented=="hide":
  # The same frozen pose is retained without re-solving skeleton contacts
  # every frame. Leaving the checkpoint restores the original walk clip.
  if not vis.get("hide_pose",false):
   style.tick("approach",label,bone_phase,0.,thief,yard,-1.,false,-1.,leads_dog)
   if row.get("look_pose","")=="bin":style.pose_bin()
   else:style.pose_hide()
   vis.hide_pose=true
 else:
  vis.hide_pose=false
  style.tick(presented,label,bone_phase,dt,thief,yard,float(phase.get("pickup_elapsed",-1.)),carry,-1.,leads_dog)
  if float(route.get("jump",-1.))>=0.:style.pose_airborne(float(route.jump))
  elif bool(route.get("compact",false)):style.pose_compact()
  elif mode=="look":style.pose_stand(.16*sin(float(vis.get("render_now",0.))*.65+float(row.id)))
 if climb>=0.:
  var rail_x:float=(Vector3(route.rail)-place).dot(Vector3(route.dir))*(-1. if outgoing and not route.get("outbound",false) else 1.) if route.has("rail") else (yard.CLIMB_WALL_X*float(route.side)-place.x)*float(route.side)*(1. if outgoing else -1.)
  var rail_y:float=Vector3(route.rail).y-place.y if route.has("rail") else yard.CLIMB_TOP-place.y
  style.pose_fence_climb(climb if not outgoing or route.get("outbound",false) else 1.-climb,rail_x,rail_y,carry or stage=="flee" and a.last in ["salt_miss","dogs_miss"])
 elif stage=="flee" and a.last=="salt_hit":
  var age:=float(a.seconds)-float(a.started)
  if age<1.17:style.pose_salt_recovery(age)
 var bag:Node3D=yard.bags[id]
 if carry:
  vis.held_at=yard.to_local(style.held_sack_world_anchor())
  vis.has_contact=true;vis.drop_age=0.
  bag.hide()
 elif row.recorded or stage=="escaped" or (stage=="flee" and a.last in ["dogs_miss","salt_miss"]):
  bag.hide();vis.has_contact=false
 elif stage=="flee" and vis.has_contact:
  if vis.drop_age<=0.:vis.drop_from=vis.held_at
  vis.drop_age+=dt
  bag.position=Vector3(vis.drop_from).lerp(yard.sack_spots[id],smoothstep(0.,.75,float(vis.drop_age)))
  bag.show()
  if vis.drop_age>.75:vis.has_contact=false


func _present_observer(row:Dictionary,vis:Dictionary,dt:float)->void:
 var thief:Node3D=vis.actor;var style:Cast=vis.cast
 var active:bool=row.watch.index==0
 thief.visible=active;thief.rotation.x=0.;thief.rotation.z=0.
 vis.audio_climb=false;vis.audio_fence=false;vis.audio_airborne=false
 if not active:return
 var shape:Dictionary=yard.cautious_shape(row.route,-1)
 if shape.is_empty():thief.hide();return
 var mode:String=row.mode
 var sample:Dictionary=yard.cautious_route_sample(row.route,-1,float(row.watch.progress))
 if mode=="depart":
  var origin:float=row.get("exit_origin",1.)
  var exit:Dictionary=yard.scenario_exit_sample(row.route,-1,float(row.exit_progress)) if origin>.9999 else {}
  sample=exit if not exit.is_empty() else yard.cautious_escape_sample(row.route,-1,origin,float(row.exit_progress))
 var at:Vector3=sample.position;var delta:=at-thief.position;thief.position=at
 var climb:float=sample.get("climb",-1.);var jump:float=sample.get("jump",-1.)
 vis.audio_climb=climb>=0.;vis.audio_fence=climb>=0. and (not sample.has("rail") or Vector3(sample.rail).y<2.2);vis.audio_airborne=jump>=0.
 var look_pose:String=row.get("look_pose","look")
 # The route has physically reached the offsite endpoint. A watched distant
 # model is retained until occluded, but do not freeze a scramble pose or
 # animate running in place there. This is outside the playable yard.
 if mode=="depart" and float(row.exit_progress)>=1.:
  vis.audio_climb=false;vis.audio_fence=false;vis.audio_airborne=false
  style.tick("quiet","",0.,dt,thief,yard,-1.,false,-1.,false)
  style.pose_stand(0.);return
 if mode=="look":
  vis.audio_climb=false;vis.audio_fence=false;vis.audio_airborne=false
  var look_at:Vector3=shape.source.get("look_target",Vector3(0.,1.4,-3.4))
  if look_pose=="peek_upside_down":
   look_at=shape.source.get("look_target",Vector3(shape.source.get("peek_window",Vector3(0.,1.5,-4.8)))+Vector3(0.,0.,1.))
   thief.position=shape.source.get("peek_anchor",at)
  var aim:=look_at-thief.position;aim.y=0.
  if look_pose=="peek_upside_down":aim=-aim
  if aim.length_squared()>.001:thief.rotation.y=atan2(-aim.x,-aim.z) if look_pose=="peek_upside_down" else lerp_angle(thief.rotation.y,atan2(-aim.x,-aim.z),clampf(dt*7.,0.,1.))
  style.tick("approach","",0.,0.,thief,yard,-1.,false,-1.,false)
  if look_pose=="peek_upside_down":
   var fraction:=Group.peek_fraction(row,float(vis.get("render_now",row.look_started)))
   style.pose_peek(fraction)
   # Keep the actual roof-contact pivot fixed while angling the shoulders
   # outward past the fascia and tilting the face toward the clear pane.
   thief.basis=Basis(Vector3(0.,0.,1.),.10*fraction)*Basis(Vector3.UP,thief.rotation.y)*Basis(Vector3.RIGHT,-(PI-.30)*fraction)
  elif look_pose=="bin":style.pose_bin()
  elif look_pose=="hide":style.pose_hide()
  else:style.pose_stand(.16*sin(float(vis.get("render_now",0.))*.65+float(row.id)))
  return
 if climb>=0.:
  var dir:Vector3=sample.get("dir",Vector3.FORWARD)
  var outgoing:bool=mode=="depart" and not sample.get("outbound",false)
  if outgoing:dir=-dir
  thief.rotation.y=atan2(-dir.x,-dir.z)
  style.tick("approach","",0.,dt,thief,yard,-1.,false,-1.,false)
  var rail:Vector3=sample.get("rail",at+Vector3.UP)
  style.pose_fence_climb(1.-climb if outgoing else climb,(rail-at).dot(dir),rail.y-at.y,false)
 else:
  if Vector2(delta.x,delta.z).length_squared()>.0001:thief.rotation.y=lerp_angle(thief.rotation.y,atan2(-delta.x,-delta.z),clampf(dt*14.,0.,1.))
  style.tick("jog" if row.get("scared",false) and mode=="depart" else "approach","",0.,dt,thief,yard,-1.,false,-1.,false)
  if jump>=0.:style.pose_airborne(jump)
  elif bool(sample.get("compact",false)):style.pose_compact()
