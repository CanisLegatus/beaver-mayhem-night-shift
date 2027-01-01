extends "res://tests/nightshift/physical_loan_live.gd"
## Native production scene review, not a studio render: actual campaign
## issuance, existing guard desk, current focused camera, real rule actions.
## Run on desktop GL with -- --day=2/3 --out=/tmp/puzzle-captures.
var chapter:=2
var out:="user://puzzle-captures"
func target_day()->int:return chapter
func native_capture(t,name:String)->bool:
 if DisplayServer.get_name()=="headless":return true
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 for i in 3:
  await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 var ok:=img!=null and not img.is_empty() and img.save_png(out.path_join(name+".png"))==OK
 print("PUZZLE CAPTURE ",name," ",img.get_size()," draws/triangles ",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"/",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
 t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 return ok
func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--day="):chapter=int(arg.trim_prefix("--day="))
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 DirAccess.make_dir_recursive_absolute(out)
 root.size=Vector2i(1200,540);Input.emulate_mouse_from_touch=true
 var g=load("res://scenes/main.tscn").instantiate();g.saving_allowed=false;root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual front menu"):return
 # The shipping technical day menu calls this same entry point. It skips
 # apartment travel but does not replace the guard, campaign or issued kit.
 # Only software-GL warmup drawing is disabled (not gameplay rendering).
 g.start_test_day(chapter)
 if not ck(await wait_for(func():return is_instance_valid(g.table),60000),"technical entry mounts actual guard"):return
 var t=g.table
 t.viewport.disable_3d=true
 if not ck(await wait_for(func():return g.mode=="shift" and not t.has_meta("guard_warming"),240000),"real warmed technical chapter"):return
 t.viewport.disable_3d=false;t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 Input.emulate_mouse_from_touch=false
 var head=t.head_look
 var id:String=g.campaign_loan_id()
 if not ck(not id.is_empty() and g.campaign_loan_record().location=="company","issued kit in real safe"):return
 aim(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 await tap(head.primary)
 if not ck(await wait_for(func():return Campaign.active(t.night)),"actual check-in transaction"):return
 # Match the existing daytime/early-shift light, switch on the real room
 # fixtures with the ordinary breakers. No screenshot-only lighting.
 for i in [7,8]:
  if (t.power_grid.mask()&(1<<i))==0:t.toggle_guard_breaker("breaker_"+str(i))
 t.night.seconds=Campaign.CALL_AFTER
 if not ck(await wait_for(func():return Campaign.current(t.night).phase=="ringing"),"briefing rings"):return
 var phone:Vector3=t.supply.props.phone.global_position
 aim(t,phone,Vector3(-1.27,.032,-3.12));await tap(head.primary)
 if not ck(await wait_for(func():return Campaign.current(t.night).phase=="assigned"),"briefing answered"):return
 if not ck(focus_safe(t) and head.primary.text=="Ввести код","physical safe target"):return
 await tap(head.primary)
 if not ck(t.guard_overlay_kind=="safe_code","actual keypad"):return
 for digit:String in Loan.code(t.night):await tap(button(t.guard_overlay,digit))
 await tap(button(t.guard_overlay,"✓"))
 if not ck(await wait_for(func():return Loan.opened(t.night) and not t.guard_overlay_open() and t.company_cell.available()),"opened issued safe"):return
 if not ck(focus_safe(t) and head.primary.text=="Взять футляр","physical kit visible before pickup"):return
 if not ck(await native_capture(t,"day%d-safe"%chapter),"real safe frame"):return
 await tap(head.primary)
 if not ck(g.inventory.game_kit(id).location=="inventory","same kit carried"):return
 focus_desk(t);await tap(head.primary)
 if not ck(t.guard_overlay_kind=="kit_picker","actual physical context picker"):return
 var title:="Mastermind · выдано" if chapter==2 else "Lights Out · выдано"
 await tap(button(t.guard_overlay,title))
 var venue=t.intellectual_venue
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not venue.host.busy() and not t.view_in_motion),"issued kit mounts on real workbench"):return
 var host=venue.host
 if not ck(host.record.id==id and host.record.variant==("code4" if chapter==2 else "4x4"),"exact issued variant"):return
 if chapter==2:
  for c in [0,1,2,3]:
   if not ck(host.action_requested({"type":"peg","color":c}) and await wait_for(func():return not host.busy()),"legal physical peg"):return
  if not ck(host.action_requested({"type":"submit"}) and await wait_for(func():return not host.busy()),"legal feedback row"):return
  if host.record.state.status=="playing":
   for c in [4,5]:
    if not ck(host.action_requested({"type":"peg","color":c}) and await wait_for(func():return not host.busy()),"legal next draft"):return
 else:
  if not ck(host.action_requested({"type":"press","cell":5}) and await wait_for(func():return not host.busy()),"legal physical lamp press"):return
 if not ck(await wait_for(func():return not t.view_in_motion),"regular focused board camera settled"):return
 if not ck(await native_capture(t,"day%d-workbench"%chapter),"actual focused real board frame"):return
 print("PUZZLE INSTRUMENTS CAPTURE ",chapter,": ",passed,"/",passed+failed)
 g.queue_free();await process_frame;quit(int(failed>0))
