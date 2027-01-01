extends SceneTree
# Diagnostic only: render the real old/new shader with the same production
# atmospheric LUT and volume; no gameplay or render settings are modified.
const Data=preload("res://scripts/jobs/guard_science_data.gd")
const Renderer=preload("res://scripts/atmosphere/renderer.gd")
const Candidate=preload("res://scripts/atmosphere/sky_integrator.gdshader")
const SIZE:=Vector2i(128,128)
var baseline:Shader
var radiance:ImageTexture
var density:ImageTexture3D
var views:Array[SubViewport]=[]
var mats:Array[ShaderMaterial]=[]

func _initialize()->void:_test.call_deferred()

func _test()->void:
 if DisplayServer.get_name()=="headless":
  printerr("Requires actual native renderer; not a headless shader proof.")
  quit(2);return
 var args:=OS.get_cmdline_user_args()
 var path:="" if args.is_empty() else args[0]
 if not FileAccess.file_exists(path):
  printerr("Missing baseline shader: ",path);quit(2);return
 baseline=Shader.new();baseline.code=FileAccess.get_file_as_string(path)
 radiance=Renderer._texture(Data.ATMOSPHERE)
 density=Renderer._make_volume(Data.CLOUD_DENSITY)
 for sh:Shader in [baseline,Candidate]:
  var v:=SubViewport.new();v.size=SIZE;v.disable_3d=true;v.transparent_bg=true
  root.add_child(v)
  v.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
  v.render_target_update_mode=SubViewport.UPDATE_DISABLED
  var rect:=ColorRect.new();rect.size=Vector2(SIZE);v.add_child(rect)
  var mat:=ShaderMaterial.new();mat.shader=sh
  mat.set_shader_parameter("radiance",radiance)
  mat.set_shader_parameter("cloud_density",density)
  mat.set_shader_parameter("atlas_size",Vector2(SIZE))
  rect.material=mat
  views.append(v);mats.append(mat)
  RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(),true)
 var count:=0;var bad:=0
 # Both sample counts; exact boundary, deep night, immediate positive
 # twilight, near-sunrise/daytime, clear/stratus/towering cloud conditions.
 for case:Array in [[-15.,1.4,.48,10],[-10.8,2.8,.85,10],[-10.,1.95,.72,10],[-10.001,2.1,.75,6],[-9.999,2.1,.75,6],[-8.42,1.25,.42,10],[-3.,2.8,.85,10],[3.,1.5,.51,6],[24.,1.5,.51,10],[-10.7,.0,.0,6],[5.,.04,.23,10],[-10.7,3.,1.,10]]:
  var elevation:float=deg_to_rad(case[0])
  for mat in mats:
   mat.set_shader_parameter("sun_direction",Vector3(cos(elevation)*.8,sin(elevation),cos(elevation)*.6))
   mat.set_shader_parameter("weather_seconds",1234.5)
   mat.set_shader_parameter("world_seed",13.)
   mat.set_shader_parameter("formation",case[1])
   mat.set_shader_parameter("cloud_cover",case[2])
   mat.set_shader_parameter("cloud_steps",case[3])
  for vp in views:vp.render_target_update_mode=SubViewport.UPDATE_ONCE
  await process_frame;await RenderingServer.frame_post_draw
  var images:Array[Image]=[]
  for vp in views:images.append(vp.get_texture().get_image())
  var cpu:Array=[];var gpu:Array=[]
  for vp in views:
   cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()))
   gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
  var old:PackedByteArray=images[0].get_data()
  var new:PackedByteArray=images[1].get_data()
  var max_diff:=0;var changed:=0;var nonzero:=0;var sums:=0
  for i in old.size():
   var d:=absi(int(old[i])-int(new[i]))
   max_diff=maxi(max_diff,d);changed+=int(d>0)
   sums+=int(old[i]);nonzero+=int(old[i]>0)
  count+=1
  if old.size()!=new.size() or (nonzero==0 and float(case[1])>.01) or max_diff!=0:bad+=1
  print("SKY_AB ",case," bytes=",old.size()," changed=",changed," max_diff=",max_diff," nonzero=",nonzero," sum=",sums," render_cpu_ms=",cpu," render_gpu_ms=",gpu)
 print("Sky lossless shader A/B ",count-bad,"/",count," (exact RGBA identity)")
 quit(int(bad>0))
