extends SceneTree
# External probe (excluded from exported game); load exactly the project main
# scene from the packed settings and exercise the real front menu, not a lab.
func _initialize()->void:
 call_deferred("_probe")

func _probe()->void:
 var main_path=ProjectSettings.get_setting("application/run/main_scene")
 if main_path!="res://scenes/main.tscn":
  printerr("FAIL wrong packed main scene: ",main_path)
  quit(1)
  return
 var main:PackedScene=load(main_path)
 if main==null:
  printerr("FAIL packed main scene missing")
  quit(1)
  return
 var instance=main.instantiate()
 root.add_child(instance)
 current_scene=instance
 for i in 12:
  await process_frame
 var menu=instance.get("menu")
 if instance.get("mode")!="menu" or not is_instance_valid(menu) or not menu.is_visible_in_tree():
  printerr("FAIL packed production menu not visible")
  instance.queue_free()
  await process_frame
  quit(1)
  return
 menu=null
 main=null
 instance.queue_free()
 current_scene=null
 instance=null
 for i in 6:
  await process_frame
 print("NIGHT_SHIFT_PACKED_BOOT_OK")
 quit(0)
