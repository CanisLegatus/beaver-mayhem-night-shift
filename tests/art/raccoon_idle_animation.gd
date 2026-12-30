extends SceneTree
# Imported asset check: clips and timing remain exact on both mobile LODs; the
# authored expressive head/tail curves actually arrive as animated bone tracks.
var bad:=0
func _initialize()->void:_run.call_deferred()
func ck(v:bool,msg:String)->void:
 if not v:bad+=1;printerr("FAIL ",msg)
func _run()->void:
 var extents:=[]
 for suffix in ["","-low"]:
  var m:Node3D=load("res://assets/jobs/guard/raccoon/raccoon"+suffix+".glb").instantiate()
  root.add_child(m);await process_frame
  var ap:AnimationPlayer=m.find_children("*","AnimationPlayer",true,false).front()
  var rig:Skeleton3D=m.find_children("*","Skeleton3D",true,false).front()
  for clip in ["idle","sniff"]:
   var duration:float=3. if clip=="idle" else 2.
   ck(ap.has_animation(clip),"existing "+clip)
   ck(is_equal_approx(ap.get_animation(clip).length,duration),"length "+clip)
   ap.play(clip);ap.seek(0.,true)
   var start:Quaternion=rig.get_bone_pose_rotation(rig.find_bone("head"))
   var max_angle:=0.
   for i in range(1,60):
    ap.seek(duration*float(i)/60.,true)
    var q:Quaternion=rig.get_bone_pose_rotation(rig.find_bone("head"))
    max_angle=maxf(max_angle,rad_to_deg(start.angle_to(q)))
   extents.append(max_angle);print("RACCOON IMPORTED ",suffix," ",clip," head_arc_deg=",max_angle)
   ck(max_angle>=6. and max_angle<=26.,"expressive but bounded head sweep "+clip)
  m.queue_free();await process_frame
 ck(absf(extents[0]-extents[2])<.2 and absf(extents[1]-extents[3])<.2,"mobile high/low phase and excursion match")
 quit(int(bad>0))
