extends Control
## Opening chapter card. The bass is a filtered public-domain FIELD recording
## (Caesar, Rain and thunder, 2006; see guard/RECORDINGS.md), never generated audio.
signal finished

const HEAVY:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT:Font=preload("res://assets/ui/front_menu/menu-text.ttf")
const RUMBLE:AudioStream=preload("res://assets/audio/jobs/guard/watch_thunder.ogg")
const DURATION:=4.35
const PAPER:=Color("#e7e1d3")
const GOLD:=Color("#b79c72")
var day:=1
var chapter:="Знакомство"
var elapsed:=0.0
var day_label:Label
var chapter_label:Label
var line:ColorRect
var rumble:AudioStreamPlayer
var rumble_bus:StringName
var ended:=false

func setup(day_number:int,title:String)->void:
 day=maxi(1,day_number)
 chapter=title

func _ready()->void:
 name="DayTitle"
 mouse_filter=Control.MOUSE_FILTER_STOP
 z_index=110
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var dark:=ColorRect.new();dark.color=Color.BLACK
 dark.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(dark)
 dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 day_label=_words("ДЕНЬ %d"%day,HEAVY,54,PAPER)
 day_label.name="DayNumber"
 add_child(day_label);day_label.set_anchors_preset(Control.PRESET_CENTER)
 day_label.offset_left=-290.;day_label.offset_right=290.
 day_label.offset_top=-71.;day_label.offset_bottom=-5.
 line=ColorRect.new();line.color=GOLD
 line.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(line)
 line.set_anchors_preset(Control.PRESET_CENTER)
 line.offset_left=-48.;line.offset_right=48.
 line.offset_top=3.;line.offset_bottom=4.
 chapter_label=_words(chapter.to_upper(),TEXT,24,GOLD)
 chapter_label.name="DayChapter"
 add_child(chapter_label);chapter_label.set_anchors_preset(Control.PRESET_CENTER)
 chapter_label.offset_left=-290.;chapter_label.offset_right=290.
 chapter_label.offset_top=12.;chapter_label.offset_bottom=54.
 day_label.modulate.a=0.;chapter_label.modulate.a=0.;line.modulate.a=0.
 # Keep the source out of the music bus; honour the game's SFX/master volume
 # and mute. This temporary low-pass bus affects ONLY the chapter card.
 rumble_bus=StringName("ChapterRumble_%d"%get_instance_id())
 AudioServer.add_bus()
 var index:=AudioServer.bus_count-1
 AudioServer.set_bus_name(index,rumble_bus)
 AudioServer.set_bus_send(index,&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master")
 var filter:=AudioEffectLowPassFilter.new()
 filter.cutoff_hz=135.;filter.resonance=.5
 AudioServer.add_bus_effect(index,filter)
 rumble=AudioStreamPlayer.new();rumble.name="RecordedChapterRumble"
 rumble.stream=RUMBLE;rumble.pitch_scale=.72;rumble.volume_db=-3.
 rumble.bus=rumble_bus;add_child(rumble);rumble.play()

func _words(words:String,font:Font,px:int,tint:Color)->Label:
 var label:=Label.new()
 label.text=words
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.add_theme_font_override("font",font)
 label.add_theme_font_size_override("font_size",px)
 label.add_theme_color_override("font_color",tint)
 return label

func _input(event:InputEvent)->void:
 # No stale gesture from the door may hit a physical watch object while
 # the title covers the already-prepared camera. Escape retains the
 # host's deliberate return-to-menu behaviour.
 if not event.is_action_pressed("ui_cancel"):get_viewport().set_input_as_handled()

func _process(dt:float)->void:
 if ended:return
 elapsed+=dt
 # Dissolve, rather than a hard switch or flashing effect. Hold long enough
 # to read the chapter on a small phone, then return to full black.
 var fade:=1.0-smoothstep(3.35,DURATION,elapsed)
 day_label.modulate.a=smoothstep(.15,1.10,elapsed)*fade
 line.modulate.a=.85*smoothstep(.65,1.55,elapsed)*fade
 chapter_label.modulate.a=smoothstep(.90,1.95,elapsed)*fade
 if is_instance_valid(rumble):
  rumble.volume_db=lerpf(-3.,-52.,smoothstep(2.40,DURATION,elapsed))
 if elapsed>=DURATION:
  ended=true
  if is_instance_valid(rumble):rumble.stop()
  finished.emit()

func _exit_tree()->void:
 if is_instance_valid(rumble):
  rumble.stop()
  rumble.stream=null
 var index:=AudioServer.get_bus_index(rumble_bus)
 if index>0:AudioServer.remove_bus(index)
