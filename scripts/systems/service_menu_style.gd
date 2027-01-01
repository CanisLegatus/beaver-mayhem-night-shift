extends RefCounted
## Shared typographic and control details for transactional screens.
const INK:=Color("162023")
const PANEL:=Color("1e2d2e")
const PAPER:=Color("efe5ce")
const MUTED:=Color("a8b7b1")
const AMBER:=Color("e8bc78")
const TEAL:=Color("78c5b0")
const EDGE:=Color("455c58")
const TITLE=preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT=preload("res://assets/ui/front_menu/menu-text.ttf")

static func box(fill:Color,edge:Color=Color.TRANSPARENT,highlight:=false)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=fill;s.border_color=edge
 s.set_corner_radius_all(5);s.set_border_width_all(1)
 if highlight:s.border_width_left=3
 s.content_margin_left=12.;s.content_margin_right=12.
 return s

static func action(b:Button,primary:=false)->void:
 b.add_theme_font_override("font",TITLE)
 b.add_theme_font_size_override("font_size",16)
 b.add_theme_color_override("font_color",PAPER)
 b.add_theme_color_override("font_disabled_color",MUTED.darkened(.17))
 b.add_theme_stylebox_override("normal",box(Color("503c29"),AMBER) if primary else box(PANEL,EDGE))
 b.add_theme_stylebox_override("hover",box(Color("32443e"),TEAL))
 b.add_theme_stylebox_override("pressed",box(Color("3c5148"),TEAL,true))
 b.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,AMBER,true))
 b.add_theme_stylebox_override("disabled",box(INK,EDGE.darkened(.2)))

static func line(parent:Control,at:Rect2,tint:Color=EDGE)->void:
 var r:=ColorRect.new();r.position=at.position;r.size=at.size;r.color=tint
 r.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(r)

static func label(parent:Control,caption:String,at:Rect2,px:int,tone:Color=PAPER,bold:=false)->Label:
 var l:=Label.new();l.text=caption;l.position=at.position;l.size=at.size
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;l.tooltip_text=caption
 l.add_theme_font_override("font",TITLE if bold else TEXT)
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",tone)
 parent.add_child(l);return l

# Physical board-room controls retain their original style, margins,
# alignment and hit behavior; these are not the transactional screen widgets.
static func board_style(bg:Color,edge:Color)->StyleBoxFlat:
 var sty:=StyleBoxFlat.new()
 sty.bg_color=bg
 sty.border_color=edge
 sty.set_border_width_all(1)
 sty.set_corner_radius_all(7)
 return sty

static func board_plate(parent:Node,box:Rect2,bg:=Color("#181612f0"))->Panel:
 var block:=Panel.new()
 block.position=box.position
 block.size=box.size
 block.mouse_filter=Control.MOUSE_FILTER_IGNORE
 block.add_theme_stylebox_override("panel",box(bg,EDGE))
 parent.add_child(block)
 return block

static func board_label(parent:Node,value:String,box:Rect2,px:int,hue:=Color("#f4e9d7"))->Label:
 var label:=Label.new()
 label.text=value
 label.position=box.position;label.size=box.size
 label.add_theme_font_override("font",TITLE if px>=24 else TEXT)
 label.add_theme_font_size_override("font_size",px)
 label.add_theme_color_override("font_color",hue)
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 parent.add_child(label)
 return label

static func board_button(parent:Node,value:String,box:Rect2,callback:Callable)->Button:
 var button:=Button.new()
 button.text=value
 button.position=box.position;button.size=box.size
 button.focus_mode=Control.FOCUS_NONE
 action(button,value.begins_with("Начать") or value=="Новая партия")
 button.pressed.connect(callback)
 parent.add_child(button)
 return button

static func board_number(parent:Node,box:Rect2,minimum:int,maximum:int,increment:int)->SpinBox:
 var picker:=SpinBox.new()
 picker.position=box.position
 picker.custom_minimum_size=box.size
 picker.min_value=minimum
 picker.max_value=maximum
 picker.step=increment
 picker.get_line_edit().context_menu_enabled=false
 parent.add_child(picker)
 return picker
