extends RefCounted
## Rare fictional authored sequence. Existing game power/repair state and
## the ordinary appointment budget are the only authoritative effects.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const KEY:="coordinated_incident"
const SCOUT_ID:=Watch.MAX_VISITS+9
const VISITOR_ID:=Watch.MAX_VISITS+10
static func scout_id(n:Dictionary)->int:return Watch.actor_base(n)+9
static func visitor_id(n:Dictionary)->int:return Watch.actor_base(n)+10
const STAGE_TIMEOUT:=120.
const PANEL_PAUSE:=1.0

static func _actor(n:Dictionary,id:int)->Dictionary:
 for row:Dictionary in n.get(Group.KEY,{}).get("actors",[]):
  if row.id==id and row.watch.index==0:return row
 return {}

static func can_accept(n:Dictionary)->bool:
 var s:Dictionary=n.get(KEY,{})
 return (s.is_empty() or (s.get("phase","done") in ["done","averted"] and s.get("pending_events",[]).is_empty())) and _actor(n,scout_id(n)).is_empty() and _actor(n,visitor_id(n)).is_empty()

static func _begin(n:Dictionary,event:Dictionary,pending:Array)->void:
 var options:Dictionary=event.get("options",{})
 var now:float=n.seconds
 n[KEY]={"schema":1,"event_id":str(event.get("id","coordination")),"phase":"pending",
  "started":now,"due":float(event.get("at",now)),"last_eval":now,
  "hold":0.,"deadline":now+STAGE_TIMEOUT,"wave_count":clampi(int(options.get("wave_count",2)),2,4),
  "signal_window":clampf(float(options.get("signal_window",22.)),4.,24.),
  "flashlight_hold":clampf(float(options.get("flashlight_hold",2.)),.5,4.),
  "scout_route":-1,"saboteur_route":-1,"radio_sent":false,"wave_dispatched":false,
  "reserved_visits":[],"pending_events":pending}

static func _spawn(n:Dictionary,yard:Node3D,id:int,route:int,scene_role:String,visible:Callable)->bool:
 var g:Dictionary=n.get(Group.KEY,{})
 if g.is_empty() or route<0 or not yard.cautious_shape(route,-1).has("total"):return false
 # At most one supplemental observer, including the previous actor on its
 # way out. Ordinary visitors retain their shared five-body capacity.
 if g.actors.any(func(a):return Group.observer(a)):return false
 if scene_role=="coordinator" and not g.queue.is_empty():return false
 var legacy:=int(Watch.active(n))
 for row:Dictionary in n.get("radio",{}).get("actors",[]):
  if row.watch.index==0:legacy+=1
 if g.actors.size()>=maxi(0,Group.MAX_LIVE-legacy-1):return false
 var slots:Array[int]=[]
 for slot in Group.MAX_LIVE:slots.append(slot)
 for row:Dictionary in g.actors:slots.erase(int(row.slot))
 if slots.is_empty() or (visible.is_valid() and bool(visible.call(route,-1,false))):return false
 var watch:=Watch.create(posmod(hash([n.seed,id,"scripted-observer"]),1000000000))
 if Watch.duration(n)!=Watch.DURATION:watch.span=Watch.duration(n)
 var due:=clampi(floori(float(n.seconds)),Watch.OPEN_GRACE,int(Watch.duration(n))-38)
 watch.raids=[[due,15,10,0,1,0,0]];watch.seconds=float(due);watch.started=watch.seconds;watch.stage="approach"
 g.actors.append({"id":id,"slot":slots[0],"bag":-1,"radio":false,"route":route,"role":"observe_only",
  "coordinator":true,"scene_role":scene_role,"watch":watch,"recorded":false,"mode":"travel",
  "retreat_to":0.,"ready_at":-1.,"landings":0,"done_at":-1.,"exit_progress":0.,"exit_origin":1.,"look_seen":[]})
 return true

static func _retreat(row:Dictionary,scared:bool)->void:
 row.mode="depart";row.exit_origin=clampf(float(row.watch.progress),0.,1.);row.exit_progress=0.
 row.scared=scared

static func _finish(s:Dictionary,phase:String)->void:
 s.phase=phase;s.hold=0.

static func beam_contains(origin:Vector3,forward:Vector3,reach:float,angle:float,target:Vector3)->bool:
 var offset:=target-origin
 var distance:=offset.length()
 return distance>.05 and distance<=reach and forward.normalized().dot(offset/distance)>=cos(deg_to_rad(angle))

static func _lit(yard:Node3D,row:Dictionary,beam:SpotLight3D,enabled:bool)->bool:
 if not enabled or not is_instance_valid(beam) or not beam.visible or not beam.is_inside_tree():return false
 var place:Dictionary=yard.cautious_route_sample(row.route,-1,float(row.watch.progress))
 var target:Vector3=yard.to_global(Vector3(place.position)+Vector3.UP*.90)
 if not beam_contains(beam.global_position,-beam.global_basis.z,beam.spot_range,beam.spot_angle,target):return false
 var world:World3D=yard.get_world_3d()
 if world==null:return false
 var ray:=PhysicsRayQueryParameters3D.create(beam.global_position,target,1<<25)
 return world.direct_space_state.intersect_ray(ray).is_empty()

static func _close_dog(yard:Node3D,row:Dictionary,dog_position:Vector3)->bool:
 if not dog_position.is_finite():return false
 var sample:Dictionary=yard.cautious_route_sample(row.route,-1,float(row.watch.progress))
 if float(sample.get("climb",-1.))>=0. or float(sample.get("jump",-1.))>=0.:return false
 var local:Vector3=yard.to_local(dog_position)
 return local.distance_squared_to(sample.position)<1.45*1.45 and yard.visitor_near_unblocked(sample.position,local)

static func _reserve(n:Dictionary,s:Dictionary)->bool:
 if n.stage!="quiet" or (Watch.visit_count(n)-int(n.index))<int(s.wave_count):return false
 s.reserved_visits=[]
 for i in range(int(n.index),int(n.index)+int(s.wave_count)):s.reserved_visits.append(i)
 return true

static func _dispatch_wave(n:Dictionary,s:Dictionary)->void:
 if s.wave_dispatched:return
 var g:Dictionary=n[Group.KEY]
 # Reserved contiguous IDs are still the original paid-shift appointments.
 # Arrivals accrued while the scripted actor was walking are already queued.
 # Advance only the not-yet-due originals; no duplicate/larger raid count.
 for id:int in s.reserved_visits:
  if id>=int(n.index):
   if id!=int(n.index) or n.stage!="quiet":break
   g.queue.append({"id":id,"row":n.raids[id].duplicate(),"radio":false})
   n.index+=1
 var first:Array=[];var rest:Array=[]
 for entry:Dictionary in g.queue:
  if int(entry.id) in s.reserved_visits:
   entry.force_direct=true;first.append(entry)
  else:rest.append(entry)
 first.append_array(rest);g.queue=first
 s.wave_dispatched=true;s.phase="wave_wait"

static func step(n:Dictionary,yard:Node3D,beam:SpotLight3D,beam_enabled:bool,due_events:Array,
 radio_cue:Callable,blackout:Callable,visible:Callable=Callable(),dog_position:=Vector3.INF)->void:
 if not n.has(Group.KEY):return
 var now:float=n.seconds
 var s:Dictionary=n.get(KEY,{})
 if n.finished:
  if not s.is_empty():_finish(s,"done");s.pending_events=[]
  return
 var queued:Array=s.get("pending_events",[]).duplicate()
 queued.append_array(due_events)
 if (s.is_empty() or s.phase in ["done","averted"]) and _actor(n,scout_id(n)).is_empty() and _actor(n,visitor_id(n)).is_empty() and not queued.is_empty():
  var event:Dictionary=queued.pop_front()
  _begin(n,event,queued);s=n[KEY]
 elif not s.is_empty():s.pending_events=queued
 if s.is_empty():return
 var dt:=clampf(now-float(s.last_eval),0.,1.);s.last_eval=now
 match String(s.phase):
  "pending":
   if now>float(s.deadline) or Watch.visit_count(n)-int(n.index)<int(s.wave_count):
    _finish(s,"averted");return
   if s.scout_route<0:
    var roofs:Array[int]=yard.coordinator_route_ids()
    if roofs.is_empty():_finish(s,"averted");return
    s.scout_route=roofs[posmod(hash([n.seed,s.event_id]),roofs.size())]
   if _spawn(n,yard,scout_id(n),int(s.scout_route),"coordinator",visible):
    s.phase="scout";s.deadline=now+STAGE_TIMEOUT
  "scout":
   var scout:=_actor(n,scout_id(n))
   if scout.is_empty() or scout.mode=="depart":
    _finish(s,"averted");return
   if scout.mode=="look":
    s.phase="signal";s.deadline=now+float(s.signal_window);s.hold=0.
    # The ordinary authored actor holds the active lookout pose during the
    # challenge. Its existing departure route remains unchanged.
    scout.ready_at=float(scout.look_started)+float(s.signal_window)
    s.deadline=float(scout.ready_at)
    if not s.radio_sent:
     s.radio_sent=true
     if radio_cue.is_valid():radio_cue.call()
   elif now>float(s.deadline):
    _retreat(scout,false);_finish(s,"averted")
  "signal":
   var scout:=_actor(n,scout_id(n))
   if scout.is_empty() or scout.mode=="depart":
    _finish(s,"averted");return
   if _lit(yard,scout,beam,beam_enabled):
    s.hold+=dt
   else:s.hold=0.
   if float(s.hold)>=float(s.flashlight_hold):
    _retreat(scout,true);_finish(s,"averted");return
   if now>=float(s.deadline):
    _retreat(scout,false)
    if not _reserve(n,s):
     _finish(s,"averted");return
    s.phase="saboteur_pending";s.deadline=now+STAGE_TIMEOUT
  "saboteur_pending":
   if now>float(s.deadline):
    _finish(s,"averted");return
   s.saboteur_route=yard.INCIDENT_ROUTE_ID
   if _spawn(n,yard,visitor_id(n),int(s.saboteur_route),"saboteur",visible):
    s.phase="saboteur";s.deadline=now+STAGE_TIMEOUT
  "saboteur":
   var visitor:=_actor(n,visitor_id(n))
   if visitor.is_empty() or visitor.mode=="depart":
    _finish(s,"averted");return
   if _close_dog(yard,visitor,dog_position):
    _retreat(visitor,true);_finish(s,"averted");return
   if now>float(s.deadline):
    _retreat(visitor,false);_finish(s,"averted");return
   if visitor.mode=="look" and float(visitor.watch.progress)>=.999 and now-float(visitor.look_started)>=PANEL_PAUSE:
    # Only the fictional game controller changes state. The original memory
    # puzzle/repair remains the player's way to restore power.
    if blackout.is_valid():blackout.call()
    _retreat(visitor,false)
    _dispatch_wave(n,s)
  "wave_wait":
   var outstanding:=false
   for entry:Dictionary in n[Group.KEY].queue:
    if int(entry.id) in s.reserved_visits:outstanding=true;break
   if not outstanding:_finish(s,"done")
