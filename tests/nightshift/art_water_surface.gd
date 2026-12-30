extends SceneTree
# Mounted sky cache and actual raised concrete coordinates, not standalone scene.
const Guard=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
func _initialize()->void: go.call_deferred()
func go()->void:
 var t=Guard.new();t.supply_stock=Supply.fresh();root.add_child(t);t.setup(Watch.create_shift(4,13),func(_action):pass,false)
 for k in 6:await physics_frame
 t.set_process(false)
 var m:ShaderMaterial=t.weather.wet_mat
 var checks:Array[bool]=[]
 checks.append(m.get_shader_parameter("sky_atlas_bound"))
 checks.append(m.get_shader_parameter("reflected_sky_atlas")==t.sky.cloud_view.get_texture())
 var p:MultiMesh=t.weather.wet.multimesh
 var raised:=0
 for i in p.instance_count:
  if absf(p.get_instance_transform(i).origin.y-.0718)<.0001:raised+=1
 checks.append(p.instance_count==21 and is_equal_approx(Weather.guard_pool_height(Vector2(-5.31,1.08)),.0718) and (DisplayServer.get_name()=="headless" or raised>=2))
 var rings:MultiMesh=t.weather.splash.multimesh
 var impacts:=0
 for i in rings.instance_count:
  if absf(rings.get_instance_transform(i).origin.y-.0721)<.0001:impacts+=1
 checks.append(rings.instance_count>=66 and (DisplayServer.get_name()=="headless" or impacts>=12))
 t.weather.observe(float(t.weather.plan.start)+35.)
 t.yard.set_breakers(16);t.weather.observe(float(t.weather.plan.start)+35.)
 checks.append(int(m.get_shader_parameter("lamp_mask"))==16)
 t.set_guard_power_available(false);t.weather.observe(float(t.weather.plan.start)+35.)
 checks.append(int(m.get_shader_parameter("lamp_mask"))==0 and m.get_shader_parameter("sky_atlas_bound"))
 t.weather.observe(float(t.weather.plan.end)+45.)
 checks.append(not t.weather.wet.visible and not t.weather.splash.visible)
 var good:=0
 for c:bool in checks:good+=int(c)
 print("WATER SURFACE ",good,"/",checks.size()," raised=",raised," workshop impacts=",impacts," MultiMesh ponds=",p.instance_count)
 quit(0 if good==checks.size() else 1)
