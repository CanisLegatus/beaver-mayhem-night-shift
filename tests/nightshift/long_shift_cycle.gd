extends SceneTree
const Clock=preload("res://scripts/jobs/guard_shift_policy.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Config=preload("res://scripts/nightshift/day_config.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Director=preload("res://scripts/nightshift/day_director.gd")
const E=preload("res://scripts/nightshift/enemy_director.gd")
const P=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const R=preload("res://scripts/jobs/guard_radio_wave.gd")
const G=preload("res://scripts/jobs/guard_raid_group.gd")
const Inc=preload("res://scripts/jobs/guard_coordinated_incident.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
var passed:=0
var failed:=0
func ck(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL long shift ",label)
func _initialize()->void:
 for minutes:int in [1,2,3,5,10,12,14,20,24,25,31,60,240,1000,1440]:
  var span:=minutes*60.
  ck(Config.valid_duration(minutes) and Clock.accepts(span),"arbitrary duration "+str(minutes))
  for seed_value:int in range(32):
   var n:=Watch.create_shift(0,seed_value,span).night as Dictionary
   ck(Watch.valid(n) and Watch.duration(n)==span,"valid budget at %d/%d"%[minutes,seed_value])
   var budget:=Watch.shift_budget(seed_value,span)
   ck(n.raids.size()+n.radio_quota==budget.total and n.radio_quota<=5,"budget kept")
   R.attach(n)
   ck((n.radio_quota==0 and n.radio.is_empty()) or (n.radio_quota>0 and not n.radio.is_empty() and R.valid(n.radio,0.,span)),"reserved wave exists")
  var n:=Watch.create_shift(0,42,span).night as Dictionary
  ck(Watch.actor_base(n)>=n.raids.size() and Inc.scout_id(n)==Watch.actor_base(n)+9 and Inc.visitor_id(n)==Watch.actor_base(n)+10,"noncolliding identities")
  CheckIn.begin(n.checkin,func():return 250,func(_delta):return false)
  Watch.tick(n,span-.25)
  var restored:Dictionary=bytes_to_var(var_to_bytes(n))
  ck(Watch.valid(restored,true) and Watch.duration(restored)==span and not restored.finished,"late serialized clock "+str(minutes))
  Watch.tick(restored,.25)
  ck(restored.finished and restored.seconds==span and Watch.valid(restored,true),"exact completed long/short watch")
 var span:=60000.
 var profile:=Clock.FIXED_CLOCK_PROFILE
 var day:=Watch.create_shift(0,777,span).night as Dictionary
 day.campaign=Campaign.create(3)
 var plan:=Director.ensure(day,{"calls":[{"id":"second_night","time":"02:00","cycle":1,"caller":"Палыч","text":"Контроль."}],"weather":{"mode":"scripted","initial":"clear","changes":[{"time":"12:00","cycle":2,"state":"rain"}]}})
 ck(Director.valid(plan) and Watch.valid(day) and Watch.actor_base(day)==1000 and day.raids.size()>24,"actual 1000-minute authored chapter valid")
 ck(plan.events[0].at==Clock.at_clock("02:00",span,profile,1) and E.events_of(day,"observer")[0].at==681,"first observer and second-night call kept")
 ck(day.weather_script.changes[0].seconds==Clock.at_clock("12:00",span,profile,2),"daytime weather at third cycle")
 for i in [0,1,10,41]:
  var offset:=float(i)*Clock.DAY_SECONDS
  ck(Clock.clock_at(offset,span,profile)=="20:00" and Clock.clock_at(offset+840.,span,profile)=="09:00","exact night/day boundary cycle "+str(i))
  ck(Clock.clock_at(offset+960.,span,profile)=="11:12","daytime progression cycle "+str(i))
  if i<41:ck(Clock.clock_at(offset+1440.,span,profile)=="20:00","next evening without stretching")
 for at in [0.,84.,151.2,655.2,680.4,839.5,840.]:
  ck(Clock.civil_fraction(at,span,profile)==Clock.civil_fraction(at,840.,Clock.CLOCK_PROFILE),"standard-night exact clock parity")
 ck(Clock.clock_at(60000.,span,profile)=="11:12" and Watch.end_clock(day)=="11:12","1000 minutes = 41 cycles plus 16 minutes")
 ck(Watch.countdown_text(day).contains("16:40:00"),"large countdown hours")
 # Complete ordinary appointment IDs above 24 via existing physical group queue.
 var queued:=Watch.create_shift(0,777,span).night as Dictionary
 queued.campaign=Campaign.create(1);Director.ensure(queued);G.attach(queued)
 CheckIn.begin(queued.checkin,func():return 250,func(_delta):return false)
 Watch.tick(queued,float(queued.raids[30][0]))
 ck(queued.thief_group.queue.any(func(x):return x.id==30 and not x.radio) and Watch.valid(queued,true),"ordinary ordinal 30 is not old radio namespace")
 R.attach(queued)
 var copy:Dictionary=bytes_to_var(var_to_bytes(queued))
 ck(Watch.valid(copy,true) and copy.thief_group.queue==queued.thief_group.queue,"long queued actor IDs survive save")
 # Exercise the production group-managed dispatch, not merely the numeric
 # base. Ordinary IDs beyond 24 coexist with the supplemental wave.
 var wave:Dictionary={}
 for seed_value:int in range(32):
  var candidate:=Watch.create_shift(0,seed_value,span).night as Dictionary
  if candidate.radio_quota>0:wave=candidate;break
 ck(not wave.is_empty(),"long watch with reserved radio wave found")
 if not wave.is_empty():
  wave.campaign=Campaign.create(1);Director.ensure(wave);G.attach(wave);R.attach(wave)
  CheckIn.begin(wave.checkin,func():return 250,func(_delta):return false)
  Watch.tick(wave,wave.radio.warn_at);R.step(wave)
  Watch.tick(wave,wave.radio.begin-wave.seconds);R.step(wave)
  var radios:Array=wave.thief_group.queue.filter(func(x):return x.radio)
  ck(radios.size()==wave.radio_quota and radios.all(func(x):return x.id>=1000 and x.id<1005) and Watch.valid(wave,true),"real group-managed radio namespace at 1000 minutes")
  ck(Watch.valid(bytes_to_var(var_to_bytes(wave)),true),"group radio IDs restore after disk-shaped serialization")
 G.attach(day)
 CheckIn.begin(day.checkin,func():return 250,func(_delta):return false)
 Watch.tick(day,float(day.thief_group.scout_plan[0]))
 var route:=E.route_index("north_tenement_rooftop_silhouette","observer")
 G._spawn_observer(day,day.thief_group,0,route,day.thief_group.scout_plan[0])
 ck(day.thief_group.actors[0].id==1005 and Watch.valid(day,true),"actual neighboring roof observer has separate long-watch ID")
 var rain:=Weather.cycle_forecast(19,span)
 ck(rain.cycles.size()==42 and rain==Weather.cycle_forecast(19,span),"deterministic forecast per civil cycle")
 for i in 42:
  var local:=200.
  var at:=float(i)*1440.+local
  ck(Weather.snapshot(rain,at).x==Weather.snapshot(rain.cycles[i],local).x,"weather advances with cycle")
 # Old 24-minute stretch saves retain their original 09:00 endpoint.
 ck(Clock.clock_at(1440.,1440.,Clock.CLOCK_PROFILE)=="09:00","legacy stretched clock preserved")
 print("LONG_SHIFT_CYCLE ",passed,"/",passed+failed,"; 1000-min ordinary raids=",day.raids.size()," radio=",day.radio_quota)
 quit(int(failed>0))
