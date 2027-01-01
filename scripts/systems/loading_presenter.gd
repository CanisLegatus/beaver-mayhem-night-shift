extends RefCounted
## Shared R30 art and progress widgets. Geometry and error handling stay with
## the established loading layouts; only actual completed work sets progress.
const ART:Texture2D=preload("res://assets/jobs/guard/guard-loading-r30.webp")
const MOTION:Shader=preload("res://scripts/jobs/guard_loading_art_r30.gdshader")

static func art_widget(label:String,stretch:int)->TextureRect:
 var art:=TextureRect.new()
 art.name=label;art.texture=ART
 art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 art.stretch_mode=stretch;art.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var motion:=ShaderMaterial.new();motion.shader=MOTION;art.material=motion
 return art

static func progress_widget(label:String,background:Color,foreground:Color,radius:int)->ProgressBar:
 var bar:=ProgressBar.new();bar.name=label;bar.min_value=0
 bar.show_percentage=false;bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var track:=StyleBoxFlat.new();track.bg_color=background;track.set_corner_radius_all(radius)
 var fill:=StyleBoxFlat.new();fill.bg_color=foreground;fill.set_corner_radius_all(radius)
 bar.add_theme_stylebox_override("background",track);bar.add_theme_stylebox_override("fill",fill)
 return bar

static func percent(completed:int,total:int)->String:
 return "%d%%"%floori(100.*float(completed)/float(maxi(total,1)))
