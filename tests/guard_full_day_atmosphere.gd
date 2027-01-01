extends SceneTree
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
const Renderer=preload("res://scripts/atmosphere/renderer.gd")
const Summer=preload("res://scripts/jobs/guard_summer_ephemeris.gd")
const Sound=preload("res://scripts/jobs/guard_sound.gd")
const Windows=preload("res://scripts/jobs/guard_neighborhood_lights.gd")
var total:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,name:String)->void:
 total+=1
 if not ok:failures+=1;printerr("FAIL full day: ",name)
func _test()->void:
 var sky:=GuardSky.new();root.add_child(sky);sky.setup(true,false)
 var legacy:=Renderer.new();root.add_child(legacy);legacy.setup(true)
 var windows:=Windows.new()
 var window:=Windows._material(false,Color("#526873"))
 windows.materials.append(window)
 ck(GuardSky.full_ephemeris.size()==289 and Summer.EPHEMERIS.size()==157,"original sample count plus 132 daylight samples")
 ck(GuardSky.full_ephemeris.back()==Summer.EPHEMERIS[0],"exact cyclic seam data")
 for n in 7801:
  var f:=float(n)/7800.
  var p:=clampf(f,0.,1.)*156.
  var i:=mini(floori(p),155)
  var k:=clampf(p-float(i),0.,1.)
  var a:Array=Summer.EPHEMERIS[i];var b:Array=Summer.EPHEMERIS[i+1]
  var sun:=Renderer._apparent(Renderer._v(a[0]).lerp(Renderer._v(b[0]),k).normalized())
  var moon:=Renderer._apparent(Renderer._v(a[1]).lerp(Renderer._v(b[1]),k).normalized())
  sky.update_reference(f,0.)
  ck(sky.solar_vector==sun and sky.lunar_vector==moon and sky.lunar_fraction==lerpf(a[3],b[3],k),"original Sun/Moon/phase bit-identical")
  ck(GuardSky.summer_sun_angle(f)==rad_to_deg(asin(sun.y)),"original yard darkness source bit-identical")
  var r:Array=a[2];var s:Array=b[2]
  var matrix:=Basis(Renderer._v(r[0]).lerp(Renderer._v(s[0]),k),Renderer._v(r[1]).lerp(Renderer._v(s[1]),k),Renderer._v(r[2]).lerp(Renderer._v(s[2]),k)).orthonormalized()
  if DisplayServer.get_name()!="headless":
   ck(sky.gradient.get_shader_parameter("local_to_equatorial")==matrix.transposed(),"original star orientation unchanged")
  var rainfall:=.27;var seed_value:=123
  var local_variation:=float(posmod(hash(["yard-insects",seed_value]),9))
  var temperature:=20.5+.35*local_variation-6.0*smoothstep(.05,.46,f)*(1.-smoothstep(.65,1.,f))-4.5*rainfall
  var warm:=smoothstep(15.,20.,temperature)
  var elev:=rad_to_deg(asin(sun.y))
  var insects:=(1.-smoothstep(2.,5.,elev))*smoothstep(-10.,-3.,elev)*warm*(1.-smoothstep(.10,.62,rainfall))
  if f>.37:insects*=1.-smoothstep(.37,.45,f)
  var birds:=smoothstep(-6.,1.,elev)*smoothstep(.43,.58,f)
  ck(Sound.phase_mix_fraction(f,rainfall,seed_value)==Vector3(sqrt(insects),sqrt(maxf(0.,1.-insects-birds)),sqrt(birds)),"original audio mix bit-identical")
 # Generic atmosphere renderer still clamps extended time (other professions).
 legacy.update_reference(1.,0.)
 var previous:=legacy.solar_vector
 legacy.update_reference(1.8,0.)
 ck(legacy.solar_vector==previous,"generic default table remains clamped")
 var peak:=0.
 var before_sun:=Vector3.ZERO;var before_moon:=Vector3.ZERO
 for minute in range(780,1441):
  var f:=float(minute)/780.
  sky.update_reference(f,float(minute))
  peak=maxf(peak,sky.solar_elevation)
  ck(GuardSky.solar_darkness(f)==0. and sky.solar_vector.y>0.,"daytime always full natural visibility")
  ck(absf(sky.solar_vector.length()-1.)<.0001 and absf(sky.lunar_vector.length()-1.)<.0001,"unit body vectors")
  if minute>780:
   ck(sky.solar_vector.distance_to(before_sun)<.01 and sky.lunar_vector.distance_to(before_moon)<.01,"continuous solar/lunar trajectory per civil minute")
  before_sun=sky.solar_vector;before_moon=sky.lunar_vector
  var mix:=Sound.phase_mix_fraction(f,0.,13)
  ck(absf(mix.length_squared()-1.)<.0001,"energy preserving ambient crossfade")
  windows.observe(f,1.-GuardSky.solar_darkness(f))
  if DisplayServer.get_name()!="headless":
   ck(absf(float(window.get_shader_parameter("time_minutes"))-float(minute))<.2 and window.get_shader_parameter("night_visibility")==0.,"daylight windows receive actual local civil time")
 ck(peak>57. and peak<59.,"realistic midsummer solar peak")
 sky.update_reference(0.,0.)
 ck(sky.solar_vector.distance_to(before_sun)<.000001 and sky.lunar_vector.distance_to(before_moon)<.000001,"20:00 wrap exactly same directions")
 ck(Sound.phase_mix_fraction(0.)==Sound.phase_mix_fraction(GuardSky.CYCLE_FRACTION),"20:00 seamless bed")
 ck(Sound.perceived_temperature(0.,0.,13)==Sound.perceived_temperature(GuardSky.CYCLE_FRACTION,0.,13),"20:00 seamless temperature")
 ck(Sound.phase_mix_fraction(1.)==Sound.phase_mix_fraction(1.+.0001),"09:00 audio seamless")
 print("FULL DAY ATMOSPHERE ",total-failures,"/",total," peak elevation=",peak)
 quit(int(failures>0))
