extends SceneTree

func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 var out:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://nightshift-preview"
 DirAccess.make_dir_recursive_absolute(out)
 var menu = load("res://scenes/nightshift/front_menu.tscn").instantiate()
 menu.configure(true,"Смена сохранена · 03:15")
 root.add_child(menu)
 await process_frame
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out.path_join("menu.png"))
 menu.queue_free()
 await process_frame
 var loading = load("res://scenes/nightshift/loading_screen.tscn").instantiate()
 loading.begin(45,"Прогрев материалов и освещения")
 loading.set_progress(33,45)
 root.add_child(loading)
 await process_frame
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out.path_join("loading.png"))
 quit()
