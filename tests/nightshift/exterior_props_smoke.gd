extends SceneTree
# Actual production Continue menu mounts the live guard scene; prove changes
# only replace visual mesh/material resources and leave original sack rules.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Exterior=preload("res://scripts/nightshift/art/props/guard_exterior_props.gd")
var checks:=0
var fail:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:fail+=1
 print("EXTERIOR ","PASS " if ok else "FAIL ",label)
func _test()->void:
 root.size=Vector2i(1200,540)
 var game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false;root.add_child(game);await process_frame
 game.serial=1;game.shift=Watch.create_shift(13,13)
 var kit:String=game.inventory.grant_game_kit("cards52")
 game.inventory.place_game_kit(kit,"solo");game.shift.night.legacy_kit_id=kit
 game.show_menu();await process_frame
 var button:Button=game.menu._continue
 ck(is_instance_valid(button) and not button.disabled,"real public Continue available")
 button.pressed.emit()
 var deadline:=Time.get_ticks_msec()+20000
 while (game.mode!="shift" or not is_instance_valid(game.table) or game.table.has_meta("guard_warming")) and Time.get_ticks_msec()<deadline:await process_frame
 ck(game.mode=="shift" and is_instance_valid(game.table),"actual guard mounted from menu")
 if not is_instance_valid(game.table):quit(1);return
 var yard=game.table.yard
 var skip=yard.find_child("NSExteriorOpenSkip",true,false)
 ck(is_instance_valid(skip),"new local skip mounted")
 if is_instance_valid(skip):
  ck(skip.mesh.get_surface_count()==1 and skip.mesh.surface_get_array_len(0)==7206,"one batched 2402-triangle detail mesh")
  ck(skip.get_node_or_null("WalkCollision")==null and skip.has_meta("guard_walk_collider"),"no duplicate collision")
  ck(skip.mesh.get_aabb().position.y<.04 and skip.has_node("NSDepotSkipContactAO"),"visible runner contacts measured ground and shared AO")
  ck(skip.material_override.albedo_texture.get_size()==Vector2(512,512) and skip.material_override.normal_enabled and skip.material_override.metallic_texture==skip.material_override.roughness_texture,"actual painterly packed PBR skip")
  var original=yard.get_child(0).find_children("*","MeshInstance3D",true,false).filter(func(m):return String(m.name).contains("red") and m.get_node_or_null("WalkCollision")!=null)
  ck(not original.is_empty(),"original physical hopper collision retained")
 var variants:Dictionary={}
 for bag in yard.bags:
  var mesh=bag as MeshInstance3D
  if mesh==null:mesh=bag.find_children("*","MeshInstance3D",true,false)[0]
  variants[mesh.mesh.get_rid()]=true
  ck(bag.get_node("PickupGrip").position==yard.cast.ground_sack_grip_local(),"preserved original pickup anchor")
  ck(mesh.mesh.surface_get_array_index_len(0)==8172,"unchanged sack triangle budget")
 ck(yard.bags.size()==6 and yard.torn_bags.size()==6 and variants.size()==3,"six durable sacks, three body silhouettes")
 ck(yard.sack_moon_sheen.albedo_texture.get_size()==Vector2(256,256) and yard.sack_moon_sheen.normal_enabled,"shared refuse PBR maps")
 yard.set_yard_wetness(0.)
 var prior:float=yard.sack_moon_sheen.roughness
 yard.set_yard_wetness(1.)
 ck(yard.sack_moon_sheen.roughness<prior and yard.sack_moon_sheen.roughness>.55,"controlled damp polymer roughness")
 ck(Watch.sack_mask(game.shift.night)==0 and Watch.spares(game.shift.night).size()==6,"unchanged game state six safe bags")
 print("EXTERIOR_CHECKS ",checks," FAIL ",fail)
 quit(0 if fail==0 else 1)
