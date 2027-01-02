extends SceneTree
## Exercise real duration-authoring boundaries, seeded budget, actual civil
## appointments, weather, raccoons, late radio and existing save compatibility.
const Config=preload("res://scripts/nightshift/day_config.gd")
const Clock=preload("res://scripts/jobs/guard_shift_policy.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Director=preload("res://scripts/nightshift/day_director.gd")
const Enemy=preload("res://scripts/nightshift/enemy_director.gd")
const Profiles=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Raccoons=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Attention=preload("res://scripts/jobs/guard_attention.gd")
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
var checks:=0
var failed:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL day duration: ",label)
func _initialize()->void:
 for day:int in Config.DAYS:
  ck(Config.duration_seconds(day)==840. and Config.valid_duration(Config.for_day(day).duration_minutes),"current day %d remains 14 minutes"%day)
 for bad:Variant in [0,-12,1441,14.5,14.0,"20",true,null]:
  ck(not Config.valid_duration(bad) and Config.duration_for({1:{"duration_minutes":bad}},1)<0.,"reject invalid authored duration "+str(bad))
 ck(Config.duration_for({1:{}},1)==840. and Config.duration_for({},1)<0.,"default and missing day validation")
 var registry:=Config.DAYS.duplicate(true)
 registry[3].duration_minutes=20
 ck(Config.duration_for(registry,3)==1200. and Config.duration_for(registry,2)==840.,"independent day config override")
 # Existing 12/16-minute saves never inherit the new shorter default windows.
 for span:float in [720.,960.,1440.]:
  var old:=Watch.create_shift(0,11).night as Dictionary
  old.checkin.duration=span
  old.raids=[[150,3,4,0,0,0,0]]
  ck(Watch.valid(old) and not Clock.authored(old) and Clock.duration(old)==span,"legacy duration retained")
  ck(Clock.default_event_time(180.,span)==180 and Clock.fatigue_ratio(old)==(1.5 if span==1440. else 1.),"legacy lazy timing unchanged")
 var old_raccoons:=Raccoons.seed_state(14,0,-1.,1440.)
 var saw_four:=false
 for minutes:int in [12,13,14,15,16,17,18,19,20,21,22,23,24]:
  var span:=float(minutes)*60.
  var total:=0
  for seed_value:int in range(256):
   var n:=Watch.create_shift(0,seed_value,span).night as Dictionary
   var budget:=Watch.shift_budget(seed_value,span)
   var old:=Watch.shift_budget(seed_value,1440.)
   ck(Watch.valid(n) and Clock.duration(n)==span and n.raids.size()+n.radio_quota==budget.total and budget.total==maxi(2,roundi(old.total*span/1440.)),"valid proportional budget %d/%d"%[minutes,seed_value])
   Radio.attach(n)
   ck((n.radio_quota==0 and n.radio.is_empty()) or (n.radio_quota>0 and not n.radio.is_empty() and Radio.valid(n.radio,0.,span) and n.radio.wanted==n.radio_quota),"radio quota matches reserved wave %d/%d"%[minutes,seed_value])
   if n.radio_quota==4 and not saw_four:
    saw_four=true
    # Isolate the already reserved radio wave so earlier ordinary raids
    # cannot consume its physical sacks before this test reaches the wave.
    n.raids=[]
    ck(CheckIn.begin(n.checkin,func():return 250,func(_delta):return false),"start four-visitor fixture")
    Watch.tick(n,n.radio.warn_at);Radio.step(n)
    Watch.tick(n,n.radio.begin-n.seconds);Radio.step(n)
    ck(n.radio.started and n.radio.actors.size()==4 and Radio.valid(n.radio,n.seconds,span),"actual four-visitor wave casts and validates")
    var restored:Dictionary=bytes_to_var(var_to_bytes(n))
    Radio.attach(restored)
    ck(restored.radio==n.radio and Watch.valid(restored,true),"four live radio actors and duration survive save")
   total+=int(budget.total)
  var n:=Watch.create_shift(0,73,span).night as Dictionary
  n.campaign=Campaign.create(3 if minutes>=14 else 2)
  # A shorter authoring window may not allow the full 02:30 incident.
  # Use an independently timed, compatible day to exercise its clock.
  var plan:=Director.ensure(n,{} if minutes>=14 else {"calls":[{"id":"intro","time":"21:30","text":"Тест"},{"id":"warning","time":"02:00","text":"Тест"}]})
  ck(Director.valid(plan) and Watch.valid(n) and plan.span==span,"compiled real story day at %d minutes"%minutes)
  var observer:=Enemy.events_of(n,"coordinator")
  var due:=Clock.at_clock("02:30",span,n.clock_profile)
  ck((minutes<14 and observer.all(func(e):return not e.guaranteed)) or (minutes>=14 and observer.size()==1 and float(observer[0].at)>=due-.00001 and float(observer[0].at)-due<1.),"02:30 observer appointment rounded forward <1 real second at %d minutes"%minutes)
  for i in [0,1]:
   var stamp:String=["21:30","02:00"][i]
   ck(Watch.clock({"seconds":plan.events[i].at,"span":span,"clock_profile":n.clock_profile})==stamp,"story call keeps HH:MM at %d minutes"%minutes)
  var profile:=Profiles.for_day(3,span,Clock.authored(n))
  ck(profile.policies.coordinator.earliest==roundi(180.*span/1440.),"rare incident window proportionally placed")
  var raccoons:=Raccoons.seed_state(14,0,-1.,span,Clock.authored(n))
  ck(raccoons.start==roundi(old_raccoons.start*span/1440.) and raccoons.count==old_raccoons.count,"same raccoon chance/size, proportional start")
  ck(is_equal_approx(Clock.fatigue_ratio(n),840./960.),"fixed fatigue pace for new campaign")
  var a:=Attention.new();a.setup(n)
  ck(is_equal_approx(a.awake_time,350.*840./960.),"actual attention controller uses duration")
  var weather:=Director.weather_config({"mode":"scripted","initial":"clear","changes":[{"time":"23:30","state":"rain"}]},span,n.clock_profile)
  ck(weather.changes[0].seconds==Clock.at_clock("23:30",span,n.clock_profile),"weather HH:MM unchanged")
  ck(CheckIn.begin(n.checkin,func():return 250,func(_delta):return false),"real check-in")
  Watch.tick(n,span-.25)
  var restored:Dictionary=bytes_to_var(var_to_bytes(n))
  ck(Watch.valid(restored,true) and Clock.duration(restored)==span and Director.ensure(restored)==plan and not restored.finished,"saved plan immutable near the end")
  Watch.tick(restored,.25)
  ck(restored.finished and restored.seconds==span and Watch.clock(restored)==Clock.clock_at(span,span,n.clock_profile) and Watch.valid(restored,true),"exact checkout deadline")
  print("DURATION ",minutes," minutes; mean visitors ",float(total)/256.)
 ck(saw_four,"intermediate duration generated actual four-visitor allocation")
 print("DAY_DURATION ",checks-failed,"/",checks)
 quit(int(failed>0))
