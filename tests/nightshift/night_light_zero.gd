extends SceneTree
const Night=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var t
var game
var checks:=0
var bad:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL NIGHT LIGHT ",msg)
func _test()->void:
 root.size=Vector2i(640,360)
 game=load("res://scenes/main.tscn").instantiate();game.saving_allowed=false;root.add_child(game);current_scene=game
 await process_frame
 game.shift=Night.create_shift(0,13);game.shift.night[Campaign.KEY]=Campaign.create(1)
 game._mount_shift(false);t=game.table
 var deadline:=Time.get_ticks_msec()+180000
 while t.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame
 check(not t.has_meta("guard_warming"),"mounted warmup logic")
 check(Context.checked_in(t),"actual checkin")
 var n:Dictionary=t.night
 n.raids=[];n.radio={};n.chatter=[]
 t.weather.plan.kind="clear";t.weather.plan.start=0.;t.weather.plan.end=0.;t.weather.plan.strikes=[];t.weather.plan.erase("scripted")
 var duration:=Night.duration(n);var profile:=int(n.get("clock_profile",0))
 var zeros:=0;var nonzeros:=0
 var original_shadows:bool=t.sunlight.shadow_enabled
 for i in range(781):
  n.seconds=duration*float(i)/780.
  t.weather.observe(n.seconds);t._refresh_environment()
  var expected:float=(.93*smoothstep(-.833,24.,t.sky.solar_elevation)+.014*t.sky.lunar_fraction*maxf(0.,sin(deg_to_rad(t.sky.lunar_elevation))))*t.sky.direct_transmittance(1. if posmod(int(n.seed),4)!=0 else 0.,0.)
  check(t.sunlight.visible==(expected!=0.),"zero-only visibility "+str(i))
  check(is_equal_approx(t.sunlight.light_energy,expected),"direct energy identical "+str(i))
  check(t.sunlight.shadow_enabled==original_shadows,"no reduction in daylight/moon shadow quality")
  if expected==0.:zeros+=1
  else:nonzeros+=1
 check(zeros>0 and nonzeros>0,"crosses sun/moon visibility boundary")
 print("SUN_SWEEP zero=",zeros," nonzero=",nonzeros)
 print("NIGHT LIGHT ",checks-bad,"/",checks)
 quit(int(bad>0))
