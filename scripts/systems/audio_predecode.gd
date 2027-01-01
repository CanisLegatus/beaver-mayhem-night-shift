extends RefCounted
## Silent, bounded initial decode of already-loaded recorded streams. It does
## not synthesize, modify, play, or retain PCM, and never starts a scene voice.
var pending:Array[AudioStream]=[]
var seen:Dictionary={}
var total:=0
var decoded:=0
var completed:=0

func collect(value:Variant,depth:=0)->void:
 if value is AudioStream:
  var key:int=value.get_instance_id()
  if seen.has(key):return
  seen[key]=true;pending.append(value);total+=1
 elif depth<4 and value is Array:
  for item in value:collect(item,depth+1)
 elif depth<4 and value is Dictionary:
  for item in value.values():collect(item,depth+1)

func collect_players(owner:Node)->void:
 for type in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
  for voice in owner.find_children("*",type,true,false):collect(voice.stream)

func collect_component(component:Object,fields:Array=[])->void:
 if not is_instance_valid(component):return
 var script:Script=component.get_script()
 while script!=null:
  collect(script.get_script_constant_map())
  script=script.get_base_script()
 for field in fields:collect(component.get(field))

func step(budget_usec:=4000)->bool:
 var started:=Time.get_ticks_usec()
 while not pending.is_empty():
  var stream:AudioStream=pending.pop_back()
  var playback:=stream.instantiate_playback()
  if playback!=null and playback.has_method("mix_audio"):
   playback.start(0.0)
   var samples:Variant=playback.call("mix_audio",1.0,512)
   playback.stop()
   if samples is PackedVector2Array and not samples.is_empty():decoded+=1
  completed+=1
  if Time.get_ticks_usec()-started>=budget_usec:break
 return pending.is_empty()
