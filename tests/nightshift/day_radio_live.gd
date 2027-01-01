extends SceneTree
const Clock=preload("res://scripts/jobs/guard_shift_policy.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
const D=preload("res://scripts/nightshift/day_director.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var fails:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:fails+=1;printerr("FAIL day radio: ",label)
func frames(n:=3)->void:
 for i in n:await process_frame
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func tap(button:Control)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new();event.index=0;event.position=button.get_global_rect().get_center();event.pressed=pressed;root.push_input(event,true)
  await process_frame
 await frames()
func _initialize()->void:_test.call_deferred()
func _test()->void:
 root.size=Vector2i(1200,540);Input.emulate_mouse_from_touch=false
 var game=load("res://scenes/main.tscn").instantiate();game.saving_allowed=false;root.add_child(game);await frames()
 game.shift=Watch.create_shift(0,735);game.shift.night.campaign=Campaign.create(1)
 D.ensure(game.shift.night,{"radio":[{"id":"dispatch_early","time":"20:15","caller":"Палыч","text":"Проверка связи, приём.","duration":6.},{"id":"dispatch_second","time":"20:18","text":"Второе сообщение.","duration":3.}]})
 Loan.prepare(game.shift.night,game.inventory,game.card_games)
 game.show_menu();await frames();await tap(game.menu.find_child("Continue",true,false))
 if not await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table) and not game.table.has_meta("guard_warming")):
  check(false,"mounted actual Continue route");quit(1);return
 var t=game.table
 check(Context.checked_in(t),"physical check-in")
 var first:float=Clock.at_clock("20:15",Watch.duration(t.night));var second:float=Clock.at_clock("20:18",Watch.duration(t.night))
 t.night.seconds=first-.05;D.advance(t.night);t._radio_events()
 check(D.radio_status(t.night).is_empty() and not t.supply.props.radio_voice.playing,"no early audio")
 t.night.seconds=first;D.advance(t.night);t._radio_events()
 check(D.radio_status(t.night).id=="dispatch_early","actual scene consumes authored dispatch")
 check(t.radio_caption.visible and "Палыч · Проверка связи, приём."==t.radio_caption.text,"physical radio shows precise authored text")
 check(t.supply.props.radio_voice.playing and t.supply.props.radio_voice.stream!=null and not t.supply.props.radio_voice.stream.resource_path.is_empty(),"existing recorded positional voice actually plays")
 var stream:AudioStream=t.supply.props.radio_voice.stream
 t.night.seconds=second;D.advance(t.night);t._radio_events()
 check(D.radio_status(t.night).id=="dispatch_early" and t.night.day_director.events[1].status=="queued","second transmission queues while first in progress")
 check(t.supply.props.radio_voice.stream==stream,"no voice reset on overlap")
 var before:Dictionary=bytes_to_var(var_to_bytes(t.night))
 check(Watch.valid(before) and D.radio_status(before).id=="dispatch_early","radio outcome survives serialization")
 t.night.seconds=first+6.01;t.supply.props.radio_voice.stop();D.advance(t.night);t._radio_events()
 check(D.radio_status(t.night).id=="dispatch_second","second real transmission plays after first")
 check(t.radio_caption.visible and "Второе сообщение." in t.radio_caption.text,"second caption exact")
 t.night.seconds=first+10.;t.supply.props.radio_voice.stop();D.advance(t.night);t._radio_events()
 check(D.radio_status(t.night).is_empty() and t.night.day_director.events[0].status=="done" and t.night.day_director.events[1].status=="done","both consumed once")
 check(Watch.valid(t.night),"final save valid")
 game.queue_free();await frames();print("DAY_RADIO_LIVE %d/%d"%[checks-fails,checks]);quit(0 if fails==0 else 1)
