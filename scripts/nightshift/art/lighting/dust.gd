extends RefCounted
## A single batched, depth-tested pocket of dust, local to the desk light.
## The parent is the actual switched fixture, so the motes vanish in blackout.
static func attach(fixture:Light3D)->void:
 var quad:=QuadMesh.new();quad.size=Vector2.ONE*.006
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=quad;mm.instance_count=22
 var rng:=RandomNumberGenerator.new();rng.seed=7224
 for i in mm.instance_count:
  var p:=Vector3(rng.randf_range(-.37,.19),rng.randf_range(-.19,.12),rng.randf_range(.04,.44))
  mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*rng.randf_range(.65,1.1)),p))
 var instance:=MultiMeshInstance3D.new();instance.name="WarmTaskLampMotes";instance.multimesh=mm
 instance.custom_aabb=AABB(Vector3(-.5,-.35,-.1),Vector3(.8,.65,.74))
 var mat:=ShaderMaterial.new();mat.shader=preload("res://scripts/nightshift/art/lighting/dust.gdshader")
 instance.material_override=mat;instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 fixture.add_child(instance)
