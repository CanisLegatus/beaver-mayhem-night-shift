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
 # Software GL on CI takes minutes to render all ~70 independent warm
 # bearings. The headless full route covers the live lifecycle. For these
 # two art captures alone, cancel the deferred loading veil *before* its
 # first pass (no poses/material changes have occurred), while retaining
 # the identical actual scene, lights, meshes, HUD and pickup code.
 var t=instance.table
 var warm=t.find_child("GuardShiftLoading",true,false)
 if is_instance_valid(warm):
  warm.free()
  t.remove_meta("guard_warming");t.process_mode=Node.PROCESS_MODE_INHERIT
 if not check(is_instance_valid(t) and t.is_visible_in_tree() and not t.has_meta("guard_warming"),"actual mounted guard scene, render-only warmup skipped in QA"):return
 for i in 4:await process_frame
 if not check(focus_terminal(t) and t.check_in(),"actual check-in"):return
 # Capture the still-shipped kit via the normal physical action. The full
 # headless route separately verifies telephone timing and reporting.

 if not await pick_company(instance,day):return
 print("NIGHT_SHIFT_COMPANY_LOAN_VISUAL_OK")
 instance.queue_free();current_scene=null
 for i in 6:await process_frame
 quit(0)
