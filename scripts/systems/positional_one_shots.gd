extends RefCounted
## Finite scene-owned positional voices. Preserve each adapter's bus, gains,
## attenuation and emitter anchor; dedicated speech/loops never enter this pool.
var voices:Array[AudioStreamPlayer3D]=[]
var cursor:=0
var prefer_idle:=true
var owner:Node3D

func setup(parent:Node3D,count:int,prefix:String,unit_size:=10.,max_distance:=0.,use_idle_first:=true)->void:
 assert(voices.is_empty() and count>0)
 owner=parent;prefer_idle=use_idle_first
 for i in count:
  var voice:=AudioStreamPlayer3D.new()
  voice.name=prefix+str(i);voice.unit_size=unit_size;voice.max_distance=max_distance
  parent.add_child(voice);voices.append(voice)

func play_at(stream:AudioStream,anchor:Node3D,local_at:Vector3,bus:StringName,db:float,pitch:=1.)->AudioStreamPlayer3D:
 if stream==null or not is_instance_valid(anchor) or not anchor.is_inside_tree() or voices.is_empty():return null
 var slot:=cursor%voices.size()
 if prefer_idle:
  for offset in voices.size():
   var candidate:=(slot+offset)%voices.size()
   if not voices[candidate].playing:
    slot=candidate;break
 cursor=(slot+1)%voices.size()
 var voice:=voices[slot]
 voice.stop()
 # Each cue follows its original physical anchor (including rotating leaves).
 # Reparent only the already-allocated player, not the emitter or its audio.
 if voice.get_parent()!=anchor:voice.reparent(anchor,false)
 voice.position=local_at
 voice.bus=bus;voice.stream=stream;voice.volume_db=db;voice.pitch_scale=pitch;voice.play()
 return voice
