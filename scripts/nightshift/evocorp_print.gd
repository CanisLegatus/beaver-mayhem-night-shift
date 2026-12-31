extends RefCounted
## One immutable shared ink asset, applied to existing UV art / page canvases.
# Exact transparent ink from the owner's original printed reference.
const INK:Texture2D=preload("res://assets/nightshift/branding/evocorp-print-symbol-dark.png")
const FOIL:Texture2D=preload("res://assets/nightshift/branding/evocorp-print-symbol-light.png")
const WORD_INK:Texture2D=preload("res://assets/nightshift/branding/evocorp-print-word-dark.png")
const WORD_FOIL:Texture2D=preload("res://assets/nightshift/branding/evocorp-print-word-light.png")
static func draw_stamp(canvas:CanvasItem, at:Vector2, width:float, light:=false, alpha:=1., horizontal:=false)->void:
 var color:=Color(1.,1.,1.,alpha)
 var seal:=FOIL if light else INK
 var word:=WORD_FOIL if light else WORD_INK
 var h:=width*float(seal.get_height())/float(seal.get_width())
 canvas.draw_texture_rect(seal,Rect2(at,Vector2(width,h)),false,color)
 # The italic original wordmark, not a reconstruction using a game font.
 var word_width:=width*(1.60 if horizontal else 1.35)
 var word_height:=word_width*float(word.get_height())/float(word.get_width())
 var text_at:=Vector2(width+5.,(h-word_height)*.5) if horizontal else Vector2((width-word_width)*.5,h+2.)
 canvas.draw_texture_rect(word,Rect2(at+text_at,Vector2(word_width,word_height)),false,color)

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
