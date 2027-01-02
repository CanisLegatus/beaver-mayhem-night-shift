extends RefCounted
const ShiftPolicy=preload("res://scripts/jobs/guard_shift_policy.gd")
## Pure, deterministic per-watch event director. Game-specific spawning lives in
## the existing guard actors; this class only owns a versioned schedule.
const Profiles=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const Routes=preload("res://scripts/jobs/guard_thief_routes.gd")
const KEY:="enemy_director"
const VERSION:=1
const KINDS:=["thief","raccoons","observer","coordinator"]
const LIMITS:={"thief":24,"raccoons":1,"observer":4,"coordinator":1}
const SPACING:={"thief":38,"raccoons":1,"observer":35,"coordinator":1}
const FIRST:=32
const END_MARGIN:=38
static var _route_cache:Dictionary={}

static func _number(x:Variant)->bool:
 return (x is int or x is float) and is_finite(float(x))

static func route_index(route_id:String,kind:String)->int:
 if route_id.is_empty():return -1
 if kind not in ["thief","observer"]:return -2
 if _route_cache.is_empty():
  _route_cache={"thief":{},"observer":{}}
  var old:Array=Routes.routes()
  for i in old.size():_route_cache.thief[old[i].id]=i
  var next:Array=Routes.scenario_routes()
  for i in next.size():
   var category:="observer" if next[i].get("role","steal")=="observe_only" else "thief"
   _route_cache[category][next[i].id]=old.size()+i
 return int(_route_cache[kind].get(route_id,-2))

static func profile_for_day(day:int)->Dictionary:return Profiles.for_day(day)

static func _options_ok(kind:String,opts:Variant)->bool:
 if not opts is Dictionary:return false
 if kind=="thief" and opts.get("style","auto") not in ["auto","direct","cautious"]:return false
 if kind=="raccoons":
  var lo:Variant=opts.get("animals_min",2);var hi:Variant=opts.get("animals_max",8)
  if not lo is int or not hi is int or lo<2 or hi>25 or lo>hi:return false
 if kind=="coordinator":
  var count:Variant=opts.get("wave_count",2)
  if not count is int or count<2 or count>4:return false
  var signal_duration:Variant=opts.get("signal_window",22.);var hold:Variant=opts.get("flashlight_hold",2.)
  if not _number(signal_duration) or not _number(hold) or float(signal_duration)<4. or float(signal_duration)>24. or float(hold)<.5 or float(hold)>4. or float(hold)>=float(signal_duration):return false
  if opts.has("reserved_visits"):
   if not opts.reserved_visits is Array or opts.reserved_visits.size()!=count:return false
   var previous:=-1
   for id:Variant in opts.reserved_visits:
    if not id is int or id<=previous or id>=ShiftPolicy.MAX_MINUTES:return false
    previous=id
 return true

static func _event_ok(e:Variant,span:float)->bool:
 if not e is Dictionary:return false
 if not e.get("id") is String or e.id.is_empty() or e.id.length()>96:return false
 if e.get("kind") not in KINDS or not e.get("at") is int or e.at<FIRST or e.at>int(span)-END_MARGIN:return false
 if not e.get("count") is int or (e.kind=="raccoons" and (e.count<2 or e.count>25)) or (e.kind!="raccoons" and e.count!=1):return false
 if not e.get("route_id","") is String or route_index(String(e.get("route_id","")),String(e.kind))< -1:return false
 if not _options_ok(String(e.kind),e.get("options",{})):return false
 return true

static func validate_profile(raw:Variant,span:float=ShiftPolicy.CURRENT)->Array[String]:
 var errors:Array[String]=[]
 if not _number(span) or span<60. or span>86400.:errors.append("invalid shift span")
 if not raw is Dictionary or not raw.get("id") is String or not raw.get("policies") is Dictionary or not raw.get("timeline") is Array:
  errors.append("profile requires id, policies, timeline");return errors
 for kind:String in KINDS:
  var p:Variant=raw.policies.get(kind)
  if not p is Dictionary or p.get("mode") not in ["legacy","directed"] or not p.get("enabled") is bool:
   errors.append(kind+": invalid mode or enabled");continue
  if not _number(p.get("chance")) or float(p.chance)<0. or float(p.chance)>1.:
   errors.append(kind+": chance must be in [0,1]");continue
  if not p.get("min_count") is int or not p.get("max_count") is int or p.min_count<0 or p.min_count>p.max_count or p.max_count>LIMITS[kind]:
   errors.append(kind+": count outside supported limit");continue
  if not p.get("earliest") is int or not p.get("latest") is int or p.earliest<FIRST or p.latest<p.earliest:
   errors.append(kind+": invalid time window");continue
  if not _options_ok(kind,p.get("options",{})):errors.append(kind+": invalid options")
  if not p.get("route_id","") is String or route_index(String(p.get("route_id","")),kind)< -1:errors.append(kind+": wrong route role or unknown ID")
 var used:Dictionary={};var grouped:Dictionary={}
 for kind:String in KINDS:grouped[kind]=[]
 for e:Variant in raw.timeline:
  if not _event_ok(e,span):errors.append("invalid guaranteed event");continue
  if used.has(e.id):errors.append("duplicate event ID: "+e.id);continue
  used[e.id]=true
  var p:Variant=raw.policies.get(e.kind,{})
  if not p is Dictionary or not p.get("enabled",false) or p.get("mode")!="directed":
   errors.append(e.id+": timeline requires enabled directed kind");continue
  grouped[e.kind].append(e.at)
 for kind:String in KINDS:
  var times:Array=grouped[kind];times.sort()
  if times.size()>LIMITS[kind]:errors.append(kind+": too many guaranteed events")
  for i in range(1,times.size()):
   if int(times[i])-int(times[i-1])<int(SPACING[kind]):errors.append(kind+": guaranteed events too close")
 return errors

static func _event(id:String,kind:String,at:int,count:int,route_id:String,guaranteed:bool,opts:Dictionary)->Dictionary:
 return {"id":id,"kind":kind,"at":at,"count":count,"route_id":route_id,"guaranteed":guaranteed,
  "budget":"existing" if kind in ["thief","coordinator"] else "extra","options":opts.duplicate(true)}

static func _can_place(events:Array,kind:String,at:int)->bool:
 for e:Dictionary in events:
  if e.kind==kind and absi(int(e.at)-at)<int(SPACING[kind]):return false
 return true

static func _reserve(e:Dictionary,raids:Array,slots:int)->bool:
 var wave:int=int(e.options.get("wave_count",2))
 if slots<wave:return false
 if raids.is_empty():return true # build-only callers may have no actual rows yet
 var indices:Array[int]=[]
 # Keep ample fictional scene time after radio signal / visual animation.
 # These are encounter appointment IDs, not newly created thieves.
 for i in raids.size():
  var row:Variant=raids[i]
  if row is Array and not row.is_empty() and int(row[0])>int(e.at)+60:indices.append(i)
  if indices.size()==wave:break
 if indices.size()<wave:return false
 e.options.reserved_visits=indices
 return true

# Guaranteed encounters use the ordinary headcount. If the random shift
# placed all visits too early, move only the final necessary appointments
# into the legal late window before freezing the plan. Random coordinators
# never modify the schedule; explicit thief timelines are never rewritten.
static func _fit_guaranteed_wave(profile:Dictionary,raids:Array,span:float)->Array:
 if profile.get("policies",{}).get("thief",{}).get("mode")!="legacy":return raids
 var result:=raids
 for event:Dictionary in profile.get("timeline",[]):
  if event.kind!="coordinator":continue
  var wave:=int(event.get("options",{}).get("wave_count",profile.policies.coordinator.get("options",{}).get("wave_count",2)))
  var probe:=_event(event.id,event.kind,event.at,1,"",true,{"wave_count":wave})
  if _reserve(probe,result,result.size()):continue
  # The minimum gap is the original raid scheduler's 38-second spacing.
  # An author placing an incident too late for its wave gets a config error.
  var last:=int(span)-END_MARGIN
  if result.size()<wave or last-SPACING.thief*(wave-1)<=int(event.at)+60:continue
  result=result.duplicate(true)
  for i in range(wave):
   var index:=result.size()-wave+i
   result[index][0]=last-SPACING.thief*(wave-1-i)
 return result

static func _build_streams(result:Dictionary)->void:
 var streams:Dictionary={};var cursor:Dictionary={}
 for kind:String in KINDS:streams[kind]=[];cursor[kind]=0
 for i in result.events.size():
  var event:Dictionary=result.events[i]
  streams[event.kind].append(i)
 result.streams=streams;result.cursor=cursor;result.fired=[]

static func build(day:int,seed_value:int,shift_seconds:float=ShiftPolicy.CURRENT,thief_slots:int=0,override:Dictionary={},raid_rows:Array=[])->Dictionary:
 var prof:=Profiles.for_day(day,shift_seconds) if override.is_empty() else override.duplicate(true)
 var result:Dictionary={"version":VERSION,"day":day,"seed":seed_value,"span":shift_seconds,"profile":str(prof.get("id","invalid")),
  "events":[],"modes":{},"errors":validate_profile(prof,shift_seconds)}
 for kind:String in KINDS:result.modes[kind]="legacy"
 if not result.errors.is_empty():_build_streams(result);return result
 var events:Array=[]
 for kind:String in KINDS:
  var p:Dictionary=prof.policies[kind]
  result.modes[kind]=String(p.mode) if p.enabled else "disabled"
 # Authored timeline wins over probability rolls, including authored zero odds.
 for e:Dictionary in prof.timeline:
  var p:Dictionary=prof.policies[e.kind]
  var opts:Dictionary=p.get("options",{}).duplicate(true)
  opts.merge(e.get("options",{}),true)
  events.append(_event(e.id,e.kind,e.at,e.count,e.get("route_id",""),true,opts))
 for kind:String in KINDS:
  var p:Dictionary=prof.policies[kind]
  if not p.enabled or p.mode!="directed":continue
  var rng:=RandomNumberGenerator.new()
  rng.seed=hash(["nightshift/enemy-director/v1",seed_value,day,kind])
  if rng.randf()>=float(p.chance):continue
  var existing:=0
  for e:Dictionary in events:existing+=int(e.kind==kind)
  var requested:=mini(int(LIMITS[kind])-existing,rng.randi_range(p.min_count,p.max_count))
  var lo:=maxi(FIRST,int(p.earliest));var hi:=mini(int(shift_seconds)-END_MARGIN,int(p.latest))
  if hi<lo:continue
  for slot in requested:
   var candidate_times:Array[int]=[]
   for at in range(lo,hi+1):
    if not _can_place(events,kind,at):continue
    if kind=="coordinator":
     var future:=0
     if result.modes.thief!="legacy":
      for earlier:Dictionary in events:
       if earlier.kind=="thief" and earlier.at>at+60:future+=1
     elif raid_rows.is_empty():future=thief_slots
     else:
      for row:Variant in raid_rows:
       if row is Array and not row.is_empty() and int(row[0])>at+60:future+=1
     if future<int(p.get("options",{}).get("wave_count",2)):continue
    candidate_times.append(at)
   if candidate_times.is_empty():break
   var at:int=candidate_times[rng.randi_range(0,candidate_times.size()-1)]
   var opts:Dictionary=p.get("options",{}).duplicate(true)
   var count:=rng.randi_range(int(opts.get("animals_min",2)),int(opts.get("animals_max",8))) if kind=="raccoons" else 1
   events.append(_event("roll:%s:%d"%[kind,slot],kind,at,count,p.get("route_id",""),false,opts))
 events.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.id<b.id if a.at==b.at else a.at<b.at)
 # A directed thief profile has its own forecast; classic keeps the actual
 # original array verbatim. Coordination reserves future appointments only.
 var forecast:Array=raid_rows
 if result.modes.thief!="legacy":
  forecast=[]
  for e:Dictionary in events:
   if e.kind=="thief":forecast.append([e.at])
  thief_slots=forecast.size()
 for i in range(events.size()-1,-1,-1):
  var e:Dictionary=events[i]
  if e.kind=="coordinator" and not _reserve(e,forecast,thief_slots):
   if e.guaranteed:result.errors.append(e.id+": insufficient future thief appointments for guaranteed coordinated wave")
   events.remove_at(i)
 result.events=events
 _build_streams(result)
 return result

static func valid(plan:Variant)->bool:
 if not plan is Dictionary or plan.get("version")!=VERSION or not plan.get("day") is int or not plan.get("seed") is int:return false
 if not _number(plan.get("span")) or not plan.get("profile") is String or not plan.get("errors") is Array:return false
 if not plan.get("events") is Array or plan.events.size()>30 or not plan.get("streams") is Dictionary or not plan.get("cursor") is Dictionary or not plan.get("modes") is Dictionary or not plan.get("fired") is Array:return false
 var ids:Dictionary={};var rebuilt:Dictionary={};var previous:=0
 for kind:String in KINDS:
  rebuilt[kind]=[]
  if plan.modes.get(kind) not in ["legacy","directed","disabled"]:return false
 for i in plan.events.size():
  var e:Variant=plan.events[i]
  if not _event_ok(e,float(plan.span)) or not e.get("guaranteed") is bool or e.get("budget") not in ["existing","extra"] or ids.has(e.id) or e.at<previous:return false
  if e.id.length()>96:return false
  previous=e.at;ids[e.id]=true;rebuilt[e.kind].append(i)
 var fired:Dictionary={}
 for kind:String in KINDS:
  var indices:Array=rebuilt[kind]
  if plan.streams.get(kind)!=indices or indices.size()>LIMITS[kind] or not plan.cursor.get(kind) is int or plan.cursor[kind]<0 or plan.cursor[kind]>indices.size():return false
  for i in range(int(plan.cursor[kind])):fired[plan.events[indices[i]].id]=true
 if fired.size()!=plan.fired.size():return false
 for id:Variant in plan.fired:
  if not fired.has(id):return false
  fired.erase(id)
 return fired.is_empty()

static func _inert(day:int,seed_value:int,span:float)->Dictionary:
 var plan:Dictionary={"version":VERSION,"day":day,"seed":seed_value,"span":span,"profile":"legacy_resume","events":[],"modes":{},"errors":[]}
 for kind:String in KINDS:plan.modes[kind]="legacy"
 _build_streams(plan);return plan

static func ensure(night:Dictionary,override:Dictionary={})->Dictionary:
 if night.has(KEY):return night[KEY] if valid(night[KEY]) else {}
 if not night.has("campaign") or not night.has("checkin"):return {}
 var day:int=int(night.campaign.get("day",1))
 var span:float=float(night.checkin.get("duration",ShiftPolicy.CURRENT))
 var seed_value:int=int(night.get("seed",0))
 # Never insert a new event into an already-running old save.
 if float(night.get("seconds",0.))>0.:
  night[KEY]=_inert(day,seed_value,span);return night[KEY]
 var raids:Array=night.get("raids",[])
 var selected:=Profiles.for_day(day,span,ShiftPolicy.authored(night),int(night.get("clock_profile",ShiftPolicy.CLOCK_PROFILE))) if override.is_empty() else override
 # Fit only the fresh authored guarantee; an in-flight save never changes.
 if validate_profile(selected,span).is_empty():raids=_fit_guaranteed_wave(selected,raids,span)
 var plan:=build(day,seed_value,span,raids.size(),selected,raids)
 if not plan.errors.is_empty():push_warning("Night Shift enemy director: "+str(plan.errors))
 if not valid(plan):plan=_inert(day,seed_value,span)
 night[KEY]=plan
 if plan.errors.is_empty() and plan.modes.thief=="legacy":night.raids=raids
 if plan.modes.thief!="legacy":
  # Pure authored appointments are converted once into the existing row
  # format. Physical actor lifecycle, guard accounting and dog remain intact.
  night.raids=[]
  night.radio_quota=0
  for e:Dictionary in events_of(night,"thief"):
   var rng:=RandomNumberGenerator.new();rng.seed=hash([seed_value,e.id,"directed-raid"])
   night.raids.append([e.at,rng.randi_range(8,13),rng.randi_range(7,11),rng.randi_range(0,5),rng.randi_range(0,5),rng.randi_range(-100,100),rng.randi_range(-80,80)])
 return plan

static func policy_mode(night:Dictionary,kind:String)->String:
 var p:Dictionary=night.get(KEY,{})
 return String(p.get("modes",{}).get(kind,"legacy"))
static func is_directed(night:Dictionary,kind:String)->bool:return policy_mode(night,kind)!="legacy"

static func events_of(night:Dictionary,kind:String)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 var p:Dictionary=night.get(KEY,{})
 for i in p.get("streams",{}).get(kind,[]):result.append(p.events[int(i)])
 return result

static func due(plan:Dictionary,now:float,fired:Array=[])->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 for e:Dictionary in plan.get("events",[]):
  if float(e.at)>now:break
  if not e.id in fired:result.append(e)
 return result

static func pop_due(night:Dictionary,kind:String)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 var p:Dictionary=night.get(KEY,{})
 if not p.has("streams") or not p.streams.has(kind) or night.get("finished",false):return result
 var entries:Array=p.streams[kind]
 var i:int=int(p.cursor[kind])
 while i<entries.size():
  var e:Dictionary=p.events[entries[i]]
  if float(e.at)>float(night.get("seconds",0.)):break
  result.append(e.duplicate(true));p.fired.append(e.id);i+=1
 p.cursor[kind]=i
 return result

static func event_at_index(night:Dictionary,kind:String,index:int)->Dictionary:
 var p:Dictionary=night.get(KEY,{})
 var rows:Array=p.get("streams",{}).get(kind,[])
 if index<0 or index>=rows.size():return {}
 return p.events[int(rows[index])]
