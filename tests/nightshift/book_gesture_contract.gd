extends SceneTree
const G=preload("res://scripts/systems/book_gesture.gd")
var checks:=0
var failures:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:
  failures+=1
  printerr("FAIL ",label)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 for profile in [G.Profile.CARD,G.Profile.GUARD,G.Profile.VENUE,G.Profile.PORTABLE,G.Profile.FULLSCREEN]:
  var g=G.new(profile)
  var closed:bool=profile!=G.Profile.FULLSCREEN
  ck(g.begin("body",closed),"begin "+str(profile))
  ck(not g.begin("outside",closed),"second press rejected")
  ck(g.finish(Vector2.ZERO,10,closed,false,true)=="tap","tap "+str(profile))
  g.begin("body",false)
  g.motion(Vector2(-90,0),false)
  ck(g.finish(Vector2(-90,0),20,false,false,true)=="next","next "+str(profile))
  g.begin("outside",closed)
  ck(g.finish(Vector2(0,100),20,closed,false,false)==("dismiss" if closed else "close"),"outside dismiss "+str(profile))
  g.begin("body",closed)
  g.motion(Vector2(0,100),closed)
  ck(g.finish(Vector2(0,100),20,closed,false,true)=="","body not dismiss "+str(profile))
  g.begin("body",closed)
  g.cancel()
  ck(g.finish(Vector2.ZERO,10,closed,false,true)=="","cancel never taps "+str(profile))
  ck(g.begin("body",closed),"next press after cancel")
  g.cancel()
 var card=G.new(G.Profile.CARD)
 card.begin("body",true)
 ck(card.motion(Vector2(8,0),true)==Vector2.ZERO,"card accumulated orbit slop")
 ck(card.motion(Vector2(8,0),true)==Vector2(16,0),"card gets full initial motion")
 card.motion(Vector2(-16,0),true)
 ck(card.finish(Vector2.ZERO,800,true,false,true)=="","round trip is not a long hold")
 card.begin("body",true)
 ck(card.finish(Vector2.ZERO,600,true,false,true)=="take","card long hold owns book")
 card.begin("body",true)
 ck(card.finish(Vector2.ZERO,400,true,false,false)=="","card release outside not tap")
 card.begin("lower_edge",true)
 ck(card.motion(Vector2(0,80),true)==Vector2.ZERO,"lower edge reserved for dismissal")
 ck(card.finish(Vector2(0,80),200,true,false,true)=="dismiss","lower edge dismissal")
 var pot=G.new(G.Profile.PORTABLE)
 pot.begin("body",true)
 ck(pot.motion(Vector2(0,20),true)==Vector2(0,20),"portable vertical orbit")
 pot.cancel()
 pot.begin("lower_edge",true);pot.motion(Vector2(0,50),true)
 ck(pot.finish(Vector2(0,50),30,true,false,true,300.)=="dismiss","portrait threshold")
 var ven=G.new(G.Profile.VENUE)
 ven.begin("lower_edge",true)
 ck(ven.motion(Vector2(0,80),true)==Vector2(0,80),"kitchen edge rotates")
 ck(ven.finish(Vector2(0,80),20,true,false,true)=="","kitchen only outside dismisses")
 var fs=G.new(G.Profile.FULLSCREEN)
 var events:Array=[]
 var press:=func(_at:Vector2):
  events.append("press")
  return fs.begin("body",false)
 var move:=func(delta:Vector2):fs.motion(delta,false);events.append("drag")
 var release:=func(_at:Vector2,delta:Vector2):events.append(fs.finish(delta,0,false,false,true))
 var cancelled:=func():events.append("cancel");fs.cancel()
 var event:=InputEventScreenTouch.new()
 event.index=3;event.position=Vector2(100,100);event.pressed=true
 fs.route(event,func():return true,press,move,release,cancelled,Callable())
 event=InputEventScreenTouch.new()
 event.index=4;event.position=Vector2(100,100);event.pressed=true
 fs.route(event,func():return true,press,move,release,cancelled,Callable())
 ck(events==["press"],"second finger does not claim")
 event=InputEventScreenTouch.new()
 event.index=3;event.position=Vector2(100,100);event.canceled=true;event.pressed=false
 fs.route(event,func():return true,press,move,release,cancelled,Callable())
 event.canceled=false
 fs.route(event,func():return true,press,move,release,cancelled,Callable())
 ck(events==["press","cancel"] and fs.pointer==G.NONE,"touch cancel does not execute tap")
 var mouse:=InputEventMouseButton.new()
 mouse.device=InputEvent.DEVICE_ID_EMULATION;mouse.button_index=MOUSE_BUTTON_LEFT;mouse.position=Vector2(100,100);mouse.pressed=true
 ck(not fs.route(mouse,func():return true,press,move,release,cancelled,Callable()),"emulated mouse ignored")
 mouse.device=0
 fs.route(mouse,func():return true,press,move,release,cancelled,Callable())
 mouse.pressed=false
 fs.route(mouse,func():return true,press,move,release,cancelled,Callable())
 ck(events==["press","cancel","press","tap"],"desktop mouse same semantic tap")
 print("BOOK_GESTURE_CONTRACT ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
