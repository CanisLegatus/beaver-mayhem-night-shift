extends Control
## Standalone Night Shift title scene. No dependencies on world, faction, or map state.
signal start_requested
signal new_game_requested
signal continue_requested
signal test_day_requested(day: int)
signal hub_requested
signal game_requested(game_id: String)
signal settings_changed(settings: Dictionary)
signal quit_requested
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const HEAVY: Font = preload("res://assets/ui/front_menu/menu-bold.ttf")
const READING: Font = preload("res://assets/ui/front_menu/menu-text.ttf")
const GUARD_ART: Texture2D = preload("res://assets/jobs/guard/guard-loading-r30.webp")
const OPTIONAL_MENU_ART := "res://assets/ui/nightshift/menu-backdrop.webp"
const PAPER := Color("#f1dfb6")
const AMBER := Color("#efb765")
const DIM := Color("#b4c6c6")
const INK := Color("#172944")
const TEAL := Color("#93cebf")
const PREFS_PATH := "user://night_shift_menu.cfg"
var save_available := false
var home_story_available:=false
var fresh_profile_available:=false
var save_summary := ""
var _art: TextureRect
var _shade: TextureRect
var _column: VBoxContainer
var _footer: Label
var _continue: Button
var _settings: PanelContainer
var _setting_title: Label
var _new: Button
var _new_game: Button
var _settings_button: Button
var _hub_button: Button
var _help_button: Button
var _technical_button: Button
var _quit_button: Button
var _save_label: Label
var _prefs: Dictionary = {"master_volume": 0.8, "music_volume":0.6, "sfx_volume":0.8, "ambience_volume":0.8,"low_quality":false}
var _detail_open := false
var _use_menu_art := false
var _busy := false
var _games: Array = [
 {"id":"chess","label":"Шахматы"},
 {"id":"go","label":"Го"},
 {"id":"billiards","label":"Бильярд"},
 {"id":"twenty_one","label":"21 / Очко"},
 {"id":"jigota","label":"Жигота"},
 {"id":"kitchen","label":"Кухня"},
 {"id":"library","label":"Библиотека"},
]

func configure(can_continue: bool, saved_summary: String = "") -> void:
 save_available = can_continue
 save_summary = saved_summary
 if is_node_ready():
  _update_save()

func configure_home_story(at_home:bool,fresh:bool)->void:
 home_story_available=at_home
 fresh_profile_available=fresh
 if is_node_ready():_update_save()

func configure_games(games: Array) -> void:
 _games = games.duplicate(true)
 if is_node_ready() and _hub_button:_hub_button.disabled=_busy or _games.is_empty()

func get_settings() -> Dictionary:
 var settings:=_prefs.duplicate(true)
 settings["muted"]=float(_prefs["master_volume"])<=0.0
 settings["music_muted"]=float(_prefs["music_volume"])<=0.0
 return settings

func set_continue_available(available: bool, summary: String = "") -> void:
 configure(available, summary)

func set_busy(value: bool) -> void:
 _busy = value
 if _new:
  _new.disabled = value or home_story_available
  _new_game.disabled = value
  _continue.disabled = value or not save_available
  _settings_button.disabled = value
  _hub_button.disabled = value or _games.is_empty()
  _help_button.disabled = value
  _technical_button.disabled = value
  _quit_button.disabled = value

func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter = Control.MOUSE_FILTER_STOP
 process_mode = Node.PROCESS_MODE_ALWAYS
 _load_preferences()
 var background := ColorRect.new()
 background.color = Color("#15273b")
 background.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(background)
 background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _art = TextureRect.new()
 _art.name = "NightArtwork"
 _art.texture = GUARD_ART
 if ResourceLoader.exists(OPTIONAL_MENU_ART):
  var custom_art := load(OPTIONAL_MENU_ART) as Texture2D
  if custom_art != null:
   _art.texture = custom_art
   _use_menu_art = true
 _art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 _art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
 _art.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(_art)
 _shade = TextureRect.new()
 var gradient := Gradient.new()
 gradient.offsets = PackedFloat32Array([0.0,0.64,1.0])
 gradient.colors = PackedColorArray([Color("#15273b"), Color(0.073,0.135,0.19,0.94), Color(0.07,0.13,0.19,0.0)])
 var texture := GradientTexture2D.new()
 texture.gradient = gradient
 texture.width = 256
 texture.height = 8
 _shade.texture = texture
 _shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 _shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(_shade)
 _column = VBoxContainer.new()
 _column.name = "MenuColumn"
 _column.add_theme_constant_override("separation", 8)
 add_child(_column)
 var brand := _label("BEAVER MAYHEM", 18, AMBER, HEAVY)
 brand.name = "Brand"
 _column.add_child(brand)
 var title := _label("NIGHT\nSHIFT", 55, PAPER, HEAVY)
 title.name = "Title"
 title.add_theme_constant_override("line_spacing", -8)
 _column.add_child(title)
 var subtitle := _label("НОЧНАЯ ВАХТА  /  ПОСТ 01", 13, TEAL, HEAVY)
 _column.add_child(subtitle)
 var spacer := Control.new()
 spacer.custom_minimum_size.y = 5
 _column.add_child(spacer)
 _new = _button("NewShift", "Новая смена", true, func(): _request_start(false))
 _column.add_child(_new)
 _continue = _button("Continue", "Продолжить смену", false, func(): _request_start(true))
 _column.add_child(_continue)
 _new_game = _button("NewGame", "Новая игра", false, _request_new_game)
 _new_game.tooltip_text="Полностью новый профиль, без накопленных предметов и партий"
 _column.add_child(_new_game)
 _save_label = _label("", 13, DIM, READING)
 _save_label.name = "SaveSummary"
 _save_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
 _column.add_child(_save_label)
 var features := HBoxContainer.new()
 features.add_theme_constant_override("separation",8)
 _hub_button = _button("Games", "Игры", false, _show_games)
 _hub_button.tooltip_text="Быстрый доступ к трёхмерным играм вне смены"
 _hub_button.disabled=_games.is_empty()
 _hub_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 features.add_child(_hub_button)
 _settings_button = _button("Settings", "Настройки", false, _show_settings)
 _settings_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 features.add_child(_settings_button)
 _column.add_child(features)
 var row := HBoxContainer.new()
 row.add_theme_constant_override("separation",8)
 _help_button = _button("Help", "Помощь", false, _show_help)
 _technical_button = _button("TechnicalMenu", "Тесты", false, _show_technical_days)
 _technical_button.tooltip_text="Техническое меню: тест выбранного дня без сохранения"
 _quit_button = _button("Quit", "Выход", false, _show_exit)
 for button:Button in [_help_button,_technical_button,_quit_button]:
  # Three compact but full-height touch targets fit even the narrow column.
  button.add_theme_font_size_override("font_size",14)
  for state:String in ["normal","hover","pressed","disabled","focus"]:
   var style:=button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
   style.content_margin_left=8;style.content_margin_right=8
   button.add_theme_stylebox_override(state,style)
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  row.add_child(button)
 _column.add_child(row)
 _footer = _label("CANIS LEGATUS   ·   v" + str(ProjectSettings.get_setting("application/config/version", "0.1.0")), 12, DIM, READING)
 _footer.name = "BuildVersion"
 add_child(_footer)
 _update_save()
 resized.connect(_layout)
 _layout()
 _focus_default.call_deferred()

func _focus_default()->void:
 if not is_inside_tree() or _detail_open:return
 var target:Button=_continue if save_available else _new
 if is_instance_valid(target) and target.is_inside_tree() and not target.disabled:target.grab_focus()

func _label(words: String, px: int, color: Color, font: Font) -> Label:
 var label := Label.new()
 label.text = words
 label.add_theme_font_override("font",font)
 label.add_theme_font_size_override("font_size",px)
 label.add_theme_color_override("font_color",color)
 label.mouse_filter = MOUSE_FILTER_IGNORE
 label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 return label

func _box(fill: Color, line: Color, radius: int = 4) -> StyleBoxFlat:
 var style := StyleBoxFlat.new()
 style.bg_color = fill
 style.border_color = line
 style.set_border_width_all(1)
 style.set_corner_radius_all(maxi(5,radius))
 style.border_width_bottom=3
 style.shadow_color=Color(0.025,0.047,0.068,.3)
 style.shadow_offset=Vector2(0,2)
 style.shadow_size=2
 style.content_margin_left = 14
 style.content_margin_right = 14
 style.content_margin_top = 8
 style.content_margin_bottom = 8
 return style

func _button(id: String, caption: String, primary: bool, action: Callable) -> Button:
 var b := Button.new()
 b.name=id
 b.text=caption
 b.custom_minimum_size.y=48
 b.alignment=HORIZONTAL_ALIGNMENT_LEFT
 b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 b.add_theme_font_override("font",HEAVY)
 b.add_theme_font_size_override("font_size",17)
 var light := AMBER if primary else Color("#26312e")
 var ink := INK if primary else PAPER
 for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
  b.add_theme_color_override(state,ink)
 b.add_theme_color_override("font_disabled_color",DIM.darkened(0.24))
 b.add_theme_stylebox_override("normal",_box(light,AMBER if primary else Color("#53655c")))
 b.add_theme_stylebox_override("hover",_box(light.lightened(0.10),TEAL))
 b.add_theme_stylebox_override("pressed",_box(light.darkened(0.13),AMBER))
 b.add_theme_stylebox_override("disabled",_box(Color("#202621"),Color("#3d4d43")))
 var focus := _box(Color.TRANSPARENT,TEAL)
 focus.draw_center=false
 focus.set_border_width_all(2)
 b.add_theme_stylebox_override("focus",focus)
 b.pressed.connect(action)
 return b

func _update_save() -> void:
 _new.disabled = _busy or home_story_available
 _new.visible = not home_story_available
 _new.text = "Начать игру" if fresh_profile_available else "Новая смена"
 _new_game.disabled = _busy
 _continue.disabled = not save_available or _busy
 _continue.text = "Продолжить историю" if home_story_available else "Продолжить смену"
 _save_label.text = save_summary if save_available and not save_summary.is_empty() else ("Ночная вахта сохранена" if save_available else "Пока нет сохранённой смены")

func _layout() -> void:
 if _column == null: return
 var w := size.x
 var h := size.y
 var column_width := clampf(w * 0.33, 248.0, 318.0)
 var left := maxf(24, w * 0.042)
 var max_height := h - 54.0
 # Short smartphone aspect ratios must keep a usable touch target after
 # fitting the additional New Game button. Only trim gaps, never labels.
 var gap:int=5 if h<500.0 else 8
 if _column.get_theme_constant("separation")!=gap:_column.add_theme_constant_override("separation",gap)
 var column_height := maxf(455.0, _column.get_combined_minimum_size().y)
 var scale_factor := minf(1.0, max_height / column_height)
 _column.scale = Vector2.ONE * scale_factor
 _column.position = Vector2(left, maxf(18.0, (max_height - column_height * scale_factor)*0.45))
 _column.size = Vector2(column_width,0)
 _art.position = Vector2.ZERO if _use_menu_art else Vector2(w*0.26,0)
 _art.size = Vector2(w,h) if _use_menu_art else Vector2(w*0.74,h)
 _shade.position = Vector2.ZERO
 _shade.size = Vector2(left+column_width+70,h) if not _use_menu_art else Vector2(left+column_width+55,h)
 _shade.modulate.a = 0.76 if _use_menu_art else 1.0
 _footer.position=Vector2(left,h-22)
 _footer.size=Vector2(w-left*2,18)
 if _settings != null:
  _settings.reset_size()
  _settings.size.x = minf(490.0,w-32)
  _settings.position = (size-_settings.size)*0.5

func _request_game(id: String) -> void:
 if _busy: return
 _close_detail()
 set_busy(true)
 game_requested.emit(id)

func _show_games() -> void:
 var v:=_modal("Игры вне смены")
 v.add_child(_body_label("Выбери игру. Откроется её трёхмерная сцена."))
 var scroll:=ScrollContainer.new()
 scroll.custom_minimum_size=Vector2(350,minf(252.0,maxf(130.0,size.y-180.0)))
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 v.add_child(scroll)
 var choices:=GridContainer.new()
 choices.columns=2
 choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 choices.add_theme_constant_override("h_separation",8)
 choices.add_theme_constant_override("v_separation",8)
 scroll.add_child(choices)
 for row in _games:
  var id:=str(row.get("id",""))
  if id.is_empty():continue
  var item:=_button("Game_"+id,str(row.get("label",id)),false,func(): _request_game(id))
  item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  item.custom_minimum_size.x=152
  item.tooltip_text=str(row.get("description",""))
  choices.add_child(item)
 v.add_child(_button("Back","Назад",true,_return_to_menu))

func _show_technical_days()->void:
 if _busy:return
 var v:=_modal("Техническое меню")
 v.add_child(_body_label("Выбери день для тестовой смены. Сохранение и награды отключены; обычная игра не изменится."))
 # Campaign.day() is the existing canonical clamp; no artificial later days
 # are invented by the debug menu as the current final day repeats.
 var final_day:=Campaign.day(0x7fffffff)
 var scroll:=ScrollContainer.new()
 scroll.custom_minimum_size=Vector2(350,minf(float(final_day*56),maxf(116.,size.y-245.)))
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 v.add_child(scroll)
 var choices:=VBoxContainer.new()
 choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 choices.add_theme_constant_override("separation",8)
 scroll.add_child(choices)
 for day:int in range(1,final_day+1):
  var label:="День %d · %s"%[day,Campaign.activity(day)]
  var item:=_button("TestDay%d"%day,label,false,_emit_test_day.bind(day))
  item.tooltip_text=Campaign.title(day)
  item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  choices.add_child(item)
 var prologue_button:=_button("TestDay0","День 0 · Пролог",false,_emit_test_day.bind(0))
 prologue_button.tooltip_text="Квартира, письмо и первый звонок"
 prologue_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 choices.add_child(prologue_button)
 v.add_child(_body_label("Пролог и главы 1–%d. После последней главы её задание повторяется."%final_day))
 v.add_child(_button("Back","Назад",true,_return_to_menu))

func _emit_test_day(day:int)->void:
 if _busy or (day!=0 and Campaign.day(day)!=day):return
 _close_detail()
 set_busy(true)
 test_day_requested.emit(day)

func _request_start(resume: bool) -> void:
 if _busy or (resume and not save_available) or (not resume and home_story_available): return
 if not resume and save_available:
  var v:=_modal("Начать новую смену?")
  v.add_child(_body_label("Текущая смена и её незавершённые события будут потеряны. Кошелёк, припасы, книги и остальные накопленные данные сохранятся."))
  v.add_child(_button("ConfirmNewShift","Начать заново",true,func(): _emit_start(false)))
  v.add_child(_button("Back","Отмена",false,_return_to_menu))
  return
 _emit_start(resume)

func _request_new_game() -> void:
 if _busy:return
 var v:=_modal("Начать новую игру?")
 v.add_child(_body_label("Внимание: текущая смена, деньги, припасы, инвентарь, партии, книги и рекорды будут сброшены. Настройки останутся."))
 v.add_child(_button("ConfirmNewGame","Сбросить и начать",true,_emit_new_game))
 v.add_child(_button("Back","Отмена",false,_return_to_menu))

func _emit_new_game() -> void:
 if _busy:return
 _close_detail()
 set_busy(true)
 new_game_requested.emit()

func _emit_start(resume: bool) -> void:
 if _busy:return
 _close_detail()
 set_busy(true)
 if resume: continue_requested.emit()
 else: start_requested.emit()

func _modal(title: String) -> VBoxContainer:
 _close_detail()
 _detail_open = true
 _column.hide()
 _settings = PanelContainer.new()
 _settings.name = "Details"
 _settings.add_theme_stylebox_override("panel",_box(Color("#1b2725"),Color("#a2855e"),8))
 _settings.mouse_filter=MOUSE_FILTER_STOP
 add_child(_settings)
 var inner := VBoxContainer.new()
 inner.add_theme_constant_override("separation",10)
 _settings.add_child(inner)
 _setting_title = _label(title,28,PAPER,HEAVY)
 inner.add_child(_setting_title)
 _layout.call_deferred()
 return inner

func _close_detail() -> void:
 if _settings != null:
  remove_child(_settings)
  _settings.queue_free()
  _settings=null
 _detail_open=false
 if _column: _column.show()

func _return_to_menu() -> void:
 _close_detail()
 if save_available: _continue.grab_focus()
 else: _new.grab_focus()

func _body_label(words: String) -> Label:
 var text := _label(words,17,DIM,READING)
 text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 text.custom_minimum_size.x=200
 return text

func _show_exit() -> void:
 var v:=_modal("Завершить игру?")
 v.add_child(_body_label("Сохранённые смены остаются на устройстве."))
 v.add_child(_button("ConfirmQuit","Выход",true,func(): quit_requested.emit()))
 v.add_child(_button("Back","Назад",false,_return_to_menu))

func _show_help() -> void:
 var v:=_modal("Как играть")
 v.add_child(_body_label("Прими ночную вахту у терминала. Осматривай пост, следи за двором и не забывай кормить Жучку. Игры и книги на полках помогают скоротать ночь."))
 v.add_child(_body_label("На телефоне: левый стик — движение; свайп — обзор; круглая кнопка действия — взаимодействие. На ПК: WASD, мышь и подсказки у объектов."))
 v.add_child(_button("Back","Назад",true,_return_to_menu))

func _show_settings() -> void:
 var v:=_modal("Настройки")
 for row in [["master_volume","Общая громкость"],["music_volume","Музыка"],["sfx_volume","Эффекты"],["ambience_volume","Окружение"]]:
  var key: String = row[0]
  var line := HBoxContainer.new()
  line.add_theme_constant_override("separation",10)
  var text:=_label(row[1],16,PAPER,READING)
  text.custom_minimum_size.x=156
  line.add_child(text)
  var slider:=HSlider.new()
  slider.name=key
  slider.custom_minimum_size=Vector2(120,40)
  slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  slider.min_value=0.0
  slider.max_value=1.0
  slider.step=0.05
  slider.value=float(_prefs[key])
  slider.value_changed.connect(func(value): _prefs[key]=value; _apply_preferences(); _save_preferences())
  line.add_child(slider)
  v.add_child(line)
 var graphics:=CheckButton.new()
 graphics.name="LowQuality"
 graphics.text="Экономный режим графики"
 graphics.button_pressed=bool(_prefs["low_quality"])
 graphics.custom_minimum_size.y=44
 graphics.add_theme_font_override("font",READING)
 graphics.add_theme_font_size_override("font_size",16)
 graphics.toggled.connect(func(value):_prefs["low_quality"]=value;_apply_preferences();_save_preferences())
 v.add_child(graphics)
 v.add_child(_button("Back","Готово",true,_return_to_menu))

func _load_preferences() -> void:
 var config := ConfigFile.new()
 if config.load(PREFS_PATH) == OK:
  for key in _prefs:
   if key=="low_quality":_prefs[key]=bool(config.get_value("graphics",key,false))
   else:_prefs[key] = clampf(float(config.get_value("audio",key,_prefs[key])),0.0,1.0)
 _apply_preferences()

func _apply_preferences() -> void:
 var names := {"master_volume":"Master","music_volume":"Music","sfx_volume":"SFX","ambience_volume":"Ambience"}
 for key in names:
  var index:=AudioServer.get_bus_index(names[key])
  var v:=float(_prefs[key])
  if index>=0:
   AudioServer.set_bus_mute(index,v<=0.0)
   AudioServer.set_bus_volume_db(index,linear_to_db(maxf(v,0.001)))
 settings_changed.emit(get_settings())

func _save_preferences() -> void:
 var cfg := ConfigFile.new()
 for key in _prefs:
  cfg.set_value("graphics" if key=="low_quality" else "audio",key,_prefs[key])
 cfg.save(PREFS_PATH)

func _unhandled_input(event: InputEvent) -> void:
 if event.is_action_pressed("ui_cancel"):
  if _busy: return
  if _detail_open: _return_to_menu()
  else: _show_exit()
  get_viewport().set_input_as_handled()
