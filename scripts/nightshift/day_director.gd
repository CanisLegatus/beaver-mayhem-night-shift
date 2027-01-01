extends RefCounted
## Serializable narrative queues, using the existing paid-watch clock. Enemy
## appointments and weather are owned by their current simulation adapters.
const Dialogue=preload("res://scripts/systems/dialogue_graph.gd")
const Config=preload("res://scripts/nightshift/day_config.gd")
const Clock=preload("res://scripts/jobs/guard_shift_policy.gd")
const EnemyProfiles=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const EnemyDirector=preload("res://scripts/nightshift/enemy_director.gd")
const ScriptedWeather=preload("res://scripts/jobs/guard_weather_script.gd")
const KEY:="day_director"
const VERSION:=2
const LEGACY_VERSION:=1
const LIMIT:=64
const MAX_DIALOGUE_NODES:=256
const MAX_DIALOGUE_BYTES:=1048576
const STATUS:=["pending","queued","ringing","answered","done","missed","skipped","broadcast"]
const RESULTS:=["answered","missed","broadcast","skipped"]
const WEATHER_STATES:=["clear","rain","storm"]
static func _num(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
static func _str(v:Variant,limit:int,allow_empty:=false)->bool:return v is String and v.length()<=limit and (allow_empty or not v.is_empty())
static func _time(row:Dictionary,span:float,profile:int)->float:
 if row.has("time") and not row.has("at"):
  var cycle:Variant=row.get("cycle",0)
  return Clock.at_clock(row.time,span,profile,cycle) if cycle is int else -1.
 if row.has("at") and not row.has("time") and not row.has("cycle") and _num(row.at):return float(row.at)
 return -1.
static func _condition_ok(c:Variant)->bool:
 if not c is Dictionary:return false
 for k:Variant in c:
  if k not in ["event","result","choice","ended_by","mission_phase"]:return false
 if c.has("event") and (not _str(c.event,96) or (not c.has("result") and not c.has("choice") and not c.has("ended_by"))):return false
 if c.has("result") and (not c.has("event") or c.result not in RESULTS):return false
 if c.has("choice") and (not c.has("event") or not _str(c.choice,80)):return false
 if c.has("ended_by") and (not c.has("event") or c.ended_by not in ["remote","player","expired","interrupted","completed"]):return false
 return not c.has("mission_phase") or c.mission_phase in ["awaiting","ringing","assigned","reported"]
static func _dialogue_budget(events:Array)->bool:
 var count:=0;var bytes:=0
 for event:Variant in events:
  if not event is Dictionary or not event.has("dialogue"):continue
  var nodes:Dictionary=event.dialogue.nodes
  count+=nodes.size()
  for node:Dictionary in nodes.values():
   bytes+=node.text.to_utf8_buffer().size()+node.speaker.to_utf8_buffer().size()
   for option:Dictionary in node.choices:bytes+=option.text.to_utf8_buffer().size()
  if count>MAX_DIALOGUE_NODES or bytes>MAX_DIALOGUE_BYTES:return false
 return true
static func _record_ok(e:Variant,span:float)->bool:
 if not e is Dictionary or not _str(e.get("id"),96) or e.get("kind") not in ["phone","radio"]:return false
 if not _num(e.get("at")) or not _num(e.get("until")) or e.at<0. or e.at>=span or e.until<=e.at or e.until>span:return false
 if not _str(e.get("caller"),128) or not _str(e.get("text"),2048) or not _str(e.get("answer"),1024,true):return false
 if not _num(e.get("duration")) or e.duration<1 or e.duration>60 or not _condition_ok(e.get("condition")):return false
 if e.get("status") not in STATUS or not _num(e.get("changed")) or e.changed<0. or e.changed>span:return false
 if e.get("result") not in ["","answered","missed","broadcast","skipped"]:return false
 if e.kind=="phone" and e.status=="broadcast":return false
 if e.status in ["pending","queued","ringing"] and not e.result.is_empty():return false
 if e.status=="answered" and e.result!="answered":return false
 if e.status=="broadcast" and e.result!="broadcast":return false
 if e.status in ["missed","skipped"] and e.result!=e.status:return false
 if e.status=="done" and e.result!=("answered" if e.kind=="phone" else "broadcast"):return false
 if e.kind=="radio" and (e.status in ["ringing","answered"] or not e.answer.is_empty()):return false
 if e.has("dialogue"):
  if not e.answer.is_empty() or not Dialogue.valid(e.dialogue) or not Dialogue.valid_state(e.dialogue,e.get("dialogue_state")):return false
  var state:Dictionary=e.dialogue_state
  if e.status in ["pending","queued","ringing","missed","skipped"] and (not state.history.is_empty() or state.finished or state.presented!=-1):return false
  if e.status=="done" and not state.finished:return false
 elif e.has("dialogue_state"):return false
 return true
# Compile author-facing HH:MM to the inverse of the actual booth clock, not a
# guess based on real minutes. Test fixtures can use elapsed seconds with at.
static func compile(raw:Dictionary,span:float,profile:int)->Dictionary:
 var result:Dictionary={"version":VERSION,"events":[],"errors":[],"span":span,"wake_at":0.,"mission_phase":"","radio_active":-1,"radio_queued":-1}
 var ids:={}
 for field:String in ["calls","radio"]:
  var list:Variant=raw.get(field,[])
  if not list is Array or list.size()>LIMIT:
   result.errors.append(field+": expected bounded event list");continue
  for row:Variant in list:
   if not row is Dictionary:
    result.errors.append(field+": invalid record");continue
   var kind:="phone" if field=="calls" else "radio"
   var extra:=false
   for key:Variant in row:
    if key not in ["id","time","at","cycle","until","until_cycle","expires_after","caller","text","answer","duration","condition","choices","dialogue"]:extra=true
   if extra:result.errors.append(field+": unknown field in "+str(row.get("id","?")));continue
   var at:=_time(row,span,profile)
   var has_graph:bool=row.has("dialogue") or row.has("choices")
   var until_cycle:Variant=row.get("until_cycle",row.get("cycle",0))
   var until:float=Clock.at_clock(row.until,span,profile,until_cycle) if row.has("until") and until_cycle is int else minf(span,at+(90. if has_graph else 30.)) if kind=="radio" else span
   if (row.has("until") and not until_cycle is int) or (row.has("until_cycle") and not row.has("until")):until=-1.
   if row.has("expires_after"):
    if not _num(row.expires_after) or row.has("until"):until=-1.
    else:until=minf(span,at+float(row.expires_after))
   var e:Dictionary={"id":row.get("id",""),"kind":kind,"at":at,"until":until,"caller":row.get("caller","Начальство" if kind=="phone" else "Thrashers Radio"),"text":row.get("text",""),"answer":row.get("answer",""),"duration":row.get("duration",8.),"condition":row.get("condition",{}),"status":"pending","result":"","changed":0.}
   if has_graph:
    if (row.has("choices") and row.has("dialogue")) or not _str(e.caller,128) or not _str(e.answer,1024,true) or not e.answer.is_empty():
     result.errors.append(field+": conflicting dialogue fields "+str(e.id));continue
    var raw_graph:Variant=row.get("dialogue",{"start":"root","nodes":{"root":{"text":e.text,"choices":row.get("choices",[])}}})
    var graph:=Dialogue.compile(raw_graph,e.caller)
    if graph.is_empty():result.errors.append(field+": invalid dialogue graph "+str(e.id));continue
    e.dialogue=graph;e.dialogue_state=Dialogue.create(graph);e.text=graph.nodes[graph.start].text
   if not _record_ok(e,span) or ids.has(e.id):
    result.errors.append(field+": invalid or duplicate event "+str(e.id));continue
   ids[e.id]=e;result.events.append(e)
 if result.events.size()>LIMIT:result.errors.append("too many events")
 if not _dialogue_budget(result.events):result.errors.append("dialogue day budget exceeded")
 for e:Dictionary in result.events:
  var dep:String=e.condition.get("event", "")
  if dep.is_empty():continue
  if not ids.has(dep) or dep==e.id or float(ids[dep].at)>float(e.at):result.errors.append(e.id+": invalid dependency");continue
  if e.condition.has("choice") and not Dialogue.has_choice(ids[dep].get("dialogue",{}),e.condition.choice):result.errors.append(e.id+": unknown dependency choice");continue
  if e.condition.has("ended_by") and not ids[dep].has("dialogue"):result.errors.append(e.id+": ending dependency requires dialogue");continue
  # Follow the single predecessor. Same-time chains are permitted, cycles are not.
  var seen:={e.id:true}
  while not dep.is_empty():
   if seen.has(dep) or not ids.has(dep):result.errors.append(e.id+": cyclic/missing dependency");break
   seen[dep]=true;dep=ids[dep].condition.get("event", "")
 result.events.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.id<b.id if a.at==b.at else a.at<b.at)
 return result
static func weather_config(raw:Variant,span:float,profile:int)->Dictionary:
 if not raw is Dictionary:return {"error":"weather must be dictionary"}
 if raw.get("mode","random")=="random":
  return {} if raw.get("changes",[]) is Array and raw.get("changes",[]).is_empty() and not raw.has("initial") else {"error":"random weather cannot contain scripted fields"}
 if raw.get("mode")!="scripted" or raw.get("initial") not in WEATHER_STATES or not raw.get("changes",[]) is Array or raw.get("changes",[]).size()>LIMIT:return {"error":"invalid weather profile"}
 var changes:Array=[];var seen:={}
 for row:Variant in raw.get("changes",[]):
  if not row is Dictionary or row.get("state") not in WEATHER_STATES:return {"error":"invalid weather change"}
  var at:=_time(row,span,profile)
  if at<0. or at>=span or seen.has(at):return {"error":"invalid/duplicate weather time"}
  seen[at]=true;changes.append({"seconds":at,"state":row.state})
 changes.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.seconds<b.seconds)
 return {"mode":"scripted","initial":raw.initial,"changes":changes}
static func valid(plan:Variant)->bool:
 if not plan is Dictionary or plan.get("version") not in [VERSION,LEGACY_VERSION] or not Clock.accepts(plan.get("span")):return false
 if not plan.get("events") is Array or plan.events.size()>LIMIT or not plan.get("errors") is Array or not plan.errors.is_empty():return false
 if not _num(plan.get("wake_at")) or plan.wake_at<0. or plan.wake_at>float(plan.span) or not plan.get("mission_phase") is String:return false
 var ids:={};var previous:=-1.;var phone:=0;var radio:=0
 var active_index:=-1;var queued_index:=-1;var index:=-1
 for e:Variant in plan.events:
  index+=1
  if not _record_ok(e,float(plan.span)) or ids.has(e.id) or e.at<previous:return false
  previous=e.at;ids[e.id]=e
  if e.kind=="phone" and e.status in ["ringing","answered"]:phone+=1
  if e.kind=="radio" and e.status=="broadcast":radio+=1;active_index=index
  if e.kind=="radio" and e.status=="queued" and queued_index<0:queued_index=index
 if phone>1 or radio>1 or plan.get("radio_active")!=active_index or plan.get("radio_queued")!=queued_index:return false
 if not _dialogue_budget(plan.events):return false
 for e:Dictionary in plan.events:
  var dep:String=e.condition.get("event", "")
  if dep.is_empty():continue
  if not ids.has(dep) or dep==e.id or float(ids[dep].at)>float(e.at):return false
  if e.condition.has("choice") and not Dialogue.has_choice(ids[dep].get("dialogue",{}),e.condition.choice):return false
  if e.condition.has("ended_by") and not ids[dep].has("dialogue"):return false
  var seen:={e.id:true}
  while not dep.is_empty():
   if seen.has(dep) or not ids.has(dep):return false
   seen[dep]=true;dep=ids[dep].condition.get("event", "")
 return true
static func ensure(n:Dictionary,override:Dictionary={})->Dictionary:
 if n.has(KEY):return n[KEY]
 if not n.has("campaign") or not n.has("checkin") or float(n.get("seconds",0.))>0.:return {}
 var cfg:=Config.merge(Config.for_day(int(n.campaign.day)),override)
 var profile:int=int(n.get("clock_profile",0));var span:=Clock.duration(n)
 var plan:=compile(cfg,span,profile)
 var weather:=weather_config(cfg.get("weather",{}),span,profile)
 if weather.has("error"):plan.errors.append(weather.error)
 elif not weather.is_empty() and not ScriptedWeather.valid(weather,span):plan.errors.append("invalid weather schedule")
 var enemies:Variant=cfg.get("enemies",{})
 if not enemies is Dictionary:plan.errors.append("enemies must be dictionary")
 var enemy_profile:=EnemyProfiles.compile_day(int(n.campaign.day),span,enemies if enemies is Dictionary else {},profile,Clock.authored(n))
 plan.errors.append_array(EnemyDirector.validate_profile(enemy_profile,span))
 if not valid(plan):
  push_error("Night Shift day director: "+str(plan.errors));return {}
 # Freeze all authored appointments before the watch first saves/mounts.
 # EnemyDirector.ensure replaces the raid list for directed profiles. Stage
 # that transaction on a shallow shadow (the builder reads the old rows,
 # assigns a fresh array, and never edits the row objects). Invalid dynamic
 # wave budgets must not partially remove legitimate ordinary appointments.
 var shadow:=n.duplicate(false)
 var enemy_plan:=EnemyDirector.ensure(shadow,enemy_profile)
 if enemy_plan.is_empty() or not enemy_plan.get("errors",[]).is_empty():
  push_error("Night Shift day director: invalid enemy plan "+str(enemy_plan.get("errors",[])));return {}
 n[EnemyDirector.KEY]=enemy_plan
 if shadow.has("raids"):n.raids=shadow.raids
 if shadow.has("radio_quota"):n.radio_quota=shadow.radio_quota
 n[KEY]=plan
 if not weather.is_empty():n.weather_script=weather
 return plan
static func _events(n:Dictionary)->Array:return n.get(KEY,{}).get("events",[])
static func _active(n:Dictionary)->bool:return not n.get("finished",true) and n.get("checkin",{}).get("phase","")=="active"
static func _transition(e:Dictionary,status:String,now:float,result:String="")->void:
 e.status=status;e.changed=now
 if not result.is_empty():e.result=result
static func _ending(e:Dictionary)->String:
 if not e.has("dialogue") or e.status!="done":return ""
 var state:Dictionary=e.dialogue_state
 if not state.aborted.is_empty():return "player" if state.aborted=="hangup" else state.aborted
 return "remote" if e.dialogue.nodes[state.node].get("end","")=="remote" else "completed"
static func _condition(n:Dictionary,e:Dictionary)->int:
 var c:Dictionary=e.condition
 if c.has("event"):
  for dep:Dictionary in _events(n):
   if dep.id!=c.event:continue
   if c.has("result"):
    if dep.result.is_empty():return 0
    if dep.result!=c.result:return -1
   if c.has("choice") and not Dialogue.selected(dep.get("dialogue_state",{}),c.choice):
    if dep.status in ["done","missed","skipped"] or dep.get("dialogue_state",{}).get("finished",false):return -1
    return 0
   if c.has("ended_by"):
    if dep.status in ["missed","skipped"]:return -1
    if dep.status!="done":return 0
    if _ending(dep)!=c.ended_by:return -1
   break
 if c.has("mission_phase") and n.get("campaign",{}).get("phase","")!=c.mission_phase:return 0
 return 1
static func advance(n:Dictionary)->bool:
 if not _active(n):return false
 var events:=_events(n)
 if events.is_empty():return false
 var now:=float(n.seconds);var changed:=false
 var plan:Dictionary=n[KEY]
 var phase:String=str(n.get("campaign",{}).get("phase",""))
 if now<float(plan.wake_at) and phase==plan.mission_phase:return false
 plan.mission_phase=phase
 for e:Dictionary in events:
  if e.has("dialogue") and e.status in ["answered","broadcast"]:
   var state:Dictionary=e.dialogue_state
   if now>=float(e.until) and not state.finished:
    Dialogue.abort(state,"expired");_transition(e,"done",now);changed=true
   elif e.status=="broadcast" and now>=e.changed+_radio_line_duration(e):
    if state.finished:_transition(e,"done",now);changed=true
    elif dialogue_view(e).can_advance:
     Dialogue.advance(e.dialogue,state,state.node);e.changed=now;changed=true
     if state.finished:_transition(e,"done",now)
   elif e.status=="answered" and not state.finished and dialogue_view(e).get("end","")=="remote" and now>=e.changed+_phone_remote_duration(e):
    Dialogue.advance(e.dialogue,state,state.node);_transition(e,"done",now);changed=true
  elif e.status=="broadcast" and now>=e.changed+float(e.duration):_transition(e,"done",now);changed=true
  if e.status in ["pending","queued","ringing"] and now>=float(e.until):_transition(e,"missed",now,"missed");changed=true
  if e.status!="pending" or now<e.at:continue
  var condition:=_condition(n,e)
  if condition<0:_transition(e,"skipped",now,"skipped");changed=true
  elif condition>0:_transition(e,"queued",now);changed=true
 # Required mission ring/report and safe code remain an independent priority
 # at the physical handset. The story queue never erases an appointment.
 if call_status(n).is_empty():
  for e:Dictionary in events:
   if e.kind=="phone" and e.status=="queued":_transition(e,"ringing",now);changed=true;break
 # No per-frame walk over future appointments. Unmet conditions wake at
 # deadline or on explicit predecessor/mission-phase transition.
 var next:=float(plan.span)
 for e:Dictionary in events:
  if e.status in ["pending","queued","ringing"]:
   next=minf(next,float(e.until))
   if e.status=="pending":
    if float(e.at)>now:next=minf(next,float(e.at))
    elif changed:next=minf(next,now) # a same-tick prerequisite may just have resolved
  elif e.status=="broadcast":
   if e.has("dialogue"):
    if not e.dialogue_state.finished:next=minf(next,float(e.until))
    if e.dialogue_state.finished or dialogue_view(e).can_advance:next=minf(next,float(e.changed)+_radio_line_duration(e))
   else:next=minf(next,float(e.changed)+float(e.duration))
  elif e.status=="answered" and e.has("dialogue") and not e.dialogue_state.finished:
   next=minf(next,float(e.until))
   if dialogue_view(e).get("end","")=="remote":next=minf(next,float(e.changed)+_phone_remote_duration(e))
 plan.wake_at=next
 plan.radio_active=-1;plan.radio_queued=-1
 for i:int in range(events.size()):
  var e:Dictionary=events[i]
  if e.kind!="radio":continue
  if e.status=="broadcast":plan.radio_active=i
  if e.status=="queued" and plan.radio_queued<0:plan.radio_queued=i
 return changed
static func call_status(n:Dictionary)->Dictionary:
 if not _active(n):return {}
 for e:Dictionary in _events(n):
  if e.kind=="phone" and e.status in ["ringing","answered"]:return e
 return {}
static func answer(n:Dictionary)->bool:
 advance(n)
 var e:=call_status(n)
 if e.is_empty() or e.status!="ringing":return false
 _transition(e,"answered",float(n.seconds),"answered");n[KEY].wake_at=0.;advance(n);return true
static func finish(n:Dictionary)->bool:
 var e:=call_status(n)
 if e.is_empty() or e.status!="answered":return false
 if e.has("dialogue") and not e.dialogue_state.finished:Dialogue.abort(e.dialogue_state,"hangup")
 _transition(e,"done",float(n.seconds));n[KEY].wake_at=0.;advance(n);return true
static func has_queued_radio(n:Dictionary)->bool:
 return _active(n) and int(n.get(KEY,{}).get("radio_queued",-1))>=0
static func radio_status(n:Dictionary)->Dictionary:
 if not _active(n):return {}
 var index:int=int(n.get(KEY,{}).get("radio_active",-1))
 return _events(n)[index] if index>=0 else {}
static func interrupt_radio(n:Dictionary)->bool:
 var e:=radio_status(n)
 if e.is_empty():return false
 # The real raid warning supersedes and consumes the interrupted message.
 # Never restore its caption over the unrelated warning recording.
 if e.has("dialogue") and not e.dialogue_state.finished:Dialogue.abort(e.dialogue_state,"interrupted")
 _transition(e,"done",float(n.seconds));n[KEY].wake_at=0.;advance(n);return true
static func end_radio(n:Dictionary,event_id:String)->bool:
 var e:=radio_status(n)
 if e.is_empty() or e.id!=event_id or not e.has("dialogue") or e.dialogue_state.finished:return false
 Dialogue.abort(e.dialogue_state,"hangup");_transition(e,"done",float(n.seconds));n[KEY].wake_at=0.;advance(n);return true
static func start_radio(n:Dictionary)->Dictionary:
 advance(n)
 if not has_queued_radio(n) or not radio_status(n).is_empty():return {}
 var e:Dictionary=_events(n)[int(n[KEY].radio_queued)]
 _transition(e,"broadcast",float(n.seconds),"broadcast");n[KEY].wake_at=0.;advance(n);return e

# Channel-neutral view for adapters and future NPC hosts. The reusable graph
# owns all legal actions and history; the caller owns physical input checks.
static func dialogue_view(event:Dictionary)->Dictionary:
 if not event.has("dialogue") or event.get("status") not in ["answered","broadcast"]:return {}
 var view:=Dialogue.view(event.dialogue,event.dialogue_state)
 view.event_id=event.id
 return view
static func _phone_remote_duration(event:Dictionary)->float:
 var node:Dictionary=event.dialogue.nodes[event.dialogue_state.node]
 var configured:=float(node.duration)
 return configured if configured>0. else maxf(5.2,float(String(node.text).length())*.046+.4)
static func _radio_line_duration(event:Dictionary)->float:
 if not event.has("dialogue"):return float(event.duration)
 var state:Dictionary=event.dialogue_state
 if state.finished:return minf(3.,float(event.duration)) if not state.selected_text.is_empty() else 0.
 var view:=dialogue_view(event)
 return float(view.duration) if float(view.duration)>0. else float(event.duration)
static func _active_event(n:Dictionary,kind:String)->Dictionary:
 if kind=="phone":return call_status(n)
 if kind=="radio":return radio_status(n)
 return {}
static func choose(n:Dictionary,kind:String,event_id:String,node_id:String,choice_id:String)->bool:
 advance(n)
 var e:=_active_event(n,kind)
 if e.is_empty() or e.id!=event_id or dialogue_view(e).is_empty() or not Dialogue.choose(e.dialogue,e.dialogue_state,node_id,choice_id):return false
 e.changed=float(n.seconds);n[KEY].wake_at=0.;advance(n);return true
static func next(n:Dictionary,kind:String,event_id:String,node_id:String)->bool:
 advance(n)
 var e:=_active_event(n,kind)
 if e.is_empty() or e.id!=event_id or dialogue_view(e).is_empty() or (kind=="phone" and dialogue_view(e).get("end","")=="remote") or not Dialogue.advance(e.dialogue,e.dialogue_state,node_id):return false
 e.changed=float(n.seconds);n[KEY].wake_at=0.;advance(n);return true
static func claim_line(n:Dictionary,kind:String,event_id:String,node_id:String,serial:int)->bool:
 var e:=_active_event(n,kind)
 return not e.is_empty() and e.id==event_id and not dialogue_view(e).is_empty() and Dialogue.claim_line(e.dialogue_state,node_id,serial)
static func claim_radio_line(n:Dictionary,event_id:String,node_id:String,serial:int)->bool:
 return claim_line(n,"radio",event_id,node_id,serial)
