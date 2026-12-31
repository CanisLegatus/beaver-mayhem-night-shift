extends RefCounted
## One immutable shared ink asset, applied to existing UV art / page canvases.
const INK:Texture2D=preload("res://assets/nightshift/branding/evocorp-mark.svg")
const FOIL:Texture2D=preload("res://assets/nightshift/branding/evocorp-mark-light.svg")
static func draw_stamp(canvas:CanvasItem, at:Vector2, width:float, light:=false, alpha:=.85)->void:
 var color:=Color(1.,1.,1.,alpha)
 var h:=width*2./3.
 canvas.draw_texture_rect(FOIL if light else INK,Rect2(at,Vector2(width,h)),false,color)
 var font:=ThemeDB.fallback_font
 var px:=maxi(8,roundi(width*.22))
 var word:="EvoCorp"
 var text_width:=font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
 var ink:=Color("#d9c7a1") if light else Color("#353743")
 ink.a=alpha
 canvas.draw_string(font,at+Vector2((width-text_width)*.5,h+px),word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

## Replace only the authored print texture, not geometry, collision or other surfaces.
static func replace_surface(root:Node, material_name:String, print_tex:Texture2D)->void:
 if root is MeshInstance3D and root.mesh!=null:
  for i in root.mesh.get_surface_count():
   var m:=root.get_active_material(i) as StandardMaterial3D
   if m!=null and m.resource_name==material_name:
    var ink:=m.duplicate() as StandardMaterial3D
    ink.albedo_texture=print_tex
    root.set_surface_override_material(i,ink)
 for child in root.get_children():replace_surface(child,material_name,print_tex)
