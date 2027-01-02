extends SceneTree
const Inventory=preload("res://scripts/nightshift/local_inventory.gd")
var checks:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1
 if not ok:printerr("FAIL "+label);quit(1)
 else:print("OK "+label)
 return ok
func wait_for(pred:Callable,ms:int=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms*(5 if "--kit-render-direct" in OS.get_cmdline_user_args() else 1)
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return bool(pred.call())
func tap(b:Button)->void:
 var at:=b.get_global_rect().get_center()
 var e:=InputEventScreenTouch.new();e.index=7;e.position=at;e.pressed=true
 root.push_input(e,true);await process_frame
 var up:=InputEventScreenTouch.new();up.index=7;up.position=at;up.pressed=false
 root.push_input(up,true);await process_frame
func aim(t,target:Vector3,pos:Vector3)->void:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func capture(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("CAPTURE_DIR")+"/"+name+".png")
# Native screenshot-only branch: mount the same production table with
# identical materials/camera/HUD. The full actual menu/apartment/check-in
# path and logic are verified separately, including warmup in the headless
# test. We omit the costly prewarm pass here only because llvmpipe cannot
# finish it in 180s; no graphics quality or game state is substituted.
func direct_mount(g)->void:
 g._clear_pause_hud();g._clear_menu();g._dispose(g.day_intro);g.day_intro=null
 g._dispose(g.home_room);g.home_room=null;g.mode="shift";g.sound.set_menu(false)
 var source:Script=load("res://scripts/jobs/freecell_table.gd")
 g.table=source.new();g.add_child(g.table)
 var table=g.table
 table.durak_wallet.assign([func()->int:return g.money,func(delta:int)->bool:
  if g.money+delta<0:return false
  g.money+=delta;return true])
 table.supply_stock=g.guard_stock;table.card_games=g.card_games;table.bind_book_inventory(g)
 table.connect("game_victory",g.campaign_record_win);table.setup(g.shift,g._guard_action,g.low_quality)
 table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);g._fit_shift_frame();g._install_pause_hud(table)
 var hud_script:Script=load("res://scripts/nightshift/campaign_hud.gd")
 g.campaign_hud=hud_script.new();g.campaign_hud.setup(g,table);g.add_child(g.campaign_hud)
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var i:=Inventory.new()
 var a:=i.grant_game_kit("fifteen",true,"company")
 var b:=i.grant_game_kit("cards52")
 var c:=i.grant_game_kit("shogi")
 var small:=i.grant_game_kit("cards36")
 if not ck(not i.carried_game_kits("solo").any(func(r):return r.id==small) and i.carried_game_kits("multi").any(func(r):return r.id==small),"36 pack not in incompatible solo picker"):return
 if not ck(not a.is_empty() and i.game_kit(a).location=="company","company creates physical loan only"):return
 if not ck(not i.place_game_kit(a,"solo") and i.take_game_kit(a) and not i.take_game_kit(a),"no duplicate pickup"):return
 if not ck(not i.place_game_kit(c,"solo") and i.place_game_kit(a,"solo") and not i.place_game_kit(b,"solo") and not i.place_game_kit(a,"multi"),"one compatible kit per table"):return
 if not ck(i.place_game_kit(c,"multi") and i.take_game_kit(a),"multi independent, retrieve solo"):return
 var j:=Inventory.new();j.restore(i.snapshot())
 if not ck(j.game_kit_at("multi").id==c and j.game_kit(a).location=="inventory" and j.revoke_game_kit(a) and not j.revoke_game_kit(c),"save reload loan and personal isolated"):return
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual front menu"):return
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 if not ck(await wait_for(func():return g.mode=="apartment"),"actual apartment"):return
 var apt=g.home_room
 apt.body.position=Vector3(-.84,0.,4.57);apt.yaw=PI;apt.pitch=0.;apt._apply_look()
 await physics_frame
 if not ck(apt.interact(),"real door exits apartment"):return
 if "--kit-render-direct" in OS.get_cmdline_user_args():direct_mount(g)
 if not ck(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table),60000),"real shift mounted"):return
 var t=g.table
 if not ck(await wait_for(func():return not t.has_meta("guard_warming"),180000),"real shift prewarmed"):return
 var head=t.head_look;var walk=head.walk
 aim(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 if not ck(head.tool=="checkin" and t.check_in(),"actual check-in"):return
 if not ck(not is_instance_valid(t.intellectual_venue.cabinet),"no cabinet"):return
 t.open_table_kit("solo")
 if not ck(not t.guard_overlay_open(),"without kit there is no play menu"):return
 var id:String=g.inventory.grant_game_kit("fifteen")
 var deck:String=g.inventory.grant_game_kit("cards52")
 var multi:String=g.inventory.grant_game_kit("domino")
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false);walk.active=true;walk.sit()
 if not ck(await wait_for(func():return not t.view_in_motion),"sit settles"):return
 head.refresh()
 if not ck(head.tool=="table_solo","actual desk context"):return
 await tap(head.primary)
 if not ck(t.guard_overlay_kind=="kit_picker","actual desk picker"):return
 if not ck(t.guard_overlay.size.y<300. and t.notice.text.is_empty(),"compact kit picker and stale toast cleared"):return
 await capture("01_kit_picker")
 var pick:Button
 for n in t.guard_overlay.find_children("*","Button",true,false):
  if n.text.begins_with("Пятнашки"):pick=n
 if not ck(is_instance_valid(pick),"owned Fifteen shown"):return
 await tap(pick)
 var venue=t.intellectual_venue
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not t.view_in_motion,12000),"physical Fifteen mounted"):return
 if not ck(venue.host.record.id==id and g.inventory.game_kit_at("solo").id==id and t.dogs_button.visible and t.salt.toggle.visible,"same instance and radial controls"):return
 await capture("02_fifteen")
 var st:Dictionary=venue.host.record.state.duplicate(true)
 t.close_guard_overlay()
 if not ck(is_instance_valid(venue.parked_host) and venue.parked_host.record.state==st,"parked physical game"):return
 if not ck(t.take_table_kit("solo") and g.inventory.game_kit(id).location=="inventory","take kit to bag"):return
 if not ck(t._place_table_kit(deck,"solo"),"place owned 52-card pack"):return
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and not t.view_in_motion),"card catalog mounted"):return
 if not ck(t.card_game_host.deck_supports(52) and not t.card_game_host.deck_supports(104) and t.card_game_host.deck_supports(36),"52 pack cannot start two pack solitaire"):return
 var compact_catalog=t.card_game_host.catalog
 if not ck(compact_catalog.compact_choices and compact_catalog.size.x<root.size.x*.65 and compact_catalog.size.y<root.size.y*.8,"20:9 compact card choice over scene"):return
 root.size=Vector2i(960,540);await process_frame;await process_frame
 if not ck(compact_catalog.get_global_rect().position.x>=0. and compact_catalog.get_global_rect().end.x<=root.size.x and compact_catalog.size.x<root.size.x*.65,"16:9 choice within safe screen bounds"):return
 root.size=Vector2i(1200,540);await process_frame;await process_frame
 await capture("03_card_catalog")
 t.close_guard_overlay()
 if not ck(not g.inventory.place_game_kit(deck,"multi") and t.take_table_kit("solo"),"same deck not both tables"):return
 if not ck(t._place_table_kit(id,"solo"),"replace same Fifteen"):return
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not t.view_in_motion),"reopen same puzzle"):return
 if not ck(venue.host.record.state==st,"unchanged game state after take/place"):return
 t.close_guard_overlay()
 if not ck(g.inventory.game_kit_at("solo").id==id and g.inventory.place_game_kit(multi,"multi"),"separate multi board placement"):return
 aim(t,Vector3(1.65,.414,-2.25),Vector3(.92,.032,-2.25))
 if not ck(head.tool=="dog_cards","actual second table reticle"):return
 await tap(head.primary)
 if not ck(await wait_for(func():return is_instance_valid(venue.host) and venue.host._ready_session and not t.view_in_motion,12000),"actual second table domino board"):return
 if not ck(venue.host.record.id==multi and g.inventory.game_kit_at("solo").id==id and is_instance_valid(venue.parked_host),"independent physical boards coexist"):return
 await capture("04_domino")
 t.close_guard_overlay()
 if not ck(is_instance_valid(venue.multi_host) and is_instance_valid(venue.parked_host),"both boards physically parked"):return
 if not ck(t.take_table_kit("multi") and g.inventory.game_kit_at("solo").id==id,"remove only multi board"):return
 if not ck(t._place_table_kit(deck,"multi"),"place existing deck at dog table"):return
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and not t.view_in_motion),"multi compatible card catalog"):return
 var catalog=t.card_game_host.catalog
 var rows:Array=catalog.games
 if not ck(rows.any(func(r):return r.id=="whist") and not rows.any(func(r):return r.id=="freecell"),"actual multi excludes solitaire"):return
 var whist_button:Button
 for n in catalog.grid.get_children():
  if n is Button and n.tooltip_text=="Вист":whist_button=n
 if not ck(is_instance_valid(whist_button),"real Whist button visible in compact catalog"):return
 await tap(whist_button);await process_frame
 if not ck(is_instance_valid(catalog.launch) and catalog.launch.visible,"compact game details launch visible"):return
 await tap(catalog.launch)
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and t.card_game_host.session!=null and not t.view_in_motion,15000),"actual Whist session"):return
 var deal:Dictionary=t.card_game_host.session.data.duplicate(true)
 if not ck(t.card_games.slots.has("guard:kit:%s:multi"%deck),"namespaced physical session"):return
 t.close_guard_overlay();t.take_table_kit("multi")
 if not ck(g.inventory.game_kit(deck).location=="inventory" and t.card_games.slots.has("guard:kit:%s:multi"%deck),"retrieval retains card session"):return
 if not ck(t._place_table_kit(deck,"multi"),"replace same pack"):return
 if not ck(await wait_for(func():return is_instance_valid(t.card_game_host) and t.card_game_host.session!=null and not t.view_in_motion),"same deck restores session"):return
 if not ck(t.card_game_host.session.data.id==deal.id,"same real card game identity"):return
 await capture("05_whist")
 if DisplayServer.get_name()=="headless":
  t.close_guard_overlay();g._capture_shift()
  var path:="user://kit-test-save.dat";g.save_path=path;g.saving_allowed=true;g.save_local();g.saving_allowed=false
  if not ck(FileAccess.file_exists(path),"actual save written"):return
  current_scene=null;g.queue_free();g=null
  await process_frame;await process_frame
  var restored=load("res://scenes/main.tscn").instantiate();restored.save_path=path;root.add_child(restored);current_scene=restored
  restored.restore_local()
  if not ck(restored.inventory.game_kit_at("solo").id==id and restored.inventory.game_kit_at("multi").id==deck and restored.inventory.game_kit(multi).location=="inventory","cold restore multiple owned kits without duplication"):return
  if not ck(restored.card_games.slots.has("guard:kit:%s:multi"%deck),"cold restore exact card namespace"):return
  restored.continue_shift()
  if not ck(await wait_for(func():return is_instance_valid(restored.table) and not restored.table.has_meta("guard_warming"),30000),"cold mount guard from actual save"):return
  if not ck(await wait_for(func():return is_instance_valid(restored.table.intellectual_venue.parked_host) and restored.table.multi_parked(),10000),"cold mount both physical boards"):return
  if not ck(restored.table.intellectual_venue.parked_host.record.state==st,"cold restored Fifteen state"):return
 print("NIGHTSHIFT_INVENTORY_KITS_OK ",checks)
 quit(0)
