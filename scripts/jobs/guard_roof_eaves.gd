extends RefCounted
## Render-only soffits for open-bottom gables in the shipped background GLBs.
## Each tuple is the exact local eave rectangle [xmin, zmin, xmax, zmax, y]
## measured from its six-triangle roof component. A shallow enclosed fascia
## overlaps the facade top instead of leaving a sky-visible zero-thickness seam.
const DISTRICT=[
 [-22.55,-34.30,-15.05,-28.90,8.10],[15.05,-34.30,22.55,-28.90,8.10],[2.75,-55.20,17.25,-44.80,10.80],
 [-40.,-18.40,-30.,-6.60,8.10],[-40.,10.10,-30.,21.90,8.10],
 [30.,-18.40,40.,-6.60,10.80],[30.,10.10,40.,21.90,10.80],
 [-13.,30.20,-1.,39.10,10.80],[16.,30.20,28.,39.10,10.80],
 [-70.02,-68.35,-55.98,-61.65,8.10],[-28.02,-68.35,-13.98,-61.65,10.80],[13.98,-68.35,28.02,-61.65,8.10],[55.98,-68.35,70.02,-61.65,10.80],
 [-70.02,57.65,-55.98,64.35,10.80],[-28.02,57.65,-13.98,64.35,13.50],[13.98,57.65,28.02,64.35,10.80],[55.98,57.65,70.02,64.35,13.50],
 [-68.40,-57.02,-61.60,-42.98,8.10],[-68.40,-15.02,-61.60,-.98,8.10],[-68.40,26.98,-61.60,41.02,8.10],
 [61.60,-57.02,68.40,-42.98,10.80],[61.60,-15.02,68.40,-.98,10.80],[61.60,26.98,68.40,41.02,10.80]]
const BACKDROP=[
 [-9.87,12.55,-4.13,17.85,4.12],[-3.22,14.05,3.62,19.75,3.52],[4.33,13.55,11.07,18.85,4.57],
 [14.13,5.80,20.27,12.,4.27],[13.03,13.85,20.57,20.95,3.67]]
const NEAR_A=[[-7.38,-2.14,7.38,2.14,8.02]]
const THICKNESS:=.12
static var _cache:Dictionary={}

static func _batch(key:String,rows:Array)->ArrayMesh:
 if _cache.has(key):return _cache[key]
 var surface:=SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var box:=BoxMesh.new()
 box.size=Vector3.ONE
 for r:Array in rows:
  var size:=Vector3(float(r[2])-float(r[0]),THICKNESS,float(r[3])-float(r[1]))
  var center:=Vector3((float(r[0])+float(r[2]))*.5,float(r[4])-THICKNESS*.5+.002,(float(r[1])+float(r[3]))*.5)
  surface.append_from(box,0,Transform3D(Basis.from_scale(size),center))
 var mesh:=surface.commit()
 _cache[key]=mesh
 return mesh

static func apply(root:Node)->void:
 var key:=root.scene_file_path.get_file()
 var rows:Array=[]
 match key:
  "keeper-neighborhood-r13.glb":rows=DISTRICT
  "court_backdrop.glb":rows=BACKDROP
  "street-tenement-r13-a.glb":rows=NEAR_A
  _:return
 if root.has_node("ClosedRoofSoffits"):return
 var source:Material=null
 for part:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if String(part.name).ends_with(" · roof") or String(part.name).contains("corrugated roofing"):
   source=part.get_active_material(0);break
 if source==null:return
 var cap:=MeshInstance3D.new()
 cap.name="ClosedRoofSoffits";cap.mesh=_batch(key,rows)
 cap.material_override=source
 cap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 # Existing roof physics and NPC paths remain authoritative.
 cap.set_meta("guard_walk_collider",true)
 root.add_child(cap)
