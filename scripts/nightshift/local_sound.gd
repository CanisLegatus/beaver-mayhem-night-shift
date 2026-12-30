extends Node
## Original recorded clips, without the global city/traffic sound engines.
const CLIPS={"page":["page"],"wood":["wood_a","wood_b"],"latch":["latch"],"coin":["coin_a","coin_b"],"ui":["click"],"door":["door"],"hit":["wood_b","wood_a"]}
var players:Array[AudioStreamPlayer]=[]
var music_player:AudioStreamPlayer
var muted:=false
var music_muted:=false
var cursor:=0
var variants:Dictionary={}
func _ready()->void:
 for i in 12:
  var voice:=AudioStreamPlayer.new();voice.volume_db=-12.;voice.bus="SFX";add_child(voice);players.append(voice)
 music_player=AudioStreamPlayer.new();add_child(music_player)
 music_player.volume_db=-13.;music_player.bus="Music"
 var path:="res://assets/audio/music/menu_noir.ogg"
 if ResourceLoader.exists(path):
  var source:=load(path) as AudioStreamOggVorbis
  if source!=null:
   var loop:=source.duplicate() as AudioStreamOggVorbis
   loop.loop=true
   music_player.stream=loop
func set_menu(active:bool)->void:
 if not is_instance_valid(music_player):return
 if active and not music_muted and music_player.stream!=null and not music_player.playing:music_player.play()
 elif not active or music_muted:music_player.stop()
func play_sfx(id:String,_position:=Vector2.INF)->bool:
 if muted or players.is_empty():return false
 var paths:Array=CLIPS.get(id,[id])
 var old:int=int(variants.get(id,-1));var choice:=(old+1)%paths.size();variants[id]=choice
 var p:="res://assets/audio/sfx/"+str(paths[choice])+".ogg"
 if not ResourceLoader.exists(p):return false
 var voice:AudioStreamPlayer=players[cursor%players.size()];cursor+=1
 voice.stream=load(p);voice.play();return true

func _exit_tree()->void:
 if is_instance_valid(music_player):
  music_player.stop();music_player.stream=null
 for voice:AudioStreamPlayer in players:
  if is_instance_valid(voice):voice.stop();voice.stream=null
 players.clear()
