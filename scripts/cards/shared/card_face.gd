extends Control
## One reusable card face for book illustrations, UI and 3D texture projection.
## Physical ID controls selection; display ID allows Spider repeated suits.
const ATLAS=preload("res://assets/cards/spatial/playing_cards.jpg")
const BACK:=52
var card_id:=-1
var display_id:=-1
var down:=true
var selected:=false
var _flip_tween:Tween
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 custom_minimum_size=Vector2(1,1)
 queue_redraw()
func bind(id:int,face_down:bool=false,display_card_id:int=-2)->void:
 card_id=id;display_id=id if display_card_id==-2 else display_card_id
 down=face_down or id<0 or display_id<0
 queue_redraw()
func highlight(value:bool)->void:
 if selected!=value:selected=value;queue_redraw()
func _notification(what:int)->void:
 if what==NOTIFICATION_RESIZED:queue_redraw()
func _draw()->void:
 if size.x<=0. or size.y<=0.:return
 var box:=Rect2(Vector2.ZERO,size)
 var face:=BACK if down else posmod(display_id,52)
 var region:=Rect2(Vector2((face%8)*192+6,(face/8)*256+6),Vector2(180,244))
 # The physical 3D card and every printed teaching example sample the same
 # exact atlas. No secondary simplified face or hidden-rank approximation.
 draw_texture_rect_region(ATLAS,box,region,Color.WHITE,false,true)
 var edge:=StyleBoxFlat.new();edge.draw_center=false
 edge.set_corner_radius_all(roundi(size.x*.05))
 edge.set_border_width_all(3 if selected else 1)
 edge.border_color=Color("#e8c773") if selected else Color("#88856f")
 draw_style_box(edge,box)
func flip_to(id:int,face_down:bool,display_card_id:int=-2)->void:
 if not is_inside_tree():bind(id,face_down,display_card_id);return
 if is_instance_valid(_flip_tween):_flip_tween.kill()
 pivot_offset=size*.5
 _flip_tween=create_tween();_flip_tween.tween_property(self,"scale:x",.04,.10).set_trans(Tween.TRANS_SINE)
 _flip_tween.tween_callback(bind.bind(id,face_down,display_card_id));_flip_tween.tween_property(self,"scale:x",1.,.12).set_trans(Tween.TRANS_SINE)
static func make(id:int,face_down:bool=false,display_card_id:int=-2)->Control:
 var node:=new();node.bind(id,face_down,display_card_id);return node
