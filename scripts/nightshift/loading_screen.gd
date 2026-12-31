extends Control
## Readiness belongs to the loader/scene host. This screen never fabricates progress.
signal acknowledged_error
const ART: Texture2D = preload("res://assets/jobs/guard/guard-loading-r30.webp")
const ART_SHADER: Shader = preload("res://scripts/jobs/guard_loading_art_r30.gdshader")
const HEAVY: Font = preload("res://assets/ui/front_menu/menu-bold.ttf")
const READING: Font = preload("res://assets/ui/front_menu/menu-text.ttf")
const GOLD := Color("#efb765")
const PAPER := Color("#f1dfb6")
const DIM := Color("#b4c6c6")
var completed:=0
var total:=0
var detail:="Подготовка ночной вахты"
var heading:="Подготовка смены"
var error_heading:="Не удалось загрузить смену"
var error_message:=""
var _art: TextureRect
var _footer: ColorRect
var _caption: Label
var _status: Label
var _percent: Label
var _bar: ProgressBar
var _error_button: Button
var _header: Label
var _show_indeterminate:=true

func begin(total_steps: int, title: String = "Подготовка ночной вахты") -> void:
 total=maxi(0,total_steps)
 completed=0
 detail=title
 error_message=""
 _show_indeterminate=total == 0
 _refresh()

func set_progress(finished_steps: int, total_steps: int, title: String = "") -> void:
 # The planner may provide its total late, but cannot move the same plan backwards.
 total=maxi(0,total_steps)
 completed=clampi(maxi(completed,finished_steps),0,total) if total>0 else 0
 if not title.is_empty(): detail=title
 _show_indeterminate=total == 0
 _refresh()

func advance(title: String = "") -> void:
 if total<=0:return
 set_progress(completed+1,total,title)

func set_heading(title:String,failed_title:String="Не удалось загрузить сцену")->void:
 heading=title
 error_heading=failed_title
 _refresh()

func set_detail(title: String) -> void:
 detail=title
 _refresh()

func set_error(message: String) -> void:
 error_message=message.strip_edges()
 _refresh()

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 process_mode=Node.PROCESS_MODE_ALWAYS
 mouse_filter=MOUSE_FILTER_STOP
 mouse_force_pass_scroll_events=false
 z_index=100
 var clean := ColorRect.new()
 clean.color=Color("#172944")
 clean.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(clean)
 clean.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _art=TextureRect.new()
 _art.name="AnimatedGuardArt"
 _art.texture=ART
 _art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 _art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
 _art.mouse_filter=MOUSE_FILTER_IGNORE
 var shader_material:=ShaderMaterial.new()
 shader_material.shader=ART_SHADER
 _art.material=shader_material
 add_child(_art)
 _art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _footer=ColorRect.new()
 _footer.color=Color(0.045,0.081,0.13,0.9)
 _footer.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(_footer)
 _header=_label("BEAVER MAYHEM  /  NIGHT SHIFT",16,GOLD,HEAVY)
 _header.name="LoadingTitle"
 _caption=_label(heading,23,PAPER,HEAVY)
 _status=_label(detail,15,DIM,READING)
 _status.name="RealLoadingDetail"
 _status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 _percent=_label("",18,GOLD,HEAVY)
 _percent.name="RealProgressPercent"
 _percent.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 _bar=ProgressBar.new()
 _bar.name="RealProgressBar"
 _bar.min_value=0
 _bar.show_percentage=false
 _bar.mouse_filter=MOUSE_FILTER_IGNORE
 var background:=StyleBoxFlat.new()
 background.bg_color=Color("#315369")
 background.set_corner_radius_all(3)
 var fill:=StyleBoxFlat.new()
 fill.bg_color=GOLD
 fill.set_corner_radius_all(3)
 _bar.add_theme_stylebox_override("background",background)
 _bar.add_theme_stylebox_override("fill",fill)
 add_child(_bar)
 _error_button=Button.new()
 _error_button.name="ErrorBack"
 _error_button.text="В меню"
 _error_button.add_theme_font_override("font",HEAVY)
 _error_button.add_theme_font_size_override("font_size",17)
 _error_button.pressed.connect(func(): acknowledged_error.emit())
 _error_button.hide()
 add_child(_error_button)
 resized.connect(_layout)
 _layout()
 _refresh()

func _label(words: String, px: int, color: Color, font:Font) -> Label:
 var label := Label.new()
 label.text=words
 label.add_theme_font_override("font",font)
 label.add_theme_font_size_override("font_size",px)
 label.add_theme_color_override("font_color",color)
 label.mouse_filter=MOUSE_FILTER_IGNORE
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 add_child(label)
 return label

func _layout() -> void:
 if _bar==null:return
 var pad:=maxf(24,size.x*0.04)
 var footer_height:=minf(150.0,size.y*0.34)
 var y:=size.y-footer_height
 var width:=size.x-pad*2
 _footer.position=Vector2(0,y)
 _footer.size=Vector2(size.x,footer_height)
 _header.position=Vector2(pad,y+8)
 _header.size=Vector2(width,24)
 _caption.position=Vector2(pad,y+30)
 _caption.size=Vector2(width-116,35)
 _percent.position=Vector2(size.x-pad-108,y+30)
 _percent.size=Vector2(108,35)
 _status.position=Vector2(pad,y+66)
 _status.size=Vector2(width,28)
 _bar.position=Vector2(pad,size.y-28)
 _bar.size=Vector2(width,11)
 _error_button.position=Vector2(size.x-pad-130,size.y-54)
 _error_button.size=Vector2(130,44)

func _refresh() -> void:
 if _bar==null:return
 var failed:=not error_message.is_empty()
 _caption.text=error_heading if failed else heading
 _status.text=error_message if failed else detail
 _status.tooltip_text=_status.text
 _percent.text="" if failed or _show_indeterminate else "%d%%" % floori(100.0*float(completed)/maxi(1,total))
 _bar.visible=not failed and not _show_indeterminate
 _bar.max_value=maxi(1,total)
 _bar.value=completed
 _error_button.visible=failed
 if failed:_error_button.grab_focus.call_deferred()

func _gui_input(_event: InputEvent) -> void:
 accept_event()

func _input(event: InputEvent) -> void:
 if not is_visible_in_tree() or not error_message.is_empty():return
 if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
  get_viewport().set_input_as_handled()

func _unhandled_input(_event: InputEvent) -> void:
 if is_visible_in_tree() and error_message.is_empty():get_viewport().set_input_as_handled()
