extends SceneTree
# Controlled production table art fixture; no camera/lighting cheats.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const IStore=preload("res://scripts/intellectual/shared/store.gd")
const Classic=preload("res://scripts/cards/classic/provider.gd")
const Prefer=preload("res://scripts/cards/preferans/provider.gd")
const CardVisual=preload("res://scripts/cards/spatial/card_visual_3d.gd")
class SoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=SoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class HostContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
var t:Control
var out:String
func _initialize()->void:_test.call_deferred()
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func frames(n:=2)->void:
 for i in n:await process_frame
func check(ok:bool,what:String)->bool:
 if not ok:printerr("FAIL PROOF ",what)
 else:print("PROOF OK ",what)
 return ok
func shot(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 for i in 3:
  await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if not check(img!=null and not img.is_empty() and img.save_png(out.path_join(name+".png"))==OK,name):
  quit(1)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 print("ACTUAL NATIVE FRAME ",name)
func _await_game()->bool:
 return await wait_for(func():return is_instance_valid(t.card_game_host) and t.card_game_host._page=="game" and not t.view_in_motion)
func _test()->void:
 root.size=Vector2i(960,450)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="/tmp/ns-card-proof"
 DirAccess.make_dir_recursive_absolute(out)
 var hand:=Watch.create_shift(0,13);hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await frames(3);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(2)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 if not check(Context.checked_in(t),"real checkin"):quit(1);return
 t.night.seconds=35.;t.attention.state.energy=1.
 for i in [7,8]:
  if (t.power_grid.mask()&(1<<i))==0:t.toggle_guard_breaker("breaker_"+str(i))
 t._refresh_environment();t._refresh_watch()
 t.open_card_games("solo")
 if not check(is_instance_valid(t.card_game_host),"actual card host mounted"):quit(1);return
 await wait_for(func():return not t.view_in_motion);await frames(3)
 t.card_game_host._start_async("klondike","draw1","random",276,0)
 if not check(await _await_game(),"actual seeded Klondike"):quit(1);return
 await create_timer(.8).timeout
 var before:Dictionary=t.card_game_host.session.snapshot()
 var cards:Dictionary=t.card_spatial_surface._active
 for id:int in [38,49,37,36,39]:
  if not check(cards.has("c%d"%id) and cards["c%d"%id].visible,"actual illustrated face "+str(id)):quit(1);return
 await shot("01-institute-R3-live-legal-deal")
 # Supplemental test inspection only: same real physical deal, geometry,
 # materials and scene light, camera close for print detail.
 var saved_pose:Transform3D=t.camera.transform;var saved_fov:float=t.camera.fov
 # Freeze only the QA scene controller, not the renderer, so the real
 # gaze rig does not override the dedicated print-inspection camera.
 t.set_process(false);t.head_look.set_process(false);t.head_look.walk.set_physics_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.space.process_mode=Node.PROCESS_MODE_DISABLED
 # Supplementary developer inspection: all 12 production physical court
 # meshes, not a game state, arranged on the actual same illuminated felt.
 t.card_spatial_surface.hide()
 var inspection:=Node3D.new();inspection.name="QA_ONLY_COURT_DECK_INSPECTION";t.space.add_child(inspection)
 inspection.global_transform=t.card_spatial_surface.global_transform
 for row in 3:
  for suit in 4:
   var id:int=suit*13+10+row
   var card:Node3D=CardVisual.make(id,id,false);inspection.add_child(card)
   card.scale=Vector3.ONE*.105
   card.position=Vector3((suit-1.5)*.123,.001,(row-1)*.164)
 t.cozy.mark_room(inspection)
 var focus:=inspection.global_position;var eye:=focus+Vector3(0,.59,.025)
 t.camera.transform=Transform3D(Basis.looking_at(focus-eye,Vector3.UP),eye);t.camera.fov=51.
 await shot("02-institute-R3-twelve-courts-test-inspection")
 for row in 3:
  focus=inspection.to_global(Vector3(0,.001,(row-1)*.164))
  eye=focus+Vector3(0,.34,.025)
  t.camera.transform=Transform3D(Basis.looking_at(focus-eye,Vector3.UP),eye)
  await shot(["03-institute-R3-J-test-inspection","04-institute-R3-Q-test-inspection","05-institute-R3-K-test-inspection"][row])
 inspection.queue_free();t.card_spatial_surface.show()
 t.camera.transform=saved_pose;t.camera.fov=saved_fov
 if not check(t.card_game_host.session.snapshot().state==before.state,"visual inspection preserved legal session"):quit(1);return
 print("TABLETOP_VISUAL_PROOF_COMPLETE")
 quit()
