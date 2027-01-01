extends "res://tests/nightshift/physical_loan_live.gd"
## Native 3D review fixture on the production mounted guard table.
## Bypasses only warmup presentation and test travel, never substitutes
## geometry/materials/viewport/camera. Actual issued object + actual host.
const Night=preload("res://scripts/jobs/guard_night.gd")
const Director=preload("res://scripts/nightshift/day_director.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
var out:="/tmp/ns-mm-lo-captures"
func mounted_capture(t,name:String)->bool:
 if DisplayServer.get_name()=="headless":return true
 # The virtual X11 machine does not always emit post-draw for overlapping
 # windows. Submit a genuine frame explicitly, then read the game's exact
 # existing player viewport. No camera, scene, lighting or quality tricks.
 t.viewport.disable_3d=false;t.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 print("DRAW BEGIN ",name," viewport=",t.viewport.size)
 RenderingServer.force_draw(false)
 print("DRAW END ",name)
 var img:Image=t.viewport.get_texture().get_image()
 var good:bool=img!=null and not img.is_empty() and img.save_png(out.path_join(name+".png"))==OK
 print("PUZZLE CAPTURE ",name," ",img.get_size()," draws/triangles ",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"/",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
 t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 return good
func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 DirAccess.make_dir_recursive_absolute(out)
 root.size=Vector2i(1200,540);Input.emulate_mouse_from_touch=false
 RenderingServer.render_loop_enabled=false
 for day:int in [2,3]:
  var g=load("res://scenes/main.tscn").instantiate();g.saving_allowed=false;root.add_child(g);current_scene=g
  await process_frame
  g._clear_menu();g.mode="shift";g.campaign_day=day;g.serial=day
  g.shift=Night.create_shift(27,27)
  g.shift.night[Campaign.KEY]=Campaign.create(day);Director.ensure(g.shift.night)
  var id:String=Loan.prepare(g.shift.night,g.inventory,g.card_games)
  var t:=Table.new();g.add_child(t);g.table=t
  t.durak_wallet.assign([func():return g.money,func(_delta:int):return true])
  t.supply_stock=g.guard_stock;t.card_games=g.card_games;t.bind_book_inventory(g);t.setup(g.shift,g._guard_action,false)
  g._mount_company_cell();t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  g._fit_shift_frame();g._install_shift_huds()
  t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
  await process_frame
  if not ck(Context.checked_in(t),"production check-in day %d"%day):return
  for i in [7,8]:
   if (t.power_grid.mask()&(1<<i))==0:t.toggle_guard_breaker("breaker_"+str(i))
  t.night.seconds=Campaign.CALL_AFTER
  if not ck(Campaign.advance(t.night) and Campaign.answer(t.night),"actual briefing transition"):return
  if not ck(Loan.unlock(t.night,Loan.code(t.night)),"real safe code transaction"):return
  t.company_cell.refresh()
  if not ck(await wait_for(func():return t.company_cell.available()),"actual issued case accessible"):return
  if not ck(Loan.pickup(t.night,g.inventory),"real inventory issuance"):return
  t.company_cell.refresh()
  if not ck(g.inventory.place_game_kit(id,"solo"),"real inventory placement"):return
  if not ck(t.intellectual_venue.open_kit(id,"solo"),"real venue opens kit"):return
  var venue=t.intellectual_venue
  if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not venue.host.busy() and not t.view_in_motion),"focused existing workbench"):return
  var host=venue.host
  if not ck(host.record.id==id and host.record.variant==("code4" if day==2 else "4x4"),"exact issued variant"):return
  if day==2:
   for c in [0,1,2,3]:
    if not ck(host.action_requested({"type":"peg","color":c}) and await wait_for(func():return not host.busy()),"legal peg"):return
   if not ck(host.action_requested({"type":"submit"}) and await wait_for(func():return not host.busy()),"legal guess + feedback"):return
   if host.record.state.status=="playing":
    for c in [4,5]:
     if not ck(host.action_requested({"type":"peg","color":c}) and await wait_for(func():return not host.busy()),"next draft"):return
  else:
   if not ck(host.action_requested({"type":"press","cell":5}) and await wait_for(func():return not host.busy()),"legal lamp press"):return
  if not ck(await wait_for(func():return not t.view_in_motion),"actual board camera settled"):return
  if not ck(mounted_capture(t,"day%d-workbench-viewport"%day),"native board view day %d"%day):return
  # Put the game back on the desk and use the actual seated head's free
  # look, rather than orbiting a studio camera or hiding surroundings.
  t.close_guard_overlay()
  if not ck(await wait_for(func():return not t.view_in_motion and is_instance_valid(venue.parked_anchor)),"actual board parked in room"):return
  var head=t.head_look
  if not head.looking:head._start_look()
  var peg_target:Vector3=venue.parked_anchor.global_position+Vector3(0,.058,0)
  head._angles(Basis.looking_at(peg_target-head.wanted.origin,Vector3.UP));head._target()
  for i in 18:head.step(.05)
  if not ck(mounted_capture(t,"day%d-seated-look"%day),"ordinary free-look angle day %d"%day):return
  g.saving_allowed=false;g.queue_free();await process_frame;await process_frame
 print("PUZZLE MOUNTED CAPTURE ",passed,"/",passed+failed)
 RenderingServer.render_loop_enabled=true
 quit(int(failed>0))
