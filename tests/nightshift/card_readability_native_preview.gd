extends SceneTree
# Controlled production table art fixture; no camera/lighting cheats.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const IStore=preload("res://scripts/intellectual/shared/store.gd")
const Classic=preload("res://scripts/cards/classic/provider.gd")
const Prefer=preload("res://scripts/cards/preferans/provider.gd")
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
 await shot("00-legacy-freecell")
 t.open_card_games("solo")
 if not check(is_instance_valid(t.card_game_host),"actual card host mounted"):quit(1);return
 await wait_for(func():return not t.view_in_motion);await frames(3)
 t.card_game_host._start_async("klondike","draw1","random",32,0)
 if not check(await _await_game(),"actual seeded Klondike"):quit(1);return
 await create_timer(.8).timeout
 await shot("01-klondike")
 # Same real layout/camera, genuine ten-column provider view.
 var spider:Dictionary=Classic.new_game("spider","1suit",827,{"mode":"random"})
 t.card_spatial_surface.show_view(Classic.view(spider,0),false);await frames(5)
 await shot("02-spider")
 # Restore host observation before leaving to preserve the same slot.
 t.card_spatial_surface.show_view(t.card_game_host.session.observe(0),false)
 t.close_guard_overlay();await wait_for(func():return not t.view_in_motion)
 t.open_card_games("multi")
 await wait_for(func():return is_instance_valid(t.card_game_host) and not t.view_in_motion)
 t.card_game_host._start_async("preferans","sochi","random",42,0)
 if not check(await _await_game(),"actual seeded Preferans"):quit(1);return
 await create_timer(.8).timeout
 await shot("03-preferans")
 t.close_guard_overlay();await wait_for(func():return not t.view_in_motion)
 t.dog_view=false;t.head_look.walk.active=false;t._switch_guard_view("desk",false);await frames(3)
 var venue=t.intellectual_venue
 var rec:=IStore.create(venue.data,"guard","workbench","fifteen",123)
 if not check(not rec.is_empty() and venue.open_kit(rec.id,"solo"),"actual Fifteen guard venue"):quit(1);return
 if not check(await wait_for(func():return is_instance_valid(venue.host) and is_instance_valid(venue.host.surface) and not venue.host.busy() and not t.view_in_motion),"actual Fifteen rendered"):quit(1);return
 await shot("04-fifteen")
 t.close_guard_overlay();await wait_for(func():return not t.view_in_motion)
 var domino:=IStore.create(venue.data,"guard","multi","domino",92)
 if not check(not domino.is_empty() and venue.open_kit(domino.id,"multi"),"actual Domino guard venue"):quit(1);return
 if not check(await wait_for(func():return is_instance_valid(venue.host) and is_instance_valid(venue.host.surface) and not venue.host.busy() and not t.view_in_motion),"actual Domino rendered"):quit(1);return
 await shot("05-domino")
 if DisplayServer.get_name()!="headless":
  # Genuine salon stage, stock and dealing animations, same camera as play.
  host.queue_free();await frames(3)
  var salon=preload("res://scripts/twenty_one/stage.gd").new();root.add_child(salon);salon.setup()
  salon.deal(8,false,false);salon.deal(13,false,false);salon.deal(25,true,false);salon.deal(35,true,true)
  await create_timer(.8).timeout
  await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  if not check(img!=null and not img.is_empty() and img.save_png(out.path_join("06-salon.png"))==OK,"actual salon image"):quit(1);return
 print("TABLETOP_VISUAL_PROOF_COMPLETE")
 quit()
