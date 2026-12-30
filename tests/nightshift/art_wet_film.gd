extends SceneTree
const G=preload("res://scripts/jobs/freecell_table.gd")
const S=preload("res://scripts/jobs/guard_supply.gd")
const W=preload("res://scripts/jobs/guard_night.gd")
func _initialize()->void: go.call_deferred()
func go()->void:
 var g=G.new();g.supply_stock=S.fresh();root.add_child(g);g.setup(W.create_shift(4,13),func(_action):pass,false)
 for k in 6:await physics_frame
 g.set_process(false)
 var w=g.weather;var f=w.film_mesh;var m=w.film_mat
 var checks:Array[bool]=[]
 checks.append(is_instance_valid(f) and is_instance_valid(m))
 checks.append(w.film_sources>=4 and w.film_vertices.size()>24 and w.film_vertices.size()%3==0)
 checks.append(f.mesh.get_surface_count()==1 and f.has_meta("guard_walk_collider") and f.get_child_count()==0)
 checks.append(m.get_shader_parameter("reflected_sky_atlas")==g.sky.cloud_view.get_texture() and m.get_shader_parameter("broad_wetness"))
 var at=float(w.plan.start)+38.
 g.yard.set_breakers(16);w.observe(at)
 checks.append(f.is_visible_in_tree() and int(m.get_shader_parameter("lamp_mask"))==16 and float(m.get_shader_parameter("wetness"))>.9)
 g.set_guard_power_available(false);w.observe(at)
 checks.append(int(m.get_shader_parameter("lamp_mask"))==0 and is_zero_approx(float(m.get_shader_parameter("lamp_power"))) and m.get_shader_parameter("sky_atlas_bound"))
 var warm=w.begin_render_warmup();w.end_render_warmup(warm)
 checks.append(int(m.get_shader_parameter("lamp_mask"))==0)
 w.observe(float(w.plan.end)+45.)
 checks.append(not f.is_visible_in_tree())
 var good:=0
 for c:bool in checks:good+=int(c)
 print("WET FILM ",good,"/",checks.size()," sources=",w.film_sources," triangles=",w.film_vertices.size()/3.)
 quit(0 if good==checks.size() else 1)
