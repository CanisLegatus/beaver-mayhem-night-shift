extends SceneTree
const G=preload("res://scripts/jobs/freecell_table.gd")
const S=preload("res://scripts/jobs/guard_supply.gd")
const W=preload("res://scripts/jobs/guard_night.gd")
func _initialize()->void: go.call_deferred()
func go()->void:
 var g=G.new();g.supply_stock=S.fresh();root.add_child(g);g.setup(W.create_shift(4,13),func(_action):pass,false)
 for k in 6:await physics_frame
 g.set_process(false)
 var y=g.yard;var w=g.weather;var source=y.workshop_spots[0] as SpotLight3D
 var west=y.find_child("WorkshopWallSconce",true,false)
 # The sconce is in rear extensions (not a child of the yard), so test the
 # actual full 3D world instead of looking at the standalone asset.
 if not west:west=g.space.find_child("WorkshopWallSconce",true,false)
 var glass=west.find_child("WorkshopSconceGlass",true,false) as MeshInstance3D
 var material=glass.get_active_material(0) as StandardMaterial3D
 var ok:Array[bool]=[]
 ok.append(west.global_position.distance_to(Vector3(-6.455,2.035,-.60))<.005)
 ok.append(source.global_position.distance_to(Vector3(-6.265,1.905,-.60))<.005)
 ok.append(material==y.workshop_lens_materials[0] and material==y.workshop_glass)
 ok.append(y.workshop_spots.size()==2 and not source.shadow_enabled)
 for m:MeshInstance3D in west.find_children("*","MeshInstance3D",true,false):
  ok.append(m.has_meta("guard_walk_collider") and m.get_child_count()==0)
 ok.append(Vector3(w.wet_mat.get_shader_parameter("west_fixture_point")).is_equal_approx(source.global_position))
 ok.append(Vector3(w.film_mat.get_shader_parameter("west_fixture_point")).is_equal_approx(source.global_position))
 y.set_breakers(16)
 ok.append(source.visible and source.light_energy>0. and material.emission_energy_multiplier>0.)
 ok.append(not y.workshop_spots[1].visible and is_zero_approx(y.workshop_lens_materials[1].emission_energy_multiplier))
 ok.append(int(w.wet_mat.get_shader_parameter("lamp_mask"))==16 and int(w.film_mat.get_shader_parameter("lamp_mask"))==16)
 g.set_guard_power_available(false)
 ok.append(not source.visible and is_zero_approx(source.light_energy) and is_zero_approx(material.emission_energy_multiplier))
 ok.append(int(w.wet_mat.get_shader_parameter("lamp_mask"))==0 and int(w.film_mat.get_shader_parameter("lamp_mask"))==0)
 var good:=0
 for c:bool in ok:good+=int(c)
 print("WALL SCONCE ",good,"/",ok.size()," world mount=",west.global_position," source=",source.global_position," collider count=",g.head_look.walk.collider_count)
 quit(0 if good==ok.size() else 1)
