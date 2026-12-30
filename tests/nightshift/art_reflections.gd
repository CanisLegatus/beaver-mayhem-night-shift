extends SceneTree
# Production yard and actual ShaderMaterial receive socket-by-socket changes.
const Guard = preload("res://scripts/jobs/freecell_table.gd")
const Watch = preload("res://scripts/jobs/guard_night.gd")
const Supply = preload("res://scripts/jobs/guard_supply.gd")
func _initialize()->void: run.call_deferred()
func run()->void:
 var t=Guard.new()
 t.supply_stock=Supply.fresh();root.add_child(t)
 t.setup(Watch.create_shift(4,13),func(_action):pass,false)
 for i in 6:await physics_frame
 t.set_process(false)
 var at=float(t.weather.plan.start)+32.
 var failed:=0
 for mask in [0,1,2,4,8,16,32,63,64,127,128,256]:
  t.yard.set_breakers(mask)
  t.weather.observe(at)
  var actual=int(t.weather.wet_mat.get_shader_parameter("lamp_mask"))
  if actual!=(mask&127):failed+=1;printerr("incorrect wet socket response ",mask,":",actual)
 t.set_guard_power_available(false);t.weather.observe(at)
 if int(t.weather.wet_mat.get_shader_parameter("lamp_mask"))!=0:failed+=1
 var temp=t.weather.begin_render_warmup();t.weather.end_render_warmup(temp)
 if int(t.weather.wet_mat.get_shader_parameter("lamp_mask"))!=0:failed+=1
 print("ART WET FIXTURE MASK ",14-failed,"/14")
 quit(1 if failed else 0)
