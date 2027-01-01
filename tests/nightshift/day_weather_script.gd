extends SceneTree
# Frozen weather is sampled by the real guard scene after Continue, including
# non-linear civil time, seek/reload, first-use resource lifetime and warmup.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Plan=preload("res://scripts/jobs/guard_weather_script.gd")
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
const Policy=preload("res://scripts/jobs/guard_shift_policy.gd")
var passed:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 if ok:passed+=1;print("PASS scripted weather: ",label)
 else:failed+=1;printerr("FAIL scripted weather: ",label)
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func frames(n:=3)->void:
 for i in n:await process_frame
func tap(button:Control)->void:
 if not is_instance_valid(button):return
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.index=0;event.pressed=pressed
  root.push_input(event,true);await process_frame
 await frames()
func legacy(seed_value:int,span:float)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/weather/v1",seed_value])
 var mood:=rng.randi_range(0,99)
 if mood<38:return {"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 var stretch:=Policy.weather_ratio(span)
 var start:=rng.randf_range(38.,308.)*stretch
 var end:=minf(699.*stretch,start+rng.randf_range(154.,330.)*stretch)
 var kind:="rain" if mood<73 else "storm"
 var strikes:Array[float]=[]
 if kind=="storm":
  var t:=start+rng.randf_range(12.,27.)*stretch
  while t<end-10.*stretch:
   strikes.append(t);t+=rng.randf_range(29.,61.)*stretch
 return {"kind":kind,"start":start,"end":end,"strikes":strikes}
func inspect_at(t,seconds:float)->Vector4:
 t.night.seconds=seconds
 t.weather.observe(seconds)
 t._refresh_environment()
 return Vector4(t.weather.rain,t.weather.rumble,t.weather.flash,float(t.weather.strike))
func run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var shift:=Watch.create_shift(0,4321)
 var span:=Watch.duration(shift.night)
 var profile:=int(shift.night.get("clock_profile",0))
 var midnight:=Watch.active_seconds_at_minutes(240.,span,profile)
 var two:=Watch.active_seconds_at_minutes(360.,span,profile)
 var five:=Watch.active_seconds_at_minutes(540.,span,profile)
 var script:Dictionary={"mode":"scripted","initial":"clear","changes":[{"seconds":midnight,"state":"rain"},{"seconds":two,"state":"storm"},{"seconds":five,"state":"clear"}]}
 check(Plan.valid(script,span),"valid schedule")
 check(not Plan.valid({"mode":"scripted","initial":"snow","changes":[]},span),"unknown initial rejected")
 check(not Plan.valid({"mode":"scripted","initial":"clear","changes":[{"seconds":1.,"state":"snow"}]},span),"unknown transition rejected")
 check(not Plan.valid({"mode":"scripted","initial":"clear","changes":[{"seconds":-1.,"state":"rain"}]},span),"negative time rejected")
 check(not Plan.valid({"mode":"scripted","initial":"clear","changes":[{"seconds":span,"state":"rain"}]},span),"out-of-shift time rejected")
 check(not Plan.valid({"mode":"scripted","initial":"clear","changes":[{"seconds":NAN,"state":"rain"}]},span),"nonfinite time rejected")
 check(not Plan.valid({"mode":"scripted","initial":"clear","changes":[{"seconds":two,"state":"rain"},{"seconds":midnight,"state":"clear"}]},span),"unsorted changes rejected")
 check(not Plan.valid({"mode":"scripted","initial":"clear","changes":[{"seconds":two,"state":"rain"},{"seconds":two,"state":"clear"}]},span),"duplicate timestamp rejected")
 var parity:=true
 for d in Policy.LEGACY_TEST_SPANS:
  for seed_value in range(100):
   if Weather.forecast(seed_value,d)!=legacy(seed_value,d):parity=false
 check(parity,"%d random forecasts identical across supported durations"%(Policy.LEGACY_TEST_SPANS.size()*100))
 var compiled:=Plan.compile(script,span,4321,Policy.weather_ratio(span))
 check(compiled==Plan.compile(script,span,4321,Policy.weather_ratio(span)),"same seed and frozen script deterministic")
 check(Plan.kind(compiled,midnight-.001)=="clear" and Plan.kind(compiled,midnight)=="rain","exact midnight state boundary")
 check(Plan.kind(compiled,two-.001)=="rain" and Plan.kind(compiled,two)=="storm","exact storm boundary")
 check(Plan.kind(compiled,five-.001)=="storm" and Plan.kind(compiled,five)=="clear","exact dry boundary")
 check(Plan.rain(compiled,midnight)==0. and is_equal_approx(Plan.rain(compiled,midnight+12.),.71),"rain ramps after event using existing intensity")
 check(is_equal_approx(Plan.wet(compiled,five),1.) and is_zero_approx(Plan.wet(compiled,five+40.)),"wet surfaces remain then dry")
 check(compiled.strikes.size()>0 and compiled.strikes.all(func(t):return t>=two and t<five),"thunder strikes only within storm")
 var initial:=Plan.compile({"mode":"scripted","initial":"rain","changes":[]},span,4321,Policy.weather_ratio(span))
 check(is_equal_approx(Plan.rain(initial,0.),.71) and is_equal_approx(Plan.wet(initial,0.),1.),"initial wet state immediately present")
 var save_path:="user://weather-day-proof-%d.dat"%Time.get_ticks_usec()
 var game=load("res://scenes/main.tscn").instantiate();game.save_path=save_path;root.add_child(game)
 await frames()
 game.shift=shift;game.shift.night[Campaign.KEY]=Campaign.create(1)
 game.shift.night.weather_script=script.duplicate(true)
 Loan.prepare(game.shift.night,game.inventory,game.card_games)
 game.show_menu();await frames()
 await tap(game.menu.find_child("Continue",true,false))
 if not await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table)):
  check(false,"real Continue entered guard");quit(1);return
 var t=game.table
 var weather=t.weather
 check(weather.plan.get("scripted",false) and weather.plan.kind=="storm","real guard uses scripted plan and prewarm strongest")
 check(is_instance_valid(weather.drops) and is_instance_valid(weather.lightning),"future rain/storm resources already allocated")
 var node_ids:Array[int]=[weather.drops.get_instance_id(),weather.wet.get_instance_id(),weather.lightning.get_instance_id()]
 var dry:=inspect_at(t,midnight-.001)
 check(Watch.clock(t.night)=="23:59" and weather.cloud_kind()=="clear" and dry.x==0. and not weather.drops.visible,"real dry before midnight")
 var boundary:=inspect_at(t,midnight)
 check(Watch.clock(t.night)=="00:00" and weather.cloud_kind()=="rain" and boundary.x==0.,"real exact midnight state using existing clock")
 var wet:=inspect_at(t,midnight+30.)
 check(weather.drops.visible and weather.wet.visible and wet.x>.7 and weather.last_surface_damp>.99,"real rain and wetness projected into scene")
 var storm:=inspect_at(t,two+30.)
 check(weather.cloud_kind()=="storm" and storm.x>.99 and weather.drops.visible,"real storm intensity")
 var thunder_at:float=weather.plan.strikes[0]
 var flash:=inspect_at(t,thunder_at)
 check(flash.z>.60 and weather.lightning.visible and int(flash.w)==0,"actual lightning uses original thunder strike index")
 var audible:=inspect_at(t,thunder_at+1.)
 check(audible.y>.1 and int(audible.w)==0,"actual rumble after sound travel")
 var dry_tail:=inspect_at(t,five+20.)
 check(not weather.drops.visible and weather.wet.visible and weather.last_surface_damp>0. and weather.cloud_kind()=="clear","real wet tail after rain ends")
 inspect_at(t,five+40.)
 check(not weather.drops.visible and not weather.wet.visible and is_zero_approx(weather.last_surface_damp),"real scene dry after tail")
 check(node_ids==[weather.drops.get_instance_id(),weather.wet.get_instance_id(),weather.lightning.get_instance_id()],"all transition resources reused")
 var saved:Dictionary=weather.begin_render_warmup()
 check(not saved.is_empty() and weather.cloud_kind()=="storm","dry arrival warms strongest future storm")
 weather.end_render_warmup(saved)
 check(not weather.drops.visible and not weather.wet.visible and weather.cloud_kind()=="clear","warmup restores real dry scene")
 var resume_at:=two+20.
 # Restore a real active shift through the production save validator, not
 # just a manually advanced waiting clock. Tick the existing watch model.
 t.night.seconds=0.
 check(CheckIn.begin(t.night.checkin,func():return 0,func(_delta):return false),"existing check-in model activated")
 Watch.tick(t.night,resume_at)
 var before:=inspect_at(t,resume_at)
 var original_plan:Dictionary=weather.plan.duplicate(true)
 game.show_menu();await frames()
 check(Watch.valid(game.shift.night,true),"mid-shift watch validates for disk restore")
 game.saving_allowed=true;game.save_local();game.saving_allowed=false
 check(FileAccess.file_exists(save_path),"production save written")
 game.shift={};game.restore_local()
 check(not game.shift.is_empty() and game.shift.night.weather_script==script,"production disk restore retained frozen schedule")
 game.show_menu();await frames()
 await tap(game.menu.find_child("Continue",true,false))
 if not await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table)):
  check(false,"real resumed guard");quit(1);return
 t=game.table;weather=t.weather
 var after:=inspect_at(t,resume_at)
 check(weather.plan==original_plan and after==before and weather.cloud_kind()=="storm","mid-shift serialization/resume yields same plan and weather")
 game.saving_allowed=false;game.queue_free();await frames()
 DirAccess.remove_absolute(save_path)
 print("DAY_WEATHER_SCRIPT ",passed," passed, ",failed," failed")
 quit(0 if failed==0 else 1)
