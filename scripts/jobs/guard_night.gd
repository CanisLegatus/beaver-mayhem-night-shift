extends RefCounted
const ShiftPolicy=preload("res://scripts/jobs/guard_shift_policy.gd")
## Active-play clock, independent from card undo and the real-world clock.
## Each completed deal contributes to the single physical checkout.
const Rules=preload("res://scripts/jobs/freecell.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")
const Director=preload("res://scripts/nightshift/enemy_director.gd")
const DayDirector=preload("res://scripts/nightshift/day_director.gd")
const ScriptedWeather=preload("res://scripts/jobs/guard_weather_script.gd")
const DURATION=ShiftPolicy.LEGACY_STANDARD # compatibility alias
const SHIFT_DURATION:=ShiftPolicy.CURRENT
const PAID_24_DURATION:=ShiftPolicy.PREVIOUS_PAID
const LEGACY_DURATION=ShiftPolicy.LEGACY_SHORT
const SHIFT_MINUTES=ShiftPolicy.CLOCK_MINUTES
const START=ShiftPolicy.CLOCK_START
# New ordinary guard watches keep civil/astronomical time in lockstep but
# compress the brightly lit ends. Mining and legacy saved watches stay linear.
const CLOCK_PROFILE:=ShiftPolicy.CLOCK_PROFILE
const CLOCK_KNOTS=ShiftPolicy.CLOCK_KNOTS
const PENALTY=20
const COOLDOWN=65.0
const APPROACH=12.0
const RETURN=10.0
# Keep the persisted "carry" interval and its original deadline. The first
# part is a stationary lift; only the rest is travel. Times are active seconds.
const PICKUP_S:=1.20
const CONTACT_S:=.48
const ESCAPE_SPRINT:=2.52
const RELOAD_S:=.94
# Presence consumes a bounded part of the existing 4s gap between visits.
# It must never erase the appointment or create another visitor.
const PRESENCE_MAX_DELAY:=3.8
const PRESENCE_THRESHOLD:=.52
# Existing close-range encounter distance and exposed awareness limit.
const CLOSE_ENCOUNTER_M:=1.45
const EXPOSED_SIGHT_M:=10.
const LEGACY_ARRIVALS=[55,106,269,418,470,648]
const LENGTH={"approach":APPROACH,"carry":RETURN,"escaped":2.0,"flee":3.0}
const LOT=6
const MAX_VISITS:=24
const BUSY_FIRST_MIN:=45
const BUSY_FIRST_MAX:=80
const RADIO_GAP_BONUS:=35

# New shifts roll once. The plan is plain integers in the save, never a per-frame
# random chance; suspending a shift or starting another card deal cannot reroll it.
const OPEN_GRACE:=32
const MIN_SPACING:=38 # max approach (18) + carry (13) + flee (3), then at least 4s quiet
const FIRST_RAID_MIN:=120 # 2 active minutes: time to settle into the shift
const FIRST_RAID_MAX:=240 # no more empty first twelve minutes by design
# Paid shifts draw a hidden intensity once, including all radio visitors.
# The separate radio event is allocated out of this same headcount.
static func shift_budget(seed_value:int,span:float=SHIFT_DURATION)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash("guard/raids/mood/v5:%d"%seed_value)
 var mood:=rng.randi_range(0,99)
 var profile:=0 if mood<30 else 1 if mood<80 else 2 if mood<97 else 3
 var old_total:=rng.randi_range([3,8,14,20][profile],[6,12,18,24][profile])
 var scale:=ShiftPolicy.paid_ratio(span)
 var maximum_first:=maxi(OPEN_GRACE,ShiftPolicy.scaled_paid_seconds([210,160,120,80][profile],minf(span,PAID_24_DURATION)))
 var room:=maxi(0,floori((span-38.-maximum_first)/MIN_SPACING)+1)
 var total:=mini(room,maxi(2 if span>=720. else 0,roundi(old_total*scale)))
 var quota:=0
 if rng.randi_range(0,99)<[0,18,40,75][profile]:
  quota=mini(5,maxi(1,roundi([1,2,3,5][rng.randi_range(0,2 if profile==1 else 3)]*scale)))
  if quota>total-2:quota=clampi(total-2,0,3)
  if quota>0 and maximum_first+MIN_SPACING*(total-quota-1)+RADIO_GAP_BONUS>int(span)-38:quota=0
 return {"profile":profile,"total":total,"radio":quota}

static func build_plan(seed_value:int,busy:=false,span:float=SHIFT_DURATION)->Array:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(("guard/raids/v5:%d" if busy else "guard/raids/v3:%d")%seed_value)
 var mood:=rng.randi_range(0,99)
 # Even an uneventful shift has two opportunities to actually guard the lot.
 # Existing saved plans remain authoritative (see _valid_plan).
 var count:=2
 if mood>=37 and mood<73:count=rng.randi_range(2,3)
 elif mood>=73:count=rng.randi_range(4,LOT)
 var reserve:=false
 var budget:=shift_budget(seed_value,span) if busy else {}
 if busy:
  count=int(budget.total)-int(budget.radio)
  reserve=int(budget.radio)>0
 var first:=rng.randi_range(FIRST_RAID_MIN,FIRST_RAID_MAX)
 if busy:
  var profile:int=budget.profile
  first=maxi(OPEN_GRACE,ShiftPolicy.scaled_paid_seconds(rng.randi_range([90,75,60,45][profile],[210,160,120,80][profile]),minf(span,PAID_24_DURATION)))
 if count<=0:return []
 var radio_gap:=rng.randi_range(1,count-1) if reserve else -1
 var rolls:Array[int]=[0]
 var raids:Array=[]
 var deadline:=int(span)-38 if busy else int(DURATION)-38
 var slack:=deadline-first-MIN_SPACING*(count-1)-(RADIO_GAP_BONUS if reserve else 0)
 # A minority of heavy shifts cluster after the first visit, preserving
 # clear time for each actor. Radio attacks still own their parallel slots.
 var burst:=not busy and count>=4 and posmod(hash(["guard/raid-wave/v1",seed_value]),4)==0
 for i in range(1,count):
  rolls.append(rng.randi_range(0,mini(51,slack) if burst else slack))
 rolls.sort()
 for i in count:
  var kind:=rng.randi_range(0,99)
  var approach:=rng.randi_range(3,5) if kind<25 else rng.randi_range(8,13) if kind<72 else rng.randi_range(15,18)
  var escape:=rng.randi_range(4,5) if kind<25 else rng.randi_range(7,11) if kind<72 else rng.randi_range(10,13)
  raids.append([first+rolls[i]+MIN_SPACING*i+(RADIO_GAP_BONUS if reserve and i>=radio_gap else 0),approach,escape,
   rng.randi_range(0,5),rng.randi_range(0,5),rng.randi_range(-100,100),rng.randi_range(-80,80)])
 return raids

static func create(seed_value:int)->Dictionary:
 return {"schema":2,"raids":build_plan(seed_value),"seed":seed_value,"seconds":0.0,"lost":0,"dogs":0.0,"index":0,
  "outside":false,"stage":"quiet","progress":0.0,"last":"","finished":false,"started":0.0}

static func duration(n:Dictionary)->float:
 return ShiftPolicy.duration(n)

static func create_shift(variant:int,seed_value:int,span:float=SHIFT_DURATION)->Dictionary:
 if not ShiftPolicy.accepts(span):
  push_error("Unsupported guard watch duration; using default")
  span=SHIFT_DURATION
 var state:=Rules.undealt(variant)
 var n:=create(seed_value)
 n[Ledger.KEY]=Ledger.create()
 n.raids=build_plan(seed_value,true,span)
 n.radio_quota=shift_budget(seed_value,span).radio
 if span!=SHIFT_DURATION:n[ShiftPolicy.POLICY_KEY]=ShiftPolicy.AUTHORED_POLICY
 n.clock_profile=CLOCK_PROFILE if span==SHIFT_DURATION else ShiftPolicy.FIXED_CLOCK_PROFILE
 n.checkin=preload("res://scripts/jobs/shift_check_in.gd").make(span,0)
 state.night=n
 return state

static func sack_mask(n:Dictionary)->int:
 return int(n.get("sack_mask",(1<<clampi(int(n.get("lost",0)),0,LOT))-1))

static func spares(n:Dictionary)->Array[int]:
 var mask:=sack_mask(n)
 var left:Array[int]=[]
 for id:int in LOT:
  if (mask&(1<<id))==0:left.append(id)
 return left

static func next_bag(n:Dictionary)->int:
 var left:=spares(n)
 return left[0] if not left.is_empty() else LOT-1

static func register_loss(n:Dictionary,id:int)->bool:
 if id<0 or id>=LOT or n.lost>=LOT:return false
 var mask:=sack_mask(n)
 if (mask&(1<<id))!=0:return false
 n.sack_mask=mask|(1<<id)
 n.lost+=1
 return true

static func _arrival(n:Dictionary)->float:
 if n.index>=visit_count(n):return duration(n)
 if n.has("late_arrival"):return float(n.late_arrival)
 if n.schema==2:return float(n.raids[n.index][0])
 # A suspended pre-update shift keeps its original appointments.
 return float(LEGACY_ARRIVALS[n.index]+posmod(hash([n.seed,n.index,"watch"]),11)-5)

static func visit_count(n:Dictionary)->int:return n.raids.size() if n.schema==2 else LOT

static func visitor_style(n:Dictionary)->String:
 # Existing saved seven-integer rows are authoritative. Derive mannerisms
 # from their duration and path variation rather than rolling a second cast.
 var raids:Variant=n.get("raids",[])
 var index:=int(n.get("index",0))
 if n.get("schema",1)!=2 or index<0 or index>=raids.size():return "steady"
 var row:Array=raids[index]
 if int(row[1])<=5:return "rush"
 if int(row[1])>=14:return "stealth"
 return "steady"

static func step_gain_db(n:Dictionary)->float:
 match visitor_style(n):
  "rush":return 5.
  "stealth":return -80.
 return 0.

static func phase_seconds(n:Dictionary,stage:String)->float:
 if stage=="approach":return _normal_duration(n,stage)+_presence_delay(n)+float(n.get("retreat_debt",0.))
 if stage=="carry" and n.has("sprint_end"):
  return float(n.sprint_end)-(_arrival(n)+phase_seconds(n,"approach"))
 return _normal_duration(n,stage)

static func _normal_duration(n:Dictionary,stage:String)->float:
 if n.schema==2 and stage in ["approach","carry"]:
  return float(n.raids[n.index][1 if stage=="approach" else 2])
 return float(LENGTH[stage])

static func _carry_sample(started:float,at:float,duration:float)->Dictionary:
 var has_contact:=at>=started+CONTACT_S
 var is_lifting:=at<started+PICKUP_S
 var elapsed:=clampf(at-started,0.,duration)
 # Clamp at the same absolute boundary used for cueing to avoid cancellation
 # artifacts from subtracting the large shift clock at exactly .48 or 1.20.
 if has_contact:elapsed=maxf(elapsed,CONTACT_S)
 if not is_lifting:elapsed=maxf(elapsed,PICKUP_S)
 var pickup_elapsed:=minf(elapsed,PICKUP_S)
 return {"pickup_elapsed":pickup_elapsed,"pickup_progress":pickup_elapsed/PICKUP_S,
  "has_contact":has_contact,"is_lifting":is_lifting,
  "carry_progress":maxf(0.,elapsed-PICKUP_S)/(duration-PICKUP_S)}

static func pickup_phase(n:Dictionary)->Dictionary:
 if n.stage!="carry":return {}
 return _carry_at(n,n.started,n.seconds)

static func _carry_at(n:Dictionary,started:float,at:float)->Dictionary:
 var normal:=_normal_duration(n,"carry")
 var phase:=_carry_sample(started,at,normal)
 if n.has("sprint_at") and at>=float(n.sprint_at):
  var first:=float(_carry_sample(started,n.sprint_at,normal).carry_progress)
  var sprint:=clampf(inverse_lerp(float(n.sprint_at),float(n.sprint_end),at),0.0,1.0)
  phase.carry_progress=lerpf(first,1.,sprint)
  phase.is_lifting=false
 return phase

static func interrupted_phase(n:Dictionary)->Dictionary:
 if n.stage!="flee":return {}
 # "started" is already persisted in both watch schemas: the instant of
 # interception. This recovers the exact phase even in old saves that have
 # neither flee_leg nor flee_at, with no second clock or save migration.
 var arrival:=_arrival(n)
 var approach:=phase_seconds(n,"approach")
 var origin:float=n.started
 if origin<arrival+approach:
  return {"leg":"approach","approach_progress":approach_progress(n,origin)}
 var phase:=_carry_at(n,arrival+approach,origin)
 phase["leg"]="carry"
 return phase

static func visit_namespace(span:float)->int:
 # Preserve IDs 24–34 for all existing saves. Longer watches reserve an
 # ordinal range big enough for every ordinary appointment before radio,
 # scouts and coordinator identities; physical live capacity stays five.
 return maxi(MAX_VISITS,ceili(span/60.))

static func actor_base(n:Dictionary)->int:return visit_namespace(duration(n))

static func _valid_plan(plan:Variant,span:float)->bool:
 if not plan is Array or plan.size()>(20 if span in [ShiftPolicy.LEGACY_SHORT,ShiftPolicy.LEGACY_STANDARD] else visit_namespace(span)):return false
 var prev:=OPEN_GRACE-MIN_SPACING
 for row in plan:
  if not row is Array or row.size()!=7:return false
  for x in row:
   if not x is int:return false
  if row[0]<prev+MIN_SPACING or row[0]>int(span)-38:return false
  if row[1]<3 or row[1]>18 or row[2]<4 or row[2]>13:return false
  if row[3]<0 or row[3]>5 or row[4]<0 or row[4]>5:return false
  if absi(row[5])>100 or absi(row[6])>80:return false
  prev=row[0]
 return true

static func active(n:Dictionary)->bool:return n.stage in ["approach","carry"]

static func _enter(n:Dictionary,stage:String)->void:
 n.stage=stage;n.progress=0.0;n.started=n.seconds

static func civil_fraction(seconds:float,span:float,profile:int=0)->float:
 return ShiftPolicy.civil_fraction(seconds,span,profile)

static func active_seconds_at_minutes(minutes:float,span:float,profile:int=0)->float:
 return ShiftPolicy.active_seconds_at_minutes(minutes,span,profile)

static func clock(n:Dictionary)->String:
 return ShiftPolicy.clock_at(float(n.seconds),duration(n),int(n.get("clock_profile",0)))

static func end_clock(n:Dictionary)->String:
 return ShiftPolicy.clock_at(duration(n),duration(n),int(n.get("clock_profile",0)))

static func countdown_text(n:Dictionary)->String:
 var left:=maxi(0,ceili(duration(n)-float(n.seconds)))
 if n.get("checkin",{}).get("phase")=="waiting":
  left=int(duration(n))
 var timer:="%02d:%02d"%[left/60,left%60] if left<3600 else "%02d:%02d:%02d"%[left/3600,(left/60)%60,left%60]
 if n.get("checkin",{}).get("phase")=="waiting":return "До отметки · "+timer
 if duration(n)>ShiftPolicy.DAY_SECONDS and n.get("clock_profile",0)==ShiftPolicy.FIXED_CLOCK_PROFILE:return "Осталось · "+timer
 return "До %s · %s"%[end_clock(n),timer]

static func earned_cards(state:Dictionary)->int:
 return 52 if state.night.get("solved_deal",false) else Rules.count_home(state)

static func gross(state:Dictionary)->int:
 if state.night.has(Ledger.KEY):return Ledger.breakdown(state.night).gross
 return roundi(100*earned_cards(state)/52.0)

static func pay(state:Dictionary)->int:
 if state.night.has(Ledger.KEY):return Ledger.breakdown(state.night).paid
 return maxi(0,gross(state)-state.night.lost*PENALTY)

static func penalty(state:Dictionary)->int:
 if state.night.has(Ledger.KEY):return Ledger.breakdown(state.night).penalty
 return state.night.lost*PENALTY

static func percent(state:Dictionary)->int:return roundi(earned_cards(state)*100.0/52.0)

static func intercept(n:Dictionary,command:String,automatic:=false,cooldown:=COOLDOWN,miss:=false)->bool:
 if (not n.outside and not automatic) or not active(n):return false
 if command=="dogs" and n.dogs<=0.0:n.dogs=clampf(cooldown,0.,COOLDOWN)
 elif command!="bang" or n.dogs<=0.0:return false
 if n.schema==2:
  n["flee_leg"]=n.stage;n["flee_at"]=n.progress
 n.last="dogs_miss" if miss and command=="dogs" else command
 if command=="dogs" and not miss:Ledger.note_interception(n,"dog")
 _enter(n,"flee")
 return true

# Purely game timing: only a carrying actor in the yard, and a visible reload gate.
static func salt_ready(n:Dictionary)->bool:
 return n.outside and n.stage=="carry" and pickup_phase(n).get("has_contact",false) and n.seconds>=float(n.get("reload_until",0.0))

static func salt(n:Dictionary,match_mark:bool)->bool:
 if not salt_ready(n):return false
 n.reload_until=float(n.seconds)+RELOAD_S
 n["salt_used"]=n.index
 if not match_mark:
  if not n.has("sprint_at"):
   n.sprint_at=float(n.seconds)
   var natural_end:=float(n.started)+_normal_duration(n,"carry")
   n.sprint_end=minf(natural_end,float(n.seconds)+ESCAPE_SPRINT)
  return true
 n["flee_leg"]=n.stage;n["flee_at"]=n.progress
 n.last="salt_hit"
 Ledger.note_interception(n,"rifle")
 _enter(n,"flee")
 return true

# Compatibility curve for older saved turns and clock-only callers with no
# physical yard. Mounted gameplay uses actual actor/guard exposure instead.
static func _presence_delay(n:Dictionary)->float:
 return float(n.get("presence_delay",0.))+float(n.get("presence_again_delay",0.))

static func presence_retreat(n:Dictionary)->bool:
 if n.stage!="approach" or n.has("presence_again_at"):return false
 var second:=n.has("presence_at")
 if second and (not n.get("presence_ready",false) or n.seconds<float(n.presence_at)+float(n.presence_delay)):return false
 var nominal:=_normal_duration(n,"approach")
 var origin:=clampf((float(n.seconds)-float(n.started)-_presence_delay(n))/nominal,0.,1.)
 if origin<PRESENCE_THRESHOLD-.00001 or origin>=.97:return false
 if second:
  n.presence_again_at=float(n.seconds);n.presence_again_from=origin
  n.presence_again_delay=1.+.1*float(posmod(hash([n.seed,n.index,"presence-reentry"]),3))
  # Older candidate saves may already have used most of the delay budget.
  n.presence_again_delay=minf(n.presence_again_delay,PRESENCE_MAX_DELAY-float(n.presence_delay))
  if n.presence_again_delay<.8:
   n.erase("presence_again_at");n.erase("presence_again_from");n.erase("presence_again_delay");n.erase("presence_ready")
   return false
  n.erase("presence_ready")
 else:
  # Clock-only replay retains the same historical interpolation.
  n.continuous_presence=true
  n.presence_at=float(n.seconds);n.presence_from=origin
  n.presence_delay=2.2+.1*float(posmod(hash([n.seed,n.index,"presence-pause"]),5))
 return true

static func _presence_sample(at:float,start:float,nominal:float,event_at:float,origin:float,delay:float,second:bool,continuous:=false)->float:
 var age:=at-event_at
 var back:=maxf(.40,origin-minf(.07 if second else .12,1.4/nominal))
 if continuous:
  # Independent direct visitors keep the same exact delay budget, but
  # never stand idle in the middle of a path. Turn back, then walk on.
  back=maxf(.12,origin-minf(.24 if second else .38,2.4/nominal))
  if age<delay*.48:return lerpf(origin,back,smoothstep(0.,delay*.48,age))
  if age<delay:return lerpf(back,origin,smoothstep(delay*.48,delay,age))
  return clampf((at-start-delay)/nominal,0.,1.)
 if age<delay*.25:return lerpf(origin,back,smoothstep(0.,delay*.25,age))
 if age<delay*.75:return back
 if age<delay:return lerpf(back,origin,smoothstep(delay*.75,delay,age))
 return clampf((at-start-delay)/nominal,0.,1.)

static func approach_progress(n:Dictionary,at:float)->float:
 var nominal:=_normal_duration(n,"approach")
 var start:=_arrival(n)+float(n.get("retreat_debt",0.))
 if not n.has("presence_at") or at<float(n.presence_at):return clampf((at-start)/nominal,0.,1.)
 if n.has("presence_again_at") and at>=float(n.presence_again_at):
  return _presence_sample(at,start+float(n.presence_delay),nominal,float(n.presence_again_at),float(n.presence_again_from),float(n.presence_again_delay),true,bool(n.get("continuous_presence",false)))
 return _presence_sample(at,start,nominal,float(n.presence_at),float(n.presence_from),float(n.presence_delay),false,bool(n.get("continuous_presence",false)))

static func presence_motion(n:Dictionary)->String:
 if n.stage=="approach" and n.get("withdrawing",false):return "retreat" if n.progress>.00001 else "wait"
 if n.stage!="approach" or not n.has("presence_at"):return ""
 var second:bool=n.has("presence_again_at") and n.seconds>=float(n.get("presence_again_at",INF))
 var age:=float(n.seconds)-float(n.presence_again_at if second else n.presence_at)
 var delay:=float(n.presence_again_delay if second else n.presence_delay)
 if age<0. or age>=delay:return ""
 if n.get("continuous_presence",false):return "retreat" if age<delay*.48 else "return"
 if age<delay*.25:return "retreat"
 if age<delay*.75:return "wait"
 return "return"

# A bag already lifted means a one-way escape on the same route. Presence
# never drops the prop or resets the visit; it simply hastens the departure.
# Exposure is supplied by the mounted yard. Only this one encounter loses
# approach progress; shift time and every other actor keep running.
static func _physical_presence(n:Dictionary,dt:float,exposure:int)->void:
 if n.stage!="approach":return
 if exposure==1 and not n.get("withdrawing",false):
  var old_p:=float(n.progress)
  _clear_presence(n)
  n.retreat_debt=maxf(0.,float(n.seconds)-_arrival(n)-old_p*_normal_duration(n,"approach"))
  n.withdrawing=true;n.conflict_progress=old_p
 if not n.get("withdrawing",false):return
 if exposure<1 and float(n.progress)<=.00001:
  n.erase("withdrawing");n.erase("conflict_progress");return
 var nominal:=_normal_duration(n,"approach")
 n.retreat_debt=float(n.get("retreat_debt",0.))+dt+minf(float(n.progress)*nominal,2.4*dt)

static func _presence_step(n:Dictionary,physical:=false)->void:
 if n.stage=="approach":
  if physical:return
  if n.get("front_guard",false):presence_retreat(n)
  elif n.has("presence_at") and not n.has("presence_again_at") and n.seconds>=float(n.presence_at)+float(n.presence_delay):n.presence_ready=true
 elif n.stage=="carry" and n.get("front_guard",false) and not n.has("sprint_at") and n.seconds>=n.started+PICKUP_S:
  var natural_end:=float(n.started)+_normal_duration(n,"carry")
  if n.seconds<natural_end:
   n.sprint_at=float(n.seconds)
   n.sprint_end=minf(natural_end,float(n.seconds)+ESCAPE_SPRINT)

static func _clear_presence(n:Dictionary)->void:
 for key in ["presence_at","presence_from","presence_delay","presence_ready","presence_again_at","presence_again_from","presence_again_delay","continuous_presence","retreat_debt","withdrawing","conflict_progress"]:n.erase(key)

# Existing explicit game deterrent: not used merely for seeing the guard.
static func _explicit_retreat(n:Dictionary)->bool:
 if not active(n):return false
 if n.schema==2:
  n.flee_leg=n.stage;n.flee_at=n.progress
 n.last="bang"
 _enter(n,"flee")
 return true

static func free_shot(n:Dictionary,hit:bool)->bool:
 if n.get("finished",false) or not active(n):return false
 if not hit:
  if n.stage=="carry" and pickup_phase(n).get("has_contact",false):
   if not n.has("sprint_at"):
    n.sprint_at=float(n.seconds)
    n.sprint_end=minf(float(n.started)+_normal_duration(n,"carry"),float(n.seconds)+ESCAPE_SPRINT)
   return true
  return _explicit_retreat(n)
 if n.schema==2:
  n.flee_leg=n.stage;n.flee_at=n.progress
 n.last="salt_hit"
 Ledger.note_interception(n,"rifle")
 _enter(n,"flee")
 return true

# Exposure: -2 = no scene (legacy replay), -1 = indoors, 0 = open lane,
# 1 = this visitor has an unobstructed encounter with the avatar.
static func tick(n:Dictionary,dt:float,exposure:=-2)->Array:
 var cues=[]
 if not is_finite(dt) or dt<=0 or n.finished or n.get("checkin",{}).get("phase","")=="waiting":return cues
 if n.stage=="quiet" and n.lost>=LOT:n.index=visit_count(n)
 var end_time:=duration(n)
 var until:=minf(end_time,n.seconds+dt)
 # Step on each boundary, not a random chance per frame. A dropped frame
 # cannot charge for the same bag twice or hide a phase from save/replay.
 if exposure!=-2:_physical_presence(n,until-float(n.seconds),exposure)
 while n.seconds<until:
  _presence_step(n,exposure!=-2)
  var boundary:float=_arrival(n) if n.stage=="quiet" else n.started+phase_seconds(n,n.stage)
  var on_presence:bool=exposure==-2 and n.stage=="approach" and n.get("front_guard",false) and not n.has("presence_at") and n.seconds<n.started+_normal_duration(n,"approach")*PRESENCE_THRESHOLD
  if on_presence:boundary=minf(boundary,n.started+_normal_duration(n,"approach")*PRESENCE_THRESHOLD)
  var on_contact:bool=n.stage=="carry" and n.seconds<n.started+CONTACT_S
  if on_contact:boundary=n.started+CONTACT_S
  var on_lift:bool=n.stage=="carry" and n.get("front_guard",false) and not n.has("sprint_at") and n.seconds<n.started+PICKUP_S
  if on_lift:boundary=minf(boundary,n.started+PICKUP_S)
  var on_foot:bool=n.stage=="approach" and visitor_style(n)=="rush" and n.seconds<n.started+.65
  if on_foot:boundary=minf(boundary,n.started+.65)
  boundary=minf(end_time,boundary)
  var sample:=minf(until,boundary)
  n.dogs=maxf(0.0,n.dogs-(sample-n.seconds))
  n.seconds=sample
  if n.stage=="approach":n.progress=approach_progress(n,sample)
  elif n.stage!="quiet":n.progress=(sample-n.started)/phase_seconds(n,n.stage)
  if sample<boundary:break
  if sample>=end_time:
   n.finished=true;n.index=visit_count(n);_clear_presence(n);_enter(n,"end");cues.append("morning");break
  if on_contact:
   if visitor_style(n)=="steady":cues.append("grab")
   continue
  if on_lift and sample>=n.started+PICKUP_S:
   _presence_step(n)
   continue
  if on_presence and sample>=n.started+_normal_duration(n,"approach")*PRESENCE_THRESHOLD:
   presence_retreat(n)
   if not on_foot or sample<n.started+.65:continue
  if on_foot and sample>=n.started+.65:
   cues.append("warning")
   continue
  match n.stage:
   "quiet":
    if n.has("thief_group") and n.schema==2:
     # Same integer appointment, dispatched once to an independent actor.
     n.thief_group.queue.append({"id":int(n.index),"row":n.raids[n.index].duplicate(),"radio":false})
     n.index+=1;_enter(n,"quiet")
     continue
    _enter(n,"approach");n.last="";n.current_bag=next_bag(n)
   "approach":n.erase("presence_ready");_enter(n,"carry")
   "carry":
    if register_loss(n,int(n.get("current_bag",next_bag(n)))):cues.append("loss")
    n.last="loss";_enter(n,"escaped")
   "flee","escaped":
    if n.last in ["salt_miss","dogs_miss"] and register_loss(n,int(n.get("current_bag",next_bag(n)))):cues.append("loss")
    n.erase("sprint_at");n.erase("sprint_end")
    _clear_presence(n)
    n.index+=1;n.erase("current_bag");n.erase("late_arrival");_enter(n,"quiet")
    if n.index<visit_count(n) and _arrival(n)<=n.seconds:n.late_arrival=float(n.seconds)
    if n.lost>=LOT:n.index=visit_count(n)
 if not n.finished:_presence_step(n,exposure!=-2)
 return cues

# Validate independent actor saves without loading any scene or introducing a
# dependency cycle. Actor watches are plain original one-visit dictionaries.
static func _valid_thief_group(n:Dictionary)->bool:
 var base:=actor_base(n)
 var g:Variant=n.get("thief_group")
 if not g is Dictionary or g.get("schema")!=1:return false
 if not g.get("last") is float or not is_finite(g.last) or g.last<0. or g.last>n.seconds:return false
 if not g.get("dog_due") is float or not is_finite(g.dog_due) or g.dog_due<0.:return false
 if not g.get("dog_id") is int or g.dog_id< -1 or g.dog_id>=base+5:return false
 if not g.get("queue") is Array or g.queue.size()>base+5 or not g.get("actors") is Array or g.actors.size()>5:return false
 if g.has("catalog"):
  if g.catalog!=2 or not g.get("scout_plan") is Array or g.scout_plan.size()>4 or not g.get("scout_index") is int or g.scout_index<0 or g.scout_index>g.scout_plan.size():return false
  var prior_scout:=0
  for due in g.scout_plan:
   if not due is int or due<OPEN_GRACE or due<=prior_scout or due>int(duration(n))-38:return false
   prior_scout=due
 var ids:={};var slots:={};var bags:={}
 for entry:Variant in g.queue:
  if not entry is Dictionary or not entry.get("id") is int or not entry.get("radio") is bool or ids.has(entry.id):return false
  if entry.id<0 or entry.id>=base+5 or (entry.radio != (entry.id>=base)):return false
  if entry.has("force_direct") and not entry.force_direct is bool:return false
  if not _valid_plan([entry.get("row",[])],duration(n)):return false
  if not entry.radio and (entry.id>=n.index or entry.id>=visit_count(n) or entry.row!=n.raids[entry.id]):return false
  ids[entry.id]=true
 for row:Variant in g.actors:
  if not row is Dictionary or not row.get("id") is int or not row.get("radio") is bool or ids.has(row.id):return false
  var scout:bool=row.get("role","steal")=="observe_only"
  if row.get("role","steal") not in ["steal","observe_only"]:return false
  if scout:
   var special:bool=row.get("coordinator",false)==true and row.get("scene_role","") in ["coordinator","saboteur"]
   if g.get("catalog",1)!=2 or row.radio:return false
   if special:
    if row.id!=(base+9 if row.scene_role=="coordinator" else base+10) or not n.get("coordinated_incident") is Dictionary or n.coordinated_incident.get("schema")!=1:return false
   elif row.id<base+5 or row.id>=base+5+int(g.scout_index) or row.has("scene_role") or row.has("coordinator"):return false
   if row.get("recorded",false) or row.get("bag")!=-1 or not row.get("route") is int or row.route<25:return false
   for key in ["exit_progress","exit_origin"]:
    if not row.get(key) is float or not is_finite(row[key]) or row[key]<0. or row[key]>1.:return false
  else:
   if row.id<0 or row.id>=base+5 or (row.radio != (row.id>=base)):return false
   if not row.radio and (row.id>=n.index or row.id>=visit_count(n)):return false
  ids[row.id]=true
  if not row.get("slot") is int or row.slot<0 or row.slot>=5 or slots.has(row.slot):return false
  slots[row.slot]=true
  if not row.get("bag") is int:return false
  if not scout:
   if row.bag<0 or row.bag>=LOT or bags.has(row.bag):return false
   bags[row.bag]=true
  if not row.get("route") is int or row.route< -1 or row.route>255:return false
  if not row.get("recorded") is bool or row.get("mode") not in ["travel","hide","retreat","look","depart"]:return false
  if not row.get("watch") is Dictionary or row.watch.has("thief_group") or not valid(row.watch,true):return false
  # Per-actor route clocks are virtual: waiting freezes them, moving
  # along a physical jump can advance them faster than the shift clock.
  # The nested watch validator bounds them independently.
  if row.watch.schema!=2 or row.watch.raids.size()!=1:return false
  if row.watch.has("continuous_presence") and not row.watch.continuous_presence is bool:return false
  for key in ["retreat_to","ready_at","done_at"]:
   if not row.get(key) is float or not is_finite(row[key]):return false
  if row.retreat_to<0. or row.retreat_to>1. or not row.get("landings") is int or row.landings<0:return false
  if row.has("pending_scare") and not row.pending_scare is bool:return false
  if row.has("scared") and (not scout or not row.scared is bool):return false
  if row.get("mode")=="depart" and not scout:return false
  if row.has("look_seen"):
   if not row.look_seen is Array or row.look_seen.size()>64:return false
   var looked:={}
   for checkpoint in row.look_seen:
    if not checkpoint is int or checkpoint<1 or checkpoint>255 or looked.has(checkpoint):return false
    looked[checkpoint]=true
  if row.get("mode")=="look":
   if not row.get("look_started") is float or not is_finite(row.look_started) or row.look_started<0. or row.look_started>n.seconds or row.ready_at<row.look_started or row.ready_at>row.look_started+25.00001:return false
   if row.get("look_pose") not in ["hide","look","bin","peek_upside_down"]:return false
 return true

# The coordination incident is new optional save data. Older watches remain
# valid without it; malformed state cannot be restored as a phantom encounter.
static func _valid_coordinated_incident(n:Dictionary)->bool:
 var v:Variant=n.get("coordinated_incident")
 if not v is Dictionary or v.get("schema")!=1:return false
 if not v.get("event_id") is String or v.event_id.is_empty() or v.event_id.length()>96:return false
 if v.get("phase") not in ["pending","scout","signal","averted","saboteur_pending","saboteur","wave_wait","done"]:return false
 for key:String in ["started","due","last_eval","hold","deadline","signal_window","flashlight_hold"]:
  if not v.get(key) is float or not is_finite(v[key]) or v[key]<0.:return false
 if v.started>n.seconds or v.last_eval>n.seconds or v.due>duration(n) or v.deadline>duration(n)+120.:return false
 if not v.get("wave_count") is int or v.wave_count<2 or v.wave_count>4:return false
 if v.signal_window<4. or v.signal_window>24. or v.flashlight_hold<.5 or v.flashlight_hold>4. or v.flashlight_hold>=v.signal_window or v.hold>5.:return false
 if not v.get("scout_route") is int or (v.scout_route!=-1 and not (v.scout_route>=25 and v.scout_route<50) and not (v.scout_route>=240 and v.scout_route<=245)):return false
 if v.get("saboteur_route") not in [-1,255] or not v.get("saboteur_route") is int:return false
 if not v.get("radio_sent") is bool or not v.get("wave_dispatched") is bool:return false
 if not v.get("reserved_visits") is Array or v.reserved_visits.size()>v.wave_count:return false
 var previous:=-1
 for id:Variant in v.reserved_visits:
  if not id is int or id<=previous or id>=visit_count(n):return false
  previous=id
 if v.phase in ["saboteur_pending","saboteur","wave_wait"] and v.reserved_visits.size()!=v.wave_count:return false
 if not v.get("pending_events") is Array or v.pending_events.size()>1:return false
 for event:Variant in v.pending_events:
  if not event is Dictionary or event.get("kind")!="coordinator" or not event.get("id") is String:return false
 return true

static func valid(n:Variant,allow_end:=false)->bool:
 if not n is Dictionary or n.get("schema") not in [1,2]:return false
 if n.has("span") and (n.has("checkin") or not ShiftPolicy.accepts(n.span)):return false
 if n.get("clock_profile",0) not in [0,CLOCK_PROFILE,ShiftPolicy.FIXED_CLOCK_PROFILE]:return false
 if n.get("clock_profile",0)==ShiftPolicy.FIXED_CLOCK_PROFILE and not n.has("checkin"):return false
 if n.has(ShiftPolicy.POLICY_KEY) and (not n[ShiftPolicy.POLICY_KEY] is int or not ShiftPolicy.authored(n) or not n.has("checkin")):return false
 if n.schema==2 and not _valid_plan(n.get("raids"),duration(n)):return false
 for key in ["index","lost","seed"]:
  if not n.get(key) is int:return false
 if n.index<0 or n.index>visit_count(n) or n.lost<0 or n.lost>LOT:return false
 for key in ["seconds","started","dogs","progress"]:
  if not n.get(key) is float or not is_finite(n[key]) or n[key]<0:return false
 var end_time:=duration(n)
 if n.seconds>end_time or n.started>n.seconds or n.dogs>COOLDOWN or n.progress>1:return false
 if n.has("checkin"):
  var gate:Variant=n.checkin
  if not gate is Dictionary or gate.get("phase") not in ["waiting","active","finished"] or not ShiftPolicy.accepts(gate.get("duration")) or gate.get("cost")!=0:return false
  if gate.phase=="waiting" and (n.seconds!=0. or n.index!=0 or n.lost!=0 or n.finished):return false
  if gate.phase=="finished" and not n.finished:return false
 if n.has("enemy_director") and not Director.valid(n.enemy_director):return false
 if n.has(DayDirector.KEY) and (not DayDirector.valid(n[DayDirector.KEY]) or float(n[DayDirector.KEY].span)!=duration(n)):return false
 if n.has("weather_script") and not ScriptedWeather.valid(n.weather_script,duration(n)):return false
 if n.has("chatter_suppressed"):
  if not n.chatter_suppressed is Array or n.chatter_suppressed.size()>2:return false
  for stamp:Variant in n.chatter_suppressed:
   if not stamp is int or stamp<0 or float(stamp)>duration(n):return false
 if n.has("coordinated_incident") and not _valid_coordinated_incident(n):return false
 if n.has("thief_group") and not _valid_thief_group(n):return false
 if n.has("solved_deal") and not n.solved_deal is bool:return false
 if n.has(Ledger.KEY):
  if not n.has("checkin") or not Ledger.valid(n):return false
  if (n.checkin.phase=="finished") != (n[Ledger.KEY].checkout in ["dialing","ringing","answered","receipt"]):return false
 if not n.get("outside") is bool or not n.get("finished") is bool:return false
 if n.get("last") not in ["","dogs","dogs_miss","bang","loss","salt_hit","salt_miss"] or not n.get("stage") is String:return false
 if n.has("sack_mask"):
  if not n.sack_mask is int or n.sack_mask<0 or n.sack_mask>=(1<<LOT) or LOT-spares(n).size()!=n.lost:return false
 if n.has("current_bag") and (not n.current_bag is int or n.current_bag<0 or n.current_bag>=LOT):return false
 var radio:Variant=n.get("radio",{})
 var radio_losses:Variant=radio.get("lost",0) if radio is Dictionary else -1
 if not radio_losses is int or radio_losses<0 or radio_losses>n.lost:return false
 # Infestation can destroy sacks independently of thief appointments. Only
 # unique recorded sacks already marked lost count toward this allowance.
 var raccoon_losses:=0
 var infestation:Variant=n.get("raccoons",{})
 if infestation is Dictionary and infestation.has("destroyed_sacks"):
  var destroyed:Variant=infestation.destroyed_sacks
  if not destroyed is Array or destroyed.size()>LOT:return false
  var counted:=0
  for id in destroyed:
   if not id is int or id<0 or id>=LOT:return false
   var bit:=1<<int(id)
   if (counted&bit)!=0 or (sack_mask(n)&bit)==0:return false
   counted|=bit
   raccoon_losses+=1
 if radio_losses+raccoon_losses>n.lost:return false
 if n.lost-radio_losses-raccoon_losses>n.index+int(n.stage=="escaped"):return false
 if n.has("reload_until") and (not n.reload_until is float or not is_finite(n.reload_until) or n.reload_until<0. or n.reload_until>minf(end_time,n.seconds)+RELOAD_S):return false
 if n.has("late_arrival") and (not n.late_arrival is float or not is_finite(n.late_arrival) or n.late_arrival<0. or n.late_arrival>n.seconds):return false
 if n.has("retreat_debt") and (not n.retreat_debt is float or not is_finite(n.retreat_debt) or n.retreat_debt<0. or n.retreat_debt>duration(n)+.0001):return false
 if n.has("withdrawing") and (not n.withdrawing is bool or not n.has("retreat_debt") or not n.has("conflict_progress")):return false
 if n.has("conflict_progress") and (not n.conflict_progress is float or not is_finite(n.conflict_progress) or n.conflict_progress<0. or n.conflict_progress>1.):return false
 if n.has("continuous_presence") and not n.continuous_presence is bool:return false
 if n.has("presence_at") or n.has("presence_from") or n.has("presence_delay"):
  if n.index>=visit_count(n) or n.stage not in ["approach","carry","flee","escaped"]:return false
  for key in ["presence_at","presence_from","presence_delay"]:
   if not n.get(key) is float or not is_finite(n[key]):return false
  var nominal:=_normal_duration(n,"approach")
  if n.presence_delay<2.2-.00001 or n.presence_delay>3.6+.00001 or n.presence_from<PRESENCE_THRESHOLD-.00001 or n.presence_from>=.97:return false
  if n.presence_at>n.seconds or absf(n.presence_at-(_arrival(n)+n.presence_from*nominal))>.00001:return false
 if n.has("presence_ready") and (not n.has("presence_at") or n.has("presence_again_at") or not n.presence_ready is bool):return false
 if n.has("presence_again_at") or n.has("presence_again_from") or n.has("presence_again_delay"):
  if not n.has("presence_at") or n.index>=visit_count(n) or n.stage not in ["approach","carry","flee","escaped"]:return false
  for key in ["presence_again_at","presence_again_from","presence_again_delay"]:
   if not n.get(key) is float or not is_finite(n[key]):return false
  if n.presence_again_delay<.8-.00001 or n.presence_again_delay>1.2+.00001 or _presence_delay(n)>PRESENCE_MAX_DELAY+.00001:return false
  if n.presence_again_from<PRESENCE_THRESHOLD-.00001 or n.presence_again_from>=.97 or n.presence_again_at<float(n.presence_at)+float(n.presence_delay)-.00001:return false
  if n.presence_again_at>n.seconds or absf(n.presence_again_at-(_arrival(n)+float(n.presence_delay)+n.presence_again_from*_normal_duration(n,"approach")))>.00001:return false
 if n.has("sprint_at") or n.has("sprint_end"):
  if n.index>=visit_count(n) or n.stage not in ["carry","flee","escaped"]:return false
  if not n.get("sprint_at") is float or not n.get("sprint_end") is float:return false
  var carry_start:=_arrival(n)+phase_seconds(n,"approach")
  if not is_finite(n.sprint_at) or not is_finite(n.sprint_end) or n.sprint_at<carry_start+CONTACT_S or n.sprint_at>n.seconds or n.sprint_end<=n.sprint_at or n.sprint_end>minf(carry_start+_normal_duration(n,"carry"),n.sprint_at+ESCAPE_SPRINT):return false
 if n.has("dog_wait_visit") and (not n.dog_wait_visit is int or n.dog_wait_visit< -1 or n.dog_wait_visit>n.index):return false
 if n.has("dog_wait_at") and (not n.dog_wait_at is float or not is_finite(n.dog_wait_at) or n.dog_wait_at<0. or n.dog_wait_at>end_time+2.):return false
 if n.finished:return allow_end and n.seconds==end_time and n.index==visit_count(n) and n.stage=="end"
 if n.seconds>=end_time:return false
 if n.stage=="quiet":return n.seconds<_arrival(n) or (n.has("late_arrival") and n.seconds==_arrival(n))
 if not LENGTH.has(n.stage) or n.index>=visit_count(n) or n.seconds>=n.started+phase_seconds(n,n.stage):return false
 if n.started<_arrival(n) or n.started>_arrival(n)+phase_seconds(n,"approach")+phase_seconds(n,"carry"):return false
 if n.stage=="approach" and n.started!=_arrival(n):return false
 if n.stage=="carry" and n.started!=_arrival(n)+phase_seconds(n,"approach"):return false
 if n.stage=="escaped" and n.last!="loss":return false
 if n.stage=="flee":
  if n.last not in ["dogs","dogs_miss","bang","salt_hit","salt_miss"]:return false
  if n.schema==2 and (n.get("flee_leg") not in ["approach","carry"] or not n.get("flee_at") is float or not is_finite(n.flee_at) or n.flee_at<0.0 or n.flee_at>1.0):return false
 return true
