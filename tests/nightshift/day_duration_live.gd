extends "res://tests/nightshift/physical_loan_live.gd"
## A test-only authored 20-minute Day 2, mounted from real continue menu.
## No new production chapter, save isolation, actual physical check-in + HUD.
const Config=preload("res://scripts/nightshift/day_config.gd")
const Director=preload("res://scripts/nightshift/day_director.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var save_path:="user://day-duration-live-%d.dat"%Time.get_ticks_usec()
func test_minutes()->int:return 20
func _test()->void:
 root.size=Vector2i(1200,540);Input.emulate_mouse_from_touch=true
 var g=load("res://scenes/main.tscn").instantiate()
 g.save_path=save_path;root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"real menu"):return
 var author:=Config.DAYS.duplicate(true)
 var minutes:=test_minutes()
 var span:=float(minutes)*60.
 author[2].duration_minutes=minutes
 g.campaign_day=2;g.serial=2;g.completed=1;g.saving_allowed=true
 g.shift=Night.create_shift(0,999,Config.duration_for(author,2))
 g.shift.night.campaign=Campaign.create(2)
 Director.ensure(g.shift.night);Loan.prepare(g.shift.night,g.inventory,g.card_games)
 g.show_menu();g.save_local()
 await process_frame
 await tap(g.menu.find_child("Continue",true,false))
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table) and not g.table.has_meta("guard_warming"),60000),"real continued guard scene"):return
 var t=g.table
 if not ck(t.checkin_waiting() and Night.duration(t.night)==span and t.shift_countdown.text==Night.countdown_text(t.night),"authored-duration HUD before check-in"):return
 var head=t.head_look
 Input.emulate_mouse_from_touch=false
 aim(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 if not ck(head.tool=="checkin","real terminal reachable"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return Campaign.active(t.night)),"real shift check-in"):return
 t.set_process(false)
 var elapsed:=2400. if minutes>24 else 60.
 Night.tick(t.night,elapsed-t.night.seconds)
 t._refresh_watch()
 if not ck(t.shift_countdown.text==Night.countdown_text(t.night) and t.night.seconds==elapsed,"real countdown follows authored duration"):return
 if minutes>24:
  t.sky.update_sky(t.night.seconds,span,t.night.clock_profile)
  if not ck(Night.clock(t.night)=="11:12" and t.sky.solar_elevation>30. and t.shift_countdown.text.contains("16:00:00"),"real second-day sunlight and 16-hour remaining countdown"):return
 var before:Dictionary=t.night.day_director.duplicate(true)
 g.save_local();g._return_to_front()
 if not ck(await wait_for(func():return g.mode=="menu"),"real menu exit with save"):return
 g.shift={};g.restore_local()
 if not ck(Night.duration(g.shift.night)==span and g.shift.night.seconds==elapsed and g.shift.night.day_director==before,"cold disk resume preserves duration and plan; config is still default 14"):return
 g.menu.continue_requested.emit()
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table) and not g.table.has_meta("guard_warming"),60000),"actual continue from cold save"):return
 if not ck(g.table.shift_countdown.text==Night.countdown_text(g.table.night) and Night.duration(g.table.night)==span,"restored HUD remains on configured clock"):return
 g.saving_allowed=false;g.queue_free();await process_frame;await process_frame
 DirAccess.remove_absolute(save_path)
 print("DAY_DURATION_LIVE ",passed,"/",passed+failed)
 quit(int(failed>0))
