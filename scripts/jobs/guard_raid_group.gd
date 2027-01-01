extends RefCounted
## Fictional independent visitor appointments. The global watch still owns
## the exact generated schedule and the bag ledger; this module owns only
## the bounded live cast, movement, and the wait/retry lifecycle.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Director=preload("res://scripts/nightshift/enemy_director.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const KEY:="thief_group"
const MAX_LIVE:=5
const CLOSE_M:=Watch.CLOSE_ENCOUNTER_M
const OBSERVER_REACTION_M:=4.0

static func attach(n:Dictionary)->void:
 if n.get("schema",1)!=2:return
 if not n.has(KEY):
  if n.has("campaign"):Director.ensure(n)
  n[KEY]={"schema":1,"last":float(n.seconds),"queue":[],"actors":[],"dog_id":-1,"dog_due":0.}
  # Existing in-flight saves have no catalog marker, and retain every
  # previous exact waypoint. New paid shifts select scenario catalog 2.
  if n.has("campaign"):
   var g:Dictionary=n[KEY];g.catalog=2;g.scout_index=0;g.scout_plan=[]
   # The standard shift has exactly one rooftop lookout role: the rare
   # coordinated incident owns it. Do not generate decorative ground
   # visitors or a second automatically scheduled scout here. Existing
   # saves retain their already stored plan and authored route indices.
   if Director.is_directed(n,"observer"):
    g.scout_plan.clear()
    for event:Dictionary in Director.events_of(n,"observer"):g.scout_plan.append(int(event.at))

static func observer(row:Dictionary)->bool:return row.get("role","steal")=="observe_only"
static func hidden(row:Dictionary)->bool:
 return (observer(row) or row.watch.stage=="approach") and (row.get("mode","travel")=="hide" or (row.get("mode","travel")=="look" and row.get("look_pose","look") in ["hide","bin"]))
static func active_thief(row:Dictionary)->bool:return not observer(row) and Watch.active(row.watch)

static func active(n:Dictionary)->bool:
 for row:Dictionary in n.get(KEY,{}).get("actors",[]):
  if active_thief(row):return true
 return false

static func has_carry(n:Dictionary)->bool:
 for row:Dictionary in n.get(KEY,{}).get("actors",[]):
  if not observer(row) and row.watch.stage=="carry" and Watch.pickup_phase(row.watch).get("has_contact",false):return true
 return false

static func _reserved(n:Dictionary)->Array[int]:
 var used:Array[int]=[]
 if Watch.active(n):used.append(int(n.get("current_bag",Watch.next_bag(n))))
 for row:Dictionary in n.get("radio",{}).get("actors",[]):
  if Watch.active(row.watch):used.append(int(row.bag))
 for row:Dictionary in n.get(KEY,{}).get("actors",[]):
  if not observer(row):used.append(int(row.bag))
 return used

static func available_bags(n:Dictionary)->Array[int]:
 var bags:Array[int]=Watch.spares(n)
 for id:int in _reserved(n):bags.erase(id)
 return bags

static func route_choice(n:Dictionary,id:int,route_count:int,eligible:Array[int]=[])->int:
 if route_count<=0:return -1
 # Ensure each ordinary shift still includes the classic direct visitor;
 # it prevents a permanent outdoor camp from disabling the entire roster.
 if id<Watch.actor_base(n) and id==posmod(hash([n.seed,"direct-anchor"]),maxi(1,Watch.visit_count(n))):return -1
 if posmod(hash([n.seed,"thief-route-v1",id]),100)>=68:return -1
 return eligible[posmod(hash([n.seed,"route-index",id]),eligible.size())] if not eligible.is_empty() else posmod(hash([n.seed,"route-index",id]),route_count)

static func _route_for(n:Dictionary,g:Dictionary,id:int,route_count:int,eligible:Array[int],force_direct:=false)->int:
 if force_direct:return -1
 var event:=Director.event_at_index(n,"thief",id) if id<Watch.actor_base(n) and Director.is_directed(n,"thief") else {}
 if not event.is_empty():
  if String(event.get("route_id",""))!="":return Director.route_index(String(event.route_id),"thief")
  var style:String=String(event.get("options",{}).get("style","auto"))
  if style=="direct":return -1
  if style=="cautious" and not eligible.is_empty():return eligible[posmod(hash([n.seed,id,"directed-cautious"]),eligible.size())]
 var route:=route_choice(n,id,route_count,eligible)
 if route>=0:
  for attempt in (eligible.size() if not eligible.is_empty() else route_count):
   if not g.actors.any(func(a):return a.route==route):break
   route=eligible[(eligible.find(route)+1)%eligible.size()] if not eligible.is_empty() else (route+1)%route_count
 return route

static func _spawn(n:Dictionary,g:Dictionary,entry:Dictionary,bag:int,slot:int,route:int)->void:
 var pattern:Array=entry.row.duplicate()
 # The old direct route remains an exact, first-class archetype. New cautious
 # paths use their own authored checkpoints and a readable walking pace.
 if route>=0:pattern[1]=maxi(14,int(pattern[1]))
 var watch:=Watch.create(posmod(hash([n.seed,entry.id,"visitor"]),1000000000))
 if Watch.duration(n)!=Watch.DURATION:watch.span=Watch.duration(n)
 watch.raids=[pattern];watch.seconds=float(pattern[0]);watch.started=watch.seconds;watch.stage="approach";watch.current_bag=0
 # A local mini-watch owns one abstract bag; the real global bag is owned by
 # this actor row, so simultaneous visits cannot charge the same bag twice.
 g.actors.append({"id":entry.id,"slot":slot,"bag":bag,"radio":entry.radio,"route":route,"watch":watch,
  "recorded":false,"mode":"travel","retreat_to":0.,"ready_at":-1.,"landings":0,"done_at":-1.})

static func _spawn_observer(n:Dictionary,g:Dictionary,slot:int,route:int,due:int)->void:
 var id:=Watch.actor_base(n)+5+int(g.scout_index)
 var watch:=Watch.create(posmod(hash([n.seed,id,"observer"]),1000000000))
 if Watch.duration(n)!=Watch.DURATION:watch.span=Watch.duration(n)
 watch.raids=[[due,15,10,0,1,0,0]];watch.seconds=float(due);watch.started=watch.seconds;watch.stage="approach"
 g.actors.append({"id":id,"slot":slot,"bag":-1,"radio":false,"route":route,"role":"observe_only","watch":watch,
  "recorded":false,"mode":"travel","retreat_to":0.,"ready_at":-1.,"landings":0,"done_at":-1.,"exit_progress":0.,"exit_origin":1.,"look_seen":[]})
 g.scout_index+=1

static func _begin_look(row:Dictionary,look:Dictionary,now:float)->void:
 if not row.has("look_seen"):row.look_seen=[]
 row.look_seen.append(int(look.index));row.mode="look";row.look_pose=String(look.pose)
 row.look_started=now;row.ready_at=now+float(look.seconds)

static func _next_look(row:Dictionary,shape:Dictionary,from:float,to:float)->Dictionary:
 for look:Dictionary in shape.get("looks",[]):
  if not int(look.index) in row.get("look_seen",[]) and float(look.p)>=from-.00001 and float(look.p)<=to+.00001:return look
 return {}

static func peek_fraction(row:Dictionary,now:float)->float:
 if row.get("mode","")!="look" or row.get("look_pose","")!="peek_upside_down":return 0.
 var started:=float(row.get("look_started",now));var end:=float(row.ready_at)
 return smoothstep(0.,.85,now-started)*smoothstep(0.,.85,end-now)

# Elevated scene jokes and the authored radio incident are deliberate actions,
# not ordinary idle checkpoints in the yard. All ground observers can react
# to the existing game noise event; remote rooftop and coordinator roles keep
# their original distinct mechanics.
static func _scenic(shape:Dictionary,place:Vector3)->bool:
 return place.y>2.6 or shape.source.id=="scripted_panel_visitor"

static func scareable_observer(row:Dictionary,yard:Node3D)->bool:
 if not observer(row) or row.watch.index!=0 or row.get("coordinator",false):return false
 var shape:Dictionary=yard.cautious_shape(row.route,-1)
 if shape.is_empty():return false
 return not String(shape.source.id).contains("roof")

static func _depart_observer(row:Dictionary,scared:=false)->void:
 if row.mode!="depart":
  row.mode="depart";row.exit_origin=float(row.watch.progress);row.exit_progress=0.
  row.ready_at=-1.
 if scared:row.scared=true

static func _look_allowed(row:Dictionary,shape:Dictionary,yard:Node3D,look:Dictionary,eye:Vector3)->bool:
 var sample:Dictionary=yard.cautious_route_sample(row.route,row.bag,float(look.p))
 if _scenic(shape,sample.position):return true
 return String(look.pose) in ["hide","bin"] and yard.visitor_covered(sample.position,eye)

static func _saved_look(row:Dictionary,shape:Dictionary)->Dictionary:
 # Older saves may be in an exposed look that has just been removed or
 # relabelled; never preserve the now-invalid stationary pose.
 for look:Dictionary in shape.get("looks",[]):
  if int(look.index) in row.get("look_seen",[]) and absf(float(look.p)-float(row.watch.progress))<.00005:return look
 return {}

static func _check_interval(now:float,dt:float)->bool:
 return int(floor(now*4.))!=int(floor((now-dt)*4.))

static func _observer_step(row:Dictionary,shape:Dictionary,yard:Node3D,now:float,dt:float,outdoors:bool,guard_pos:Vector3,visible:Callable=Callable(),eye:=Vector3.INF)->void:
 var w:Dictionary=row.watch
 if row.mode=="depart":
  var departure:Dictionary=yard.scenario_exit_shape(row.route,-1)
  var origin:float=row.get("exit_origin",1.)
  var meters:=float(departure.get("total",shape.total)) if origin>.9999 else float(shape.total)*origin
  var speed:=3.7 if row.get("scared",false) else 1.65
  if row.get("scared",false):
   var pose:Dictionary=yard.scenario_exit_sample(row.route,-1,float(row.exit_progress)) if origin>.9999 else yard.cautious_escape_sample(row.route,-1,origin,float(row.exit_progress))
   if float(pose.get("climb",-1.))>=0.:speed=1.6
  row.exit_progress=minf(1.,float(row.exit_progress)+dt*speed/maxf(1.,meters))
  if row.exit_progress>=1.:
   # Final waypoint is outside the site. The real model stays at that
   # distant boundary until the camera turns, never vanishes in the yard.
   if not visible.is_valid() or not bool(visible.call(int(row.route),-1,origin>.9999)):
    w.index=1;w.stage="quiet";row.done_at=now
  return
 var current:Dictionary=yard.cautious_route_sample(row.route,-1,float(w.progress))
 var reaction_m:=OBSERVER_REACTION_M if scareable_observer(row,yard) else CLOSE_M
 if outdoors and float(current.get("climb",-1.))<0. and float(current.get("jump",-1.))<0. and guard_pos.distance_squared_to(current.position)<reaction_m*reaction_m and yard.visitor_near_unblocked(current.position,guard_pos):
  _depart_observer(row,true);return
 if row.mode=="look":
  var current_look:=_saved_look(row,shape)
  var valid:=not current_look.is_empty()
  if valid and _check_interval(now,dt):valid=_look_allowed(row,shape,yard,current_look,eye)
  if valid and now<float(row.ready_at):return
  if not valid and outdoors:
   _depart_observer(row,true);return
  if w.progress>=.9999:
   row.mode="depart";row.exit_progress=0.;row.exit_origin=1.;return
  row.mode="travel";row.ready_at=-1.
 var p:float=w.progress
 var sample:Dictionary=yard.cautious_route_sample(row.route,-1,p)
 var speed:=1.5 if float(sample.get("climb",-1.))<0. else 1.3
 var next:=minf(1.,p+dt*speed/maxf(1.,float(shape.total)))
 var look:=_next_look(row,shape,p,next)
 while not look.is_empty():
  if _look_allowed(row,shape,yard,look,eye):
   next=float(look.p);_begin_look(row,look,now);break
  if not row.has("look_seen"):row.look_seen=[]
  row.look_seen.append(int(look.index))
  look=_next_look(row,shape,p,next)
 _set_progress(row,minf(next,.99999))
 if next>=1. and row.mode!="look":row.mode="depart";row.exit_progress=0.;row.exit_origin=1.

static func _set_progress(row:Dictionary,p:float)->void:
 var watch:Dictionary=row.watch
 watch.progress=clampf(p,0.,1.)
 # This is a local approach animation timeline, never the shift clock. It
 # can run backward during a genuine retreat and is persisted exactly.
 watch.seconds=float(watch.started)+float(watch.progress)*Watch.phase_seconds(watch,"approach")

static func _prior_hide(shape:Dictionary,p:float,allow_same:=false)->float:
 # A one-way roof jump cannot reverse. No parking on its exposed landing.
 var post_jump:=p>=float(shape.get("min_retreat",2.))
 var minimum:=float(shape.get("min_retreat",2.)) if post_jump else 0.
 var result:=-1. if post_jump else 0.
 for h:float in shape.hides:
  if h<p-.0001 or (allow_same and h<=p+.0001):
   if h>=minimum:result=h
  else:break
 return result

static func _next_hide(shape:Dictionary,p:float)->float:
 for h:float in shape.hides:
  if h>=p-.0001:return h
 return -1.

static func _begin_retreat(row:Dictionary,shape:Dictionary,now:float)->void:
 if row.mode=="retreat" or row.watch.stage!="approach":return
 var p:float=row.watch.progress
 var target:=_prior_hide(shape,p)
 if target<0.:
  # The special roof leap has a separate, forward-only scene departure.
  # Do not freeze at the landing or play its jump backwards.
  row.mode="travel";Watch._explicit_retreat(row.watch);return
 if p<=target+.0001:
  row.mode="hide";row.ready_at=now+1.4
  return
 row.mode="retreat";row.retreat_to=target;row.ready_at=-1.

static func _journey(row:Dictionary,shape:Dictionary,yard:Node3D,now:float,dt:float,outdoors:bool,guard_pos:Vector3,obstacles:Array,eye:=Vector3.INF)->Array:
 var watch:Dictionary=row.watch
 var p:float=watch.progress
 var sample:Dictionary=yard.cautious_route_sample(row.route,row.bag,p)
 var grounded:bool=float(sample.get("climb",-1.))<0. and float(sample.get("jump",-1.))<0.
 if outdoors and row.mode!="retreat" and guard_pos.is_finite():
  # A crouched hide at a low climb endpoint is a ground pose in the cast.
  # Hidden visitors react only to proximity, exposed walking uses sight.
  if hidden(row):
   if (grounded or float(sample.position.y)<.35) and yard.visitor_close(sample.position,guard_pos):_begin_retreat(row,shape,now)
  elif grounded and not _scenic(shape,sample.position) and yard.visitor_sees_guard(sample.position,guard_pos):_begin_retreat(row,shape,now)
 if watch.stage!="approach":return []
 var budget:=dt/maxf(1.,Watch.phase_seconds(watch,"approach"))
 if float(sample.get("jump",-1.))>=0.:budget*=3.1
 if row.mode=="retreat":
  var retreat_budget:=dt*(1.55 if not grounded else 3.8)/maxf(1.,float(shape.total))
  p=move_toward(p,float(row.retreat_to),retreat_budget)
  if p<=float(row.retreat_to)+.0001:
   var point:Dictionary=yard.cautious_route_sample(row.route,row.bag,p)
   if p<.0001 or yard.visitor_covered(point.position,eye):
    row.mode="hide";row.ready_at=now+1.4+.25*float(posmod(hash([row.id,"retreat-wait"]),4))
   else:
    # The avatar moved around the obstacle. Keep withdrawing to the next
    # authored point rather than stand exposed at a stale checkpoint.
    _set_progress(row,p);row.mode="travel";_begin_retreat(row,shape,now)
    if watch.stage!="approach":return []
 elif row.mode=="look":
  var current_look:=_saved_look(row,shape)
  var valid:=not current_look.is_empty()
  if valid and _check_interval(now,dt):valid=_look_allowed(row,shape,yard,current_look,eye)
  if not valid or now>=float(row.ready_at):
   if not valid and outdoors:_begin_retreat(row,shape,now)
   else:
    row.mode="hide" if outdoors and valid and row.get("look_pose","")=="hide" else "travel";row.ready_at=-1.
  if watch.stage!="approach":return []
 elif row.mode=="hide":
  if p>.0001 and _check_interval(now,dt) and not yard.visitor_covered(sample.position,eye):
   if outdoors:_begin_retreat(row,shape,now)
   else:row.mode="travel";row.ready_at=-1.
  elif outdoors:row.ready_at=-1.
  else:
   if float(row.ready_at)<0.:row.ready_at=now+.55+.13*float(posmod(hash([row.id,"leave-wait"]),6))
   if now>=float(row.ready_at):row.mode="travel";row.ready_at=-1.
 elif outdoors and grounded:
  var next:=_next_hide(shape,p)
  if next<0.:
   # No visible encounter and no remaining authored hide. Continue walking,
   # never withdraw solely from the global outdoors flag.
   p=minf(1.,p+budget)
  else:
   p=minf(next,p+budget)
   if p>=next-.0001:
    var point:Dictionary=yard.cautious_route_sample(row.route,row.bag,p)
    if yard.visitor_covered(point.position,eye):row.mode="hide";row.ready_at=-1.
    else:
     # Passing through a rejected marker is ordinary continuous travel.
     p=minf(1.,next+.00021)
 else:p=minf(1.,p+budget)
 if watch.stage!="approach":return []
 var old:float=watch.progress
 if p>old and row.mode in ["travel","hide"]:
  var look:=_next_look(row,shape,old,p)
  while not look.is_empty():
   if _look_allowed(row,shape,yard,look,eye):
    p=float(look.p);_begin_look(row,look,now);break
   if not row.has("look_seen"):row.look_seen=[]
   row.look_seen.append(int(look.index));look=_next_look(row,shape,old,p)
 # Keep the older slot's right of way. A younger actor blocked at an open
 # aisle should withdraw instead of waiting indefinitely in the open.
 if p>old and not obstacles.is_empty():
  var next_sample:Dictionary=yard.cautious_route_sample(row.route,row.bag,p)
  for other:Vector3 in obstacles:
   if other.distance_squared_to(next_sample.position)<.58*.58 and other.distance_squared_to(sample.position)>.35*.35:
    p=old
    if row.mode=="look":
     row.look_seen.pop_back();row.mode="travel";row.ready_at=-1.
    elif row.mode=="hide" and _next_hide(shape,old)>old+.0001:row.mode="travel"
    if not yard.visitor_covered(sample.position,eye):_begin_retreat(row,shape,now)
    break
 if watch.stage!="approach":return []
 _set_progress(row,p)
 var signals:=[]
 for q:float in shape.get("jump_ends",[]):
  if old<q and p>=q:
   row.landings+=1;signals.append("landing")
 if p>=1.:
  row.mode="travel";Watch._enter(watch,"carry")
 return signals

static func react(n:Dictionary,row:Dictionary,hit:bool,yard:Node3D)->bool:
 if scareable_observer(row,yard):
  _depart_observer(row,true);return true # no sack, no money/ledger interception
 if not active_thief(row):return false
 if not hit and row.route>=0 and row.watch.stage=="approach":
  var shape:Dictionary=yard.cautious_shape(row.route,row.bag)
  var sample:Dictionary=yard.cautious_route_sample(row.route,row.bag,float(row.watch.progress))
  if float(sample.get("jump",-1.))>=0. or float(sample.get("climb",-1.))>=0.:row.pending_scare=true
  else:_begin_retreat(row,shape,float(n.seconds))
  return true
 if not Watch.free_shot(row.watch,hit):return false
 if row.watch.stage=="flee":row.mode="travel";row.ready_at=-1.;row.erase("pending_scare")
 if hit:Ledger.note_interception(n,"rifle")
 return true

static func dog_eligible(n:Dictionary)->bool:
 if n.dogs>0.:return false
 for row:Dictionary in n.get(KEY,{}).get("actors",[]):
  if active_thief(row) and (not row.radio or not n.radio.get("dog_used",false)):return true
 return false
static func send_dog(n:Dictionary,stock:Dictionary,automatic:bool,miss:=false)->int:
 if not dog_eligible(n) or (not automatic and not n.outside):return 0
 var satiety:=float(stock.satiety)
 if Supply.dog_mode(satiety)=="refuse":return 0
 var g:Dictionary=n[KEY]
 var targets:Array[Dictionary]=[]
 for row:Dictionary in g.actors:
  if active_thief(row) and (not row.radio or not n.radio.get("dog_used",false)) and (not miss or Watch.pickup_phase(row.watch).get("has_contact",false)):targets.append(row)
 targets.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
  if a.watch.stage!=b.watch.stage:return a.watch.stage=="carry"
  return float(a.watch.progress)>float(b.watch.progress))
 if targets.is_empty():return 0
 var count:=0
 var multi:bool=targets[0].radio
 var limit:=3 if satiety>=80. else 2
 for row:Dictionary in targets:
  if count>=limit or (count>0 and (not multi or not row.radio)):break
  if not Watch.intercept(row.watch,"dogs",true,Supply.dog_cooldown(satiety),miss and count==0):continue
  if row.watch.stage=="flee":row.mode="travel";row.ready_at=-1.;row.erase("pending_scare")
  if not (miss and count==0):Ledger.note_interception(n,"dog")
  if count==0:g.dog_id=row.id
  if row.radio:n.radio.dog_used=true
  row.watch.dog_slow=satiety<50.
  count+=1
 if count>0:
  g.dog_due=0.;n.dogs=Supply.dog_cooldown(satiety)
  stock.satiety=maxf(0.,satiety-Supply.CHASE_COST-2.*float(count-1))
 return count

static func dog_step(n:Dictionary,stock:Dictionary)->int:
 if not dog_eligible(n):return 0
 var g:Dictionary=n[KEY]
 if Supply.dog_mode(stock.satiety)=="auto":return send_dog(n,stock,true)
 if g.dog_due<=0. or n.seconds<g.dog_due:return 0
 return send_dog(n,stock,true,posmod(hash([n.seed,g.dog_due,"slow-group-dog"]),2)==0)

static func step(n:Dictionary,yard:Node3D,outdoors:bool,guard_pos:Vector3,released:Callable=Callable(),visible:Callable=Callable(),eye:=Vector3.INF)->Array:
 var cues:=[]
 if not n.has(KEY):return cues
 var g:Dictionary=n[KEY]
 var now:float=n.seconds
 var dt:=maxf(0.,now-float(g.last));g.last=now
 if n.finished:
  g.queue.clear();g.actors.clear();g.dog_id=-1;g.dog_due=0.
  if n.get("radio",{}).get("group_managed",false):n.radio.done=true
  return cues
 if g.get("catalog",1)!=2 and g.actors.is_empty() and g.queue.is_empty() and not n.get("radio",{}).get("group_managed",false):g.dog_due=0.;return cues
 # Retired rows stay in their slots until the real dog return animation no
 # longer owns them. Hidden waiting visitors remain live and visible.
 for i in range(g.actors.size()-1,-1,-1):
  var row:Dictionary=g.actors[i]
  if row.watch.index!=0:
   if not released.is_valid() or bool(released.call(int(row.id))):
    if g.dog_id==row.id:g.dog_id=-1
    g.actors.remove_at(i)
   continue
  var w:Dictionary=row.watch
  if observer(row):
   var scout_shape:Dictionary=yard.cautious_shape(row.route,-1)
   if not scout_shape.is_empty():_observer_step(row,scout_shape,yard,now,dt,outdoors,guard_pos,visible,eye)
   continue
  if (Watch.sack_mask(n)&(1<<int(row.bag)))!=0 and not row.recorded and Watch.active(w):
   # Another genuine incident already destroyed this specific sack. Withdraw
   # on the same path without a duplicate loss or a phantom pickup.
   Watch._explicit_retreat(w)
  var signals:Array=[]
  if dt>0.:
   var was_cautious:bool=row.route>=0 and w.stage=="approach"
   if was_cautious:
    var shape:Dictionary=yard.cautious_shape(row.route,row.bag)
    if shape.is_empty():row.route=-1
    else:
     var sample:Dictionary=yard.cautious_route_sample(row.route,row.bag,float(w.progress))
     if row.get("pending_scare",false) and float(sample.get("jump",-1.))<0. and float(sample.get("climb",-1.))<0.:
      row.erase("pending_scare");_begin_retreat(row,shape,now)
     var obstacles:Array=[]
     for other:Dictionary in g.actors:
      if other.slot>=row.slot or other.watch.index!=0 or other.route<0 or other.watch.stage!="approach" or observer(other):continue
      obstacles.append(yard.cautious_route_sample(other.route,other.bag,float(other.watch.progress)).position)
     signals=_journey(row,shape,yard,now,dt,outdoors,guard_pos,obstacles,eye)
   if not was_cautious or row.route<0:
    # If cautious movement reaches the sack, the lift starts next frame.
    w.front_guard=outdoors
    var exposure:int=yard.direct_contact(w,row.bag,guard_pos if outdoors else Vector3.INF) if row.route<0 else -1
    signals.append_array(Watch.tick(w,dt,exposure))
  if "loss" in signals and not row.recorded:
   row.recorded=true
   if Watch.register_loss(n,int(row.bag)):
    if row.radio:n.radio.lost+=1
    cues.append("loss")
  if "warning" in signals:cues.append({"kind":"warning","actor":row.id})
  if "landing" in signals:cues.append({"kind":"landing","actor":row.id})
  if w.index!=0:row.done_at=now
 if n.lost>=Watch.LOT:g.queue.clear()
 var slots:Array[int]=[]
 for id in MAX_LIVE:slots.append(id)
 for row:Dictionary in g.actors:slots.erase(int(row.slot))
 var legacy:=int(Watch.active(n))
 for row:Dictionary in n.get("radio",{}).get("actors",[]):
  if row.watch.index==0:legacy+=1
 var free:=available_bags(n)
 var capacity:=maxi(0,MAX_LIVE-legacy)
 var route_count:int=mini(25,yard.cautious_route_count())
 var eligible:Array[int]=[]
 if int(g.get("catalog",1))==2:eligible.assign(yard.scenario_ids("steal"))
 while not g.queue.is_empty() and not free.is_empty() and not slots.is_empty() and g.actors.size()<capacity:
  var cautious_count:=0
  for a:Dictionary in g.actors:
   if a.route>=0:cautious_count+=1
  var chosen:=-1
  var incident:Dictionary=n.get("coordinated_incident",{})
  var phase:String=String(incident.get("phase",""))
  var reserved:Array=incident.get("reserved_visits",[])
  var ascending:Array[int]=[]
  var reserved_queue:Array[int]=[]
  for i in g.queue.size():
   if int(g.queue[i].id) in reserved:reserved_queue.append(i)
   else:ascending.append(i)
  # A pending fictional sequence holds just its original appointments; once
  # released, prefer them together. No new raid identities are manufactured.
  if phase=="wave_wait" and not reserved_queue.is_empty():
   var want:=mini(reserved_queue.size(),Watch.spares(n).size())
   if mini(free.size(),mini(slots.size(),capacity-g.actors.size()))<want:break
   ascending=reserved_queue+ascending
  elif phase not in ["saboteur_pending","saboteur"]:
   ascending.clear()
   for i in g.queue.size():ascending.append(i)
  for i in ascending:
   # Keep one slot available for ordinary routes. A long outdoor camp may
   # hold four cautious visitors at cover, never the entire cast indefinitely.
   var row:Dictionary=g.queue[i]
   var candidate:=_route_for(n,g,int(row.id),route_count,eligible,bool(row.get("force_direct",false)))
   if candidate<0 or cautious_count<MAX_LIVE-1:
    if candidate>=25 and visible.is_valid() and bool(visible.call(candidate,int(free[0]),false)):continue
    chosen=i;break
  if chosen<0:break
  var queued:Dictionary=g.queue.pop_at(chosen)
  _spawn(n,g,queued,free.pop_front(),slots.pop_front(),_route_for(n,g,int(queued.id),route_count,eligible,bool(queued.get("force_direct",false))))
 # Supplemental observer never replaces a real planned theft or occupies
 # the last available slot. One at a time; deferred until actual capacity.
 var plan:Array=g.get("scout_plan",[])
 var scouts:Array[int]=[]
 if int(g.get("catalog",1))==2:scouts.assign(yard.scenario_ids("observe_only"))
 if not scouts.is_empty() and int(g.scout_index)<plan.size() and now>=float(plan[g.scout_index]) and g.queue.is_empty() and g.actors.size()<capacity-1 and not slots.is_empty() and not g.actors.any(func(a):return observer(a)):
  var pick:int=scouts[posmod(hash([n.seed,g.scout_index,"scout-route"]),scouts.size())]
  var event:=Director.event_at_index(n,"observer",int(g.scout_index))
  if not event.is_empty() and not String(event.get("route_id","")).is_empty():pick=Director.route_index(String(event.route_id),"observer")
  if not visible.is_valid() or not bool(visible.call(pick,-1,false)):_spawn_observer(n,g,slots.pop_front(),pick,int(plan[g.scout_index]))
 var radio:Dictionary=n.get("radio",{})
 if radio.get("group_managed",false) and radio.started and not radio.done:
  var pending:bool=g.queue.any(func(e):return e.radio) or g.actors.any(func(a):return a.radio and a.watch.index==0)
  if not pending:radio.done=true
 if not active(n):g.dog_due=0.
 return cues
