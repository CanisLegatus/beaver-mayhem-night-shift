extends Node3D
const ScriptedWeather=preload("res://scripts/jobs/guard_weather_script.gd")
var warm_weather_preview:=false
var observed_seconds:=0.
const ShiftPolicy=preload("res://scripts/jobs/guard_shift_policy.gd")
## Entire weather state is a projection of the durable shift seed and clock.
## One batched streak draw, at most eight depth-tested puddles and one
## shadowless local lightning light. Nothing in the city scene is updated.
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
const SPEED_OF_SOUND:=343. # m/s at 20 C; NOAA thunder travel reference.
const REFERENCE_STRIKE_RANGE:=212.66 # metres; preserves original warning/raids timing.
const THUNDER_TRAVEL:=REFERENCE_STRIKE_RANGE/SPEED_OF_SOUND
const Watch=preload("res://scripts/jobs/guard_night.gd")
const RAIN_SHADER=preload("res://scripts/jobs/guard_rain.gdshader")
const SPLASH_SHADER=preload("res://scripts/jobs/guard_splash.gdshader")
const PUDDLE_SHADER=preload("res://scripts/jobs/guard_wet_ground.gdshader")
const GUARD_PUDDLE_SHADER=preload("res://scripts/jobs/guard_wet_ground_r11.gdshader")
const GUARD_POOL_MASK=preload("res://assets/nightshift/art/lighting/guard_wet_pool_mask.png")
var guard_yard_surface:=false
var state:Dictionary
var plan:Dictionary
var rain:=0.
var rumble:=0.
var flash:=0.
var strike:=-1
var drops:MultiMeshInstance3D
var wet:MultiMeshInstance3D
var splash:MultiMeshInstance3D
var splash_mat:ShaderMaterial
var rain_mat:ShaderMaterial
var wet_mat:ShaderMaterial
var film_mat:ShaderMaterial
var film_mesh:MeshInstance3D
var film_vertices:=PackedVector3Array()
var film_sources:=0
var lightning:OmniLight3D
var wind_profile:Dictionary={}
# In the booth only: last values actually submitted on each visible pass.
# Keep separate caches because droplets/splashes/puddles have different thresholds.
var last_drop_state:=Vector2(INF,INF)
var last_splash_state:=Vector2(INF,INF)
var last_wet_state:=Vector4(INF,INF,INF,INF)
var last_surface_damp := 0.0
var last_reflected_darkness := -1.0
var last_portable_beam:=false
var last_lamp_mask := -1
var visual_sample:=0.
var last_motion_sample:=-1.
# The displayed drops sample the optically prominent diameter range, not all
# drizzle particles. The terminal velocity relation is Atlas et al. (1973),
# a fit to measured fall speeds of Gunn & Kinzer (1949).
static func drop_diameter(sample:float)->float:
 return lerpf(1.25,4.8,pow(clampf(sample,0.,1.),1.35))

static func terminal_speed(diameter_mm:float)->float:
 return 9.65-10.3*exp(-.6*diameter_mm)

static func wind_for_seed(seed_value:int,storm:bool)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/local_wind/v2",seed_value])
 var heading:=rng.randf_range(-PI,PI)
 var speed:float=(.12+pow(rng.randf(),2.3)*3.9)*(1.55 if storm else 1.)
 return {"axis":Vector2.from_angle(heading),"speed":speed,"phase":rng.randf_range(0.,TAU),"cross_phase":rng.randf_range(0.,TAU)}

# Analytic gust integration. The displacement derivative is exactly the wind
# velocity, so particles do not jump sideways when the next gust arrives or
# when the view changes. Local wind has no effect on the shift forecast.
static func wind_sample(profile:Dictionary,t:float)->Vector4:
 var axis:Vector2=profile.axis;var transverse:=Vector2(-axis.y,axis.x)
 var strength:float=profile.speed
 var w:=TAU/22.;var w2:=TAU/37.
 var p:float=profile.phase;var p2:float=profile.cross_phase
 var v:=axis*(strength*(1.+.42*sin(w*t+p)))+transverse*(strength*.46*sin(w2*t+p2))
 var u:=axis*(strength*(t+.42*(cos(p)-cos(w*t+p))/w))+transverse*(strength*.46*(cos(p2)-cos(w2*t+p2))/w2)
 return Vector4(v.x,v.y,u.x,u.y)

func _rain_motion(seconds:float)->void:
 if seconds==last_motion_sample:return
 last_motion_sample=seconds
 var airflow:=wind_sample(wind_profile,seconds)
 rain_mat.set_shader_parameter("watch_seconds",seconds)
 rain_mat.set_shader_parameter("wind_velocity",Vector2(airflow.x,airflow.y))
 rain_mat.set_shader_parameter("wind_displacement",Vector2(airflow.z,airflow.w))

func _process(_dt:float)->void:
 if not is_instance_valid(drops) or not drops.visible:return
 # Quarry exposure updates at 11 Hz, but its authoritative shift time updates
 # every physics tick. Do not quantize rain motion to those exposure samples.
 # Large differences are deliberate warm-preview/inspection snapshots.
 var current:=float(state.get("seconds",visual_sample))
 if absf(current-visual_sample)<.25:_rain_motion(current)


static func forecast(seed_value:int,duration:float=Watch.DURATION)->Dictionary:
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/weather/v1",seed_value])
 var mood:=rng.randi_range(0,99)
 if mood<38:return {"kind":"clear","start":0.0,"end":0.0,"strikes":[]}
 # Preserve the forecast distribution and number of possible strikes across
 # the same civil evening when shifting the wall-clock shift from 12 to 16 min.
 var stretch:=ShiftPolicy.weather_ratio(duration)
 var start:=rng.randf_range(38.,308.)*stretch
 var end:=minf(699.*stretch,start+rng.randf_range(154.,330.)*stretch)
 var kind:="rain" if mood<73 else "storm"
 var strikes:Array[float]=[]
 if kind=="storm":
  var t:=start+rng.randf_range(12.,27.)*stretch
  while t<end-10.*stretch:
   strikes.append(t);t+=rng.randf_range(29.,61.)*stretch
 return {"kind":kind,"start":start,"end":end,"strikes":strikes}

# Long watches use a deterministic new forecast for each physical daily
# cycle instead of stretching a single rainstorm across many in-game days.
# All possible weather resources remain chosen and warmed at mount time.
static func cycle_forecast(seed_value:int,span:float)->Dictionary:
 var cycles:Array[Dictionary]=[]
 var strikes:Array[float]=[]
 var strongest:="clear"
 for i in ceili(span/ShiftPolicy.DAY_SECONDS):
  var offset:=float(i)*ShiftPolicy.DAY_SECONDS
  var day_seed:=seed_value if i==0 else hash([seed_value,"weather/day-cycle",i])
  var one:=forecast(day_seed,ShiftPolicy.CURRENT)
  if one.start>=span-offset:one={"kind":"clear","start":0.,"end":0.,"strikes":[]}
  one.strike_offset=strikes.size()
  for strike:float in one.strikes:
   if offset+strike<span:strikes.append(offset+strike)
  if one.kind!="clear" and (strongest=="clear" or one.kind=="storm"):strongest=one.kind
  cycles.append(one)
 return {"kind":strongest,"start":0.,"end":span,"strikes":strikes,"cycles":cycles}

static func _day_forecast(data:Dictionary,seconds:float)->Dictionary:
 var cycles:Array=data.get("cycles",[])
 if cycles.is_empty():return data
 return cycles[clampi(floori(seconds/ShiftPolicy.DAY_SECONDS),0,cycles.size()-1)]

static func snapshot(forecast_data:Dictionary,seconds:float)->Vector4:
 if forecast_data.has("cycles"):
  var current:=_day_forecast(forecast_data,seconds)
  var local:=fposmod(seconds,ShiftPolicy.DAY_SECONDS)
  var result:=snapshot(current,local)
  if result.w>=0.:result.w+=float(current.strike_offset)
  return result
 var r:float
 if forecast_data.get("scripted",false):
  r=ScriptedWeather.rain(forecast_data,seconds)
 else:
  var a:=float(forecast_data.start)
  var b:=float(forecast_data.end)
  if forecast_data.kind=="clear" or seconds<a or seconds>b+40.:return Vector4(0.,0.,0.,-1.)
  r=smoothstep(a,a+12.,seconds)*(1.-smoothstep(b-18.,b,seconds))
  if forecast_data.kind=="rain":r*=.71
 var lightning_flash:=0.
 var rumbles:=0.
 var current:=-1
 # A very long scripted storm may contain thousands of scheduled strikes.
 # Seek only the active 7s window; preserve the original ordered maxima.
 var list:Array=forecast_data.strikes
 var lo:=0;var hi:=list.size()
 while lo<hi:
  var middle:=(lo+hi)/2
  if float(list[middle])<=seconds-7.:lo=middle+1
  else:hi=middle
 for i in range(lo,list.size()):
  var delta:=seconds-float(list[i])
  if delta<0.:break
  if delta>=0.0 and delta<7.:
   current=i
   # A leader/return sequence with two weaker sub-second strokes.
   # The independently scheduled audible wave and threat mask are unchanged.
   var first:float=(1.-smoothstep(0.,.078,delta))*.70
   var second:=0. if delta<.105 else .43*(1.-smoothstep(.105,.165,delta))
   var third:=0. if delta<.213 else .24*(1.-smoothstep(.213,.264,delta))
   lightning_flash=maxf(lightning_flash,maxf(first,maxf(second,third)))
   rumbles=maxf(rumbles,smoothstep(THUNDER_TRAVEL-.02,THUNDER_TRAVEL+.28,delta)*(1.-smoothstep(3.,6.8,delta)))
 # Encode visual flash and current strike separately; wetness is sampled
 # independently so standing water stays briefly after the rain.
 return Vector4(r,rumbles,lightning_flash,float(current))

static func step_heard(n:Dictionary,rain_amount:float,rumble_amount:float,outside:bool)->bool:
 if Watch.visitor_style(n)!="rush":return false
 var score:=Watch.step_gain_db(n)-(0. if outside else 6.)-rain_amount*14.-rumble_amount*20.
 return score>=-18.

static func step_mask_db(rain_amount:float,rumble_amount:float)->float:
 return rain_amount*12.+rumble_amount*21.

# Real pavement elevations from the authored guard yard/hardstanding meshes.
static func guard_pool_height(at:Vector2)->float:
 if at.x>=-6.21 and at.x<=-4.23 and at.y>=-.085 and at.y<=3.195:return .0718
 return .027 if at.y>-.6 else (.047 if at.y> -19. else .078)

func setup(n:Dictionary,high:bool,quarry:=false)->void:
 state=n
 observed_seconds=float(n.get("seconds",0.))
 guard_yard_surface=not quarry
 var shift_span:=Watch.duration(n)
 var script:Variant=n.get("weather_script")
 # Old/quarry/random watches use the exact legacy forecast. A malformed
 # optional field cannot destroy a saved game or allocate weather resources.
 if not quarry and ScriptedWeather.valid(script,shift_span):
  plan=ScriptedWeather.compile(script,shift_span,int(n.get("seed",0)),ShiftPolicy.weather_ratio(ShiftPolicy.CURRENT if n.get("clock_profile",0)==ShiftPolicy.FIXED_CLOCK_PROFILE else shift_span))
 elif not quarry and n.get("clock_profile",0)==ShiftPolicy.FIXED_CLOCK_PROFILE:
  plan=cycle_forecast(int(n.get("seed",0)),shift_span)
 else:plan=forecast(int(n.get("seed",0)),shift_span)
 if guard_yard_surface:
  set_process(false)
  Paint.set_wetness(0.0) # an earlier wet shift must not seep into a clear new shift
 if plan.kind=="clear":return
 wind_profile=wind_for_seed(int(n.get("seed",0)),plan.kind=="storm")
 rain_mat=ShaderMaterial.new();rain_mat.shader=RAIN_SHADER
 var quad:=QuadMesh.new();quad.size=Vector2(.008,1.)
 rain_mat.set_shader_parameter("quarry",quarry)
 var rng:=RandomNumberGenerator.new();rng.seed=70649
 var rain_points:Array[Transform3D]=[]
 for i in (520 if high else 252):
  var at:=Vector3(rng.randf_range(-16.,16.) if quarry else rng.randf_range(-10.6,10.6),rng.randf_range(.15,6.65),rng.randf_range(-27.,5.) if quarry else rng.randf_range(-23.,5.8))
  # Preserve the former random stream for the unchanged wetness/splash layout.
  var _retired_tilt:=rng.randf_range(-.27,-.14)
  var basis:=Basis.from_scale(Vector3(rng.randf_range(.65,1.15),rng.randf_range(.85,1.15),1))
  rain_points.append(Transform3D(basis,at))
 drops=_batch("YardRain",quad,rain_mat,rain_points,AABB(Vector3(-17.,-1.,-29.),Vector3(36.,8.,35.)) if quarry else AABB(Vector3(-13.,-1.,-25.),Vector3(26.,8.,32.)))
 wet_mat=ShaderMaterial.new();wet_mat.shader=GUARD_PUDDLE_SHADER if guard_yard_surface else PUDDLE_SHADER
 if guard_yard_surface:
  wet_mat.set_shader_parameter("wet_pool_map",GUARD_POOL_MASK)
  wet_mat.set_shader_parameter("pool_map_bound",true)
 var plane:=PlaneMesh.new();plane.size=Vector2(1.,1.)
 var ponds:Array[Transform3D]=[]
 var wet_points:=[Vector4(.42,-7.90,2.02,.91),Vector4(-1.65,-7.95,1.72,.59),Vector4(1.62,-9.41,1.72,.92),Vector4(-2.44,-11.74,2.25,1.11),
  Vector4(1.18,-13.02,1.38,.83),Vector4(-.69,-15.08,2.28,.97),Vector4(3.21,-17.87,2.34,1.05),
  Vector4(1.36,-20.32,2.7,.74),Vector4(-4.4,-20.64,4.2,1.17),Vector4(-3.65,1.38,1.65,.72),Vector4(-4.25,4.85,1.48,.77),Vector4(4.75,2.95,1.36,.62),Vector4(-.91,2.35,1.2,.73),Vector4(5.55,5.25,.84,.59)]
 if not quarry:
  wet_points.append_array([Vector4(-5.31,1.08,1.35,1.06),Vector4(-5.19,2.35,1.36,.71),
   Vector4(-3.2,3.55,1.69,.67),Vector4(4.62,.12,1.40,.73),Vector4(-.18,-10.51,2.26,1.06),
   Vector4(-1.85,-13.08,1.39,.96),Vector4(4.21,-17.19,1.90,1.11)])
 if quarry:wet_points=[Vector4(4.21,-.37,1.83,.56),Vector4(-2.31,-.85,1.72,.59),Vector4(7.2,1.4,1.46,1.27),Vector4(-6.34,-1.69,1.11,.75)]
 for row:Vector4 in wet_points:
  # West workshop apron top is exactly .070 m (measured imported mesh bounds).
  # Prior .027 m puddles/rings were hidden *under* that raised concrete.
  var y:=guard_pool_height(Vector2(row.x,row.y)) if guard_yard_surface else (.047 if row.y> -19. else .074)
  ponds.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-.7,.7)).scaled(Vector3(row.z,1.,row.w)),Vector3(row.x,y,row.y)))
 wet=_batch("RainPuddles",plane,wet_mat,ponds,AABB(Vector3(-9.,0.,-4.),Vector3(18.,1.,8.)) if quarry else AABB(Vector3(-8.,0.,-24.),Vector3(16.,1.,30.)))
 var damp_patch:=MeshInstance3D.new();damp_patch.name="DampPavingSkin"
 damp_patch.mesh=plane;damp_patch.position=Vector3(0.,.044,-12.15);damp_patch.scale=Vector3(8.7,1.,12.6)
 if quarry:damp_patch.position=Vector3(5.,.04,-.65);damp_patch.scale=Vector3(4.,1.,2.)
 damp_patch.material_override=wet_mat;damp_patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var damp_skin:=wet_mat.duplicate() as ShaderMaterial;damp_skin.set_shader_parameter("broad_wetness",true)
 damp_patch.material_override=damp_skin;wet.add_child(damp_patch)
 if guard_yard_surface:
  damp_patch.hide()
  film_mesh=damp_patch;film_mat=damp_skin
  film_mesh.transform=Transform3D.IDENTITY
  film_mesh.set_meta("guard_walk_collider",true)
  register_wet_hardstand(get_parent())
 splash_mat=ShaderMaterial.new();splash_mat.shader=SPLASH_SHADER
 splash_mat.set_shader_parameter("guard_surface",guard_yard_surface)
 var impacts:Array[Transform3D]=[]
 # One cheap batch on the two hardstanding areas; not a physics particle per drop.
 for i in (130 if high else 54):
  var rear:=i%4==0
  var x:=rng.randf_range(-4.0,4.0) if rear else rng.randf_range(-6.3,6.3)
  var z:=rng.randf_range(-.55,5.30) if rear else rng.randf_range(-18.9,-5.7)
  if quarry:
   x=rng.randf_range(3.0,9.0) if rear else rng.randf_range(-9.,-2.7)
   z=rng.randf_range(-2.8,4.45)
  var r:=rng.randf_range(.085,.20)
  impacts.append(Transform3D(Basis.from_scale(Vector3(r,1.,r)),Vector3(x,.027 if guard_yard_surface and rear else .049,z)))
 if guard_yard_surface:
  var workshop_rng:=RandomNumberGenerator.new();workshop_rng.seed=84072
  for i in (27 if high else 12):
   var at:=Vector3(workshop_rng.randf_range(-6.07,-4.37),0.,workshop_rng.randf_range(.04,3.04))
   at.y=guard_pool_height(Vector2(at.x,at.z))+.0003
   var span:=workshop_rng.randf_range(.078,.19)
   impacts.append(Transform3D(Basis.from_scale(Vector3(span,1.,span)),at))
 splash=_batch("RainImpactRings",plane,splash_mat,impacts,AABB(Vector3(-11.,0.,-4.),Vector3(22.,1.,8.)) if quarry else AABB(Vector3(-7.,0.,-20.),Vector3(14.,1.,27.)))
 _use_paving_water()
 lightning=OmniLight3D.new();lightning.name="DistantLightning"
 lightning.position=Vector3(-8.,12.5,-16.);lightning.light_color=Color("#c5d6ff")
 lightning.omni_range=63.;lightning.omni_attenuation=.72;lightning.shadow_enabled=false
 add_child(lightning)
 observe(n.seconds)

func _batch(id:String,mesh:Mesh,mat:Material,poses:Array[Transform3D],bounds:AABB)->MultiMeshInstance3D:
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
 mm.instance_count=poses.size();mm.custom_aabb=bounds
 for i in poses.size():mm.set_instance_transform(i,poses[i])
 var node:=MultiMeshInstance3D.new();node.name=id;node.multimesh=mm;node.material_override=mat
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)
 return node

# Copy only actual horizontal hardstanding triangles, offset by 1.5mm.
# One depth-tested film draw, no collision, no extra viewport or ray trace.
# Called at setup only; never rebuild when weather changes.
# Works both during pre-tree scene construction and after mounting. Cache
# each relative transform once per source, not twice per triangle vertex.
static func _wet_chain(node:Node3D)->Transform3D:
 var transform:=node.transform
 var parent:=node.get_parent() as Node3D
 while is_instance_valid(parent):
  transform=parent.transform*transform
  parent=parent.get_parent() as Node3D
 return transform

func register_wet_hardstand(root:Node)->void:
 if not guard_yard_surface or not is_instance_valid(film_mesh) or not is_instance_valid(root):return
 var to_film:=_wet_chain(film_mesh).affine_inverse()
 for m:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var label:=String(m.name).to_lower()
  if not (label.begins_with("front station") or label.begins_with("rear continuous hardstand") or label.begins_with("west tool and bicycle hardstanding")):continue
  if not ("concrete" in label or "darkcon" in label or "asphalt" in label):continue
  if not m.mesh or m.has_meta("ns_wet_film_source"):continue
  m.set_meta("ns_wet_film_source",true);film_sources+=1
  var local_to_film:=to_film*_wet_chain(m)
  for i in m.mesh.get_surface_count():
   var arrays:Array=m.mesh.surface_get_arrays(i)
   var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   if indices.is_empty():
    indices.resize(points.size())
    for k in points.size():indices[k]=k
   for k in range(0,indices.size(),3):
    var a:Vector3=local_to_film*points[indices[k]]
    var b:Vector3=local_to_film*points[indices[k+1]]
    var c:Vector3=local_to_film*points[indices[k+2]]
    if minf(a.y,minf(b.y,c.y))<-.015 or maxf(a.y,maxf(b.y,c.y))>.115:continue
    if maxf(absf(a.y-b.y),maxf(absf(a.y-c.y),absf(b.y-c.y)))>.006:continue
    if (b-a).cross(c-a).length_squared()<.0000001:continue
    film_vertices.append_array([a+Vector3.UP*.0015,b+Vector3.UP*.0015,c+Vector3.UP*.0015])
 if film_vertices.is_empty():return
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=film_vertices
 var film:=ArrayMesh.new();film.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 film_mesh.mesh=film;film_mesh.show()
 _use_paving_water()

# When authored ground is available it is the ONLY water surface. The old
# multimesh poses remain as fallback/prewarm compatibility, but no overlapping
# flat quads or ring decals can float across raised paving or curbs. The new
# coherent puddle mask, ripples and impact glints all use actual triangle X/Z.
func _use_paving_water()->void:
 if not guard_yard_surface or film_vertices.is_empty():return
 if is_instance_valid(wet):wet.multimesh.visible_instance_count=0
 if is_instance_valid(splash):splash.multimesh.visible_instance_count=0

# The sky already renders this cache in its own SubViewport. Puddles reuse it.
func bind_sky(source:Node)->void:
 if not guard_yard_surface or not is_instance_valid(wet_mat) or not is_instance_valid(source):return
 if not is_instance_valid(source.cloud_view):return
 for m:ShaderMaterial in [wet_mat,film_mat]:
  m.set_shader_parameter("reflected_sky_atlas",source.cloud_view.get_texture())
  m.set_shader_parameter("sky_atlas_bound",true)

# Switch toggles and breaker faults are immediately reflected even between
# periodic environment updates, under the same authoritative mains mask.
func sync_practical_reflections(mask:int)->void:
 if not guard_yard_surface or not is_instance_valid(wet_mat) or not is_instance_valid(film_mat):return
 mask=mask&127
 if mask==last_lamp_mask:return
 last_lamp_mask=mask
 for m:ShaderMaterial in [wet_mat,film_mat]:
  m.set_shader_parameter("lamp_mask",mask)
  m.set_shader_parameter("lamp_power",1. if mask!=0 else 0.)
 for m:ShaderMaterial in [rain_mat,splash_mat]:
  if is_instance_valid(m):m.set_shader_parameter("lamp_mask",mask)

# The physical flashlight and natural night exposure also govern optical rain.
# Only changed values are submitted; no extra per-frame shader/material build.
func sync_visual_exposure(darkness:float,beam:bool)->void:
 if not guard_yard_surface or not is_instance_valid(wet_mat):return
 var changed_dark:=absf(darkness-last_reflected_darkness)>.012
 var changed_beam:=beam!=last_portable_beam
 if not changed_dark and not changed_beam:return
 for m:ShaderMaterial in [wet_mat,film_mat,rain_mat,splash_mat]:
  if not is_instance_valid(m):continue
  if changed_dark:m.set_shader_parameter("sky_darkness",darkness)
  if changed_beam:m.set_shader_parameter("portable_beam",beam)
 if changed_dark:last_reflected_darkness=darkness
 if changed_beam:last_portable_beam=beam

func set_west_fixture_point(at:Vector3)->void:
 if not guard_yard_surface or not is_instance_valid(wet_mat) or not is_instance_valid(film_mat):return
 for m:ShaderMaterial in [wet_mat,film_mat,rain_mat,splash_mat]:
  if is_instance_valid(m):m.set_shader_parameter("west_fixture_point",at)

# The legacy forecast intentionally kept storm cloud class for its entire
# single interval. Only scripted days select the current canonical class.
func cloud_kind()->String:
 if warm_weather_preview:return String(plan.kind)
 if plan.has("cycles"):return String(_day_forecast(plan,observed_seconds).kind)
 if not plan.get("scripted",false):return String(plan.kind)
 return ScriptedWeather.kind(plan,observed_seconds)

func observe(seconds:float)->void:
 observed_seconds=seconds
 var sampled:=snapshot(plan,seconds);rain=sampled.x;rumble=sampled.y;flash=sampled.z;strike=int(sampled.w)
 if not is_instance_valid(drops):return
 drops.visible=rain>.01
 if guard_yard_surface and is_processing()!=drops.visible:set_process(drops.visible)
 var rf:=Vector2(rain,flash)
 if drops.visible:
  visual_sample=seconds;_rain_motion(seconds)
  if not guard_yard_surface or rf!=last_drop_state:
   rain_mat.set_shader_parameter("rain_amount",rain)
   rain_mat.set_shader_parameter("flash",flash)
   last_drop_state=rf
 splash.visible=rain>.06
 if splash.visible:
  splash_mat.set_shader_parameter("time_seconds",seconds)
  if not guard_yard_surface or rf!=last_splash_state:
   splash_mat.set_shader_parameter("rain_amount",rain)
   splash_mat.set_shader_parameter("flash",flash)
   last_splash_state=rf
 var wet_plan:=_day_forecast(plan,seconds)
 var local_seconds:=fposmod(seconds,ShiftPolicy.DAY_SECONDS) if plan.has("cycles") else seconds
 var damp:=ScriptedWeather.wet(plan,seconds) if plan.get("scripted",false) else smoothstep(float(wet_plan.start),float(wet_plan.start)+30.,local_seconds)*(1.-smoothstep(float(wet_plan.end),float(wet_plan.end)+40.,local_seconds))
 if plan.has("cycles") and wet_plan.kind=="clear":damp=0.
 if guard_yard_surface and get_parent().has_method("set_yard_conditions"):
  get_parent().set_yard_conditions(damp,rain)
  last_surface_damp=damp
  Paint.set_wetness(damp)
 wet.visible=damp>.01
 if wet.visible:
  if guard_yard_surface:
   for m:ShaderMaterial in [wet_mat,film_mat]:m.set_shader_parameter("watch_seconds",seconds)
   var yard=get_parent()
   var dark:float=yard.darkness(seconds)
   # Existing ephemeris memoization is shared with the lighting path.
   sync_visual_exposure(dark,last_portable_beam)
   var mask:int=int(yard.breaker_mask)&127 if yard.power_available else 0
   sync_practical_reflections(mask)
   var power:float=1. if mask!=0 else 0.
   var frame:=Vector4(damp,rain,flash,power)
   if frame!=last_wet_state:
    for m:ShaderMaterial in [wet_mat,film_mat]:
     m.set_shader_parameter("wetness",damp)
     m.set_shader_parameter("rain_amount",rain)
     m.set_shader_parameter("flash",flash)
     m.set_shader_parameter("lamp_power",power)
    last_wet_state=frame
  else:
   for m:ShaderMaterial in [wet_mat,wet.get_child(0).material_override]:
    m.set_shader_parameter("watch_seconds",seconds)
    m.set_shader_parameter("wetness",damp)
    m.set_shader_parameter("rain_amount",rain)
    m.set_shader_parameter("flash",flash)
 lightning.visible=flash>.005
 if lightning.visible:lightning.light_energy=flash*1.10

# A loading-only projection. Use the actual mounted materials and MultiMeshes
# with representative nonzero values: showing the dry nodes alone leaves the
# transparent wet/splash passes and the storm light unused on first gameplay.
func begin_render_warmup()->Dictionary:
 if not is_instance_valid(drops):return {}
 warm_weather_preview=true
 var saved:Dictionary={"nodes":[],"params":[],"energy":lightning.light_energy}
 for n:Node3D in [drops,wet,splash,lightning]:saved.nodes.append([n,n.visible])
 var sample_time:float=float(plan.start)+31.
 var flow:=wind_sample(wind_profile,sample_time)
 var pulse:=.65 if plan.kind=="storm" else 0.
 var rain_sample:=.85
 var yard=get_parent()
 if guard_yard_surface and yard.has_method("set_yard_conditions"):
  saved["yard"]=[yard.last_wetness,yard.rain_strength]
  yard.set_yard_conditions(.8,rain_sample)
  Paint.set_wetness(.8)
 _warm_uniforms(saved.params,rain_mat,{"watch_seconds":sample_time,"rain_amount":rain_sample,"flash":pulse,
  "wind_velocity":Vector2(flow.x,flow.y),"wind_displacement":Vector2(flow.z,flow.w)})
 _warm_uniforms(saved.params,splash_mat,{"time_seconds":sample_time,"rain_amount":rain_sample,"flash":pulse})
 if guard_yard_surface:
  for m:ShaderMaterial in [rain_mat,splash_mat]:_warm_uniforms(saved.params,m,{"lamp_mask":127,"sky_darkness":1.,"portable_beam":true})
 for m:ShaderMaterial in [wet_mat,wet.get_child(0).material_override]:
  _warm_uniforms(saved.params,m,{"watch_seconds":sample_time,"wetness":.8,"rain_amount":rain_sample,"flash":pulse})
  if guard_yard_surface:_warm_uniforms(saved.params,m,{"lamp_power":1.,"lamp_mask":127,"sky_darkness":1.,"portable_beam":true})
 drops.show();wet.show();splash.show()
 lightning.visible=pulse>0.;lightning.light_energy=pulse*1.10
 return saved

func _warm_uniforms(saved:Array,material:ShaderMaterial,values:Dictionary)->void:
 for parameter:String in values:
  saved.append([material,parameter,material.get_shader_parameter(parameter)])
  material.set_shader_parameter(parameter,values[parameter])

func end_render_warmup(saved:Dictionary)->void:
 warm_weather_preview=false
 if saved.is_empty():return
 for row:Array in saved.params:row[0].set_shader_parameter(row[1],row[2])
 for row:Array in saved.nodes:row[0].visible=row[1]
 lightning.light_energy=saved.energy
 if saved.has("yard"):
  var yard=get_parent()
  yard.set_yard_conditions(maxf(0.,float(saved.yard[0])),float(saved.yard[1]))
  yard.last_wetness=saved.yard[0]
  Paint.set_wetness(last_surface_damp)
 if guard_yard_surface:
  last_lamp_mask=-1
  var yard=get_parent()
  sync_practical_reflections(int(yard.breaker_mask)&127 if yard.power_available else 0)
