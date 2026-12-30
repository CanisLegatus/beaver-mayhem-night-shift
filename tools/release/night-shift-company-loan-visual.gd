extends "res://tools/release/night-shift-company-loan-route.gd"
# Short native proof: real guard scene and exact company issue transaction,
# deterministic watch day; no mock geometry, no fake HUD.
func _probe()->void:
 root.size=Vector2i(1200,540)
 capture_folder=OS.get_environment("NS_LOAN_CAPTURE_DIR")
 if capture_folder.is_empty():
  printerr("FAIL missing native capture directory");quit(1);return
 DirAccess.make_dir_recursive_absolute(capture_folder)
 var day:=clampi(int(OS.get_environment("NS_LOAN_DAY")),1,2)
 var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
 var instance=main.instantiate();root.add_child(instance);current_scene=instance
 if not check(await wait_for(func():return instance.mode=="menu" and is_instance_valid(instance.menu)) and not instance.saving_allowed,"isolated production front menu"):return
 instance.campaign_day=day
 instance.shift=Night.create_shift(0,1234567+day)
 instance.shift.night[Campaign.KEY]=Campaign.create(day)
 instance._mount_shift()
 if not check(await wait_for(func():return is_instance_valid(instance.table) and not instance.table.has_meta("guard_warming"),60000),"production guard prewarm"):return
 # Use the actual terminal then normal phone call timing. No artificial
 # campaign pickup or fake item record enters the scene.
 if not await brief(instance):return
 if not await pick_company(instance,day):return
 print("NIGHT_SHIFT_COMPANY_LOAN_VISUAL_OK")
 instance.queue_free();current_scene=null
 for i in 6:await process_frame
 quit(0)
