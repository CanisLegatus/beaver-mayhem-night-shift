extends "res://scripts/jobs/guard_radio_actors.gd"
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const FOOT=[preload("res://assets/audio/street/step_stone_a.ogg"),preload("res://assets/audio/street/step_stone_b.ogg"),preload("res://assets/audio/street/step_stone_c.ogg")]
const LAND=preload("res://assets/audio/jobs/guard/loss.ogg")
var foot_voice:AudioStreamPlayer3D
var foot_left:=0.
var last_pos:Dictionary={}
var distance:Dictionary={}
var seen_landing:Dictionary={}
var audible:Callable
var contact_events:=0
var landing_events:=0

func setup(parent:Node3D)->void:
 super.setup(parent)
 foot_voice=AudioStreamPlayer3D.new();foot_voice.name="VisitorFootContact";foot_voice.unit_size=3.;foot_voice.max_distance=28.
 foot_voice.bus=&"SFX";foot_voice.volume_db=-23.;add_child(foot_voice)
 # Keep all five slots hidden until a genuine appointment materializes.
 for slot:Dictionary in pool.values():slot.actor.hide()

func released(id:int)->bool:
 var slot:Dictionary=active_nodes.get(id,{})
 return slot.is_empty() or slot.cast.dog_mode==0

func sync(n:Dictionary,dt:float)->void:
 var group:Dictionary=n.get(Group.KEY,{})
 if group.is_empty():_clear();return
 var present:={}
 for row:Dictionary in group.actors:present[row.id]=true
 for id in active_nodes.keys():
  if not present.has(id):
   var retired:Dictionary=active_nodes[id]
   var bag:int=int(retired.get("bag_id",-1))
   if bag>=0 and (Watch.sack_mask(n)&(1<<bag))==0:yard._reset_sack(bag);yard.bags[bag].show()
   retired.actor.hide();active_nodes.erase(id);last_pos.erase(id);distance.erase(id);seen_landing.erase(id)
 dog_and_actor_id=int(group.dog_id)
 for row:Dictionary in group.actors:
  var id:int=row.id
  if not active_nodes.has(id):
   if row.watch.index!=0:continue
   active_nodes[id]=pool[row.slot];active_nodes[id].bag_id=row.bag;active_nodes[id].hide_pose=false
   last_pos[id]=Vector3.INF;distance[id]=0.;seen_landing[id]=row.landings
  _present(row,active_nodes[id],dt,id==dog_and_actor_id)
  var actor:Node3D=active_nodes[id].actor
  if row.watch.index!=0 or not actor.visible:continue
  var at:=actor.global_position
  var last:Vector3=last_pos.get(id,Vector3.INF);last_pos[id]=at
  if last.is_finite() and row.get("mode","travel")!="hide":distance[id]=float(distance.get(id,0.))+last.distance_to(at)
  if int(row.landings)>int(seen_landing.get(id,0)):
   seen_landing[id]=row.landings
   if not audible.is_valid() or bool(audible.call()):
    foot_voice.stop();foot_voice.stream=LAND;foot_voice.global_position=at;foot_voice.volume_db=-7.;foot_voice.play();foot_left=.65;landing_events+=1
 foot_left=maxf(0.,foot_left-dt)
 if foot_left>0. or (audible.is_valid() and not bool(audible.call())):return
 # One shared, rate-limited spatial contact emitter; hidden visitors are
 # completely silent. Real source coordinates, never a global warning ping.
 for row:Dictionary in group.actors:
  var id:int=row.id
  if row.watch.index!=0 or row.get("mode","travel")=="hide" or not active_nodes.has(id) or float(distance.get(id,0.))<.64:continue
  distance[id]=fmod(float(distance[id]),.64);var actor:Node3D=active_nodes[id].actor
  if not actor.visible:continue
  foot_voice.stream=FOOT[posmod(hash([id,roundi(float(row.watch.seconds)*10.)]),FOOT.size())]
  foot_voice.global_position=actor.global_position;foot_voice.volume_db=-26. if row.route>=0 else -18.
  foot_voice.play();foot_left=.38;contact_events+=1;break
