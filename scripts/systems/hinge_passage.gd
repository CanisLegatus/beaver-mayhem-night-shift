extends Node
## A moving physical leaf never pushes or cages the walking capsule.
## Exceptions belong only to this player and this articulated leaf; its
## housing, wall, other leaves and NPC collision remain untouched. Re-arm
## after the animation and only once the capsule clears the final geometry.
var actor:CharacterBody3D
var shape:CollisionShape3D
var ignored:Array[PhysicsBody3D]=[]
var leaf_rids:Dictionary={}
var query:=PhysicsShapeQueryParameters3D.new()
var moving:=false
var motion:Tween
var settle_ticks:=0

static func for_leaf(leaf:Node3D)->Node:
 if not is_instance_valid(leaf):return null
 var existing:=leaf.get_node_or_null("HingePassage")
 if is_instance_valid(existing):return existing
 var node=load("res://scripts/systems/hinge_passage.gd").new()
 node.name="HingePassage";leaf.add_child(node)
 return node

func _ready()->void:set_physics_process(false)

func begin(player:CharacterBody3D)->void:
 moving=true;motion=null;settle_ticks=0;set_physics_process(false)
 if not is_instance_valid(player):return
 if is_instance_valid(actor) and actor==player and not ignored.is_empty():
  set_physics_process(true);return
 _release()
 actor=player
 for c:CollisionShape3D in actor.find_children("*","CollisionShape3D",true,false):
  if not c.disabled and c.shape is CapsuleShape3D:shape=c;break
 if not is_instance_valid(shape):return
 var existing:=actor.get_collision_exceptions()
 var leaves:Array=get_parent().find_children("*","PhysicsBody3D",true,false)
 if get_parent() is PhysicsBody3D:leaves.push_front(get_parent())
 for leaf:PhysicsBody3D in leaves:
  if not leaf.is_inside_tree() or leaf==actor or existing.has(leaf) or (leaf.collision_layer&actor.collision_mask)==0:continue
  actor.add_collision_exception_with(leaf)
  ignored.append(leaf);leaf_rids[leaf.get_rid()]=true
 query.shape=shape.shape;query.collision_mask=actor.collision_mask
 query.exclude=[actor.get_rid()];query.margin=.018
 query.collide_with_bodies=true;query.collide_with_areas=false
 set_physics_process(not ignored.is_empty())

# Watch the actual tween, not elapsed wall time. Motion.cancel/kill, an
# interrupted/finished composite tween and scene restore all terminate it.
# An explicitly paused tween remains valid, so it cannot re-arm early.
func watch(tween:Tween)->void:
 motion=tween
 set_physics_process(not ignored.is_empty())

func finish()->void:
 moving=false;motion=null
 # Moving static/animatable bodies may reach their endpoint after a physics
 # synchronization. Wait one tick before asking the actual collision world.
 settle_ticks=1
 set_physics_process(not ignored.is_empty())

func _physics_process(_dt:float)->void:
 if moving:
  if is_instance_valid(motion) and motion.is_valid():return
  finish();return
 if not is_instance_valid(actor) or not is_instance_valid(shape) or not actor.is_inside_tree():
  _release();return
 if settle_ticks>0:settle_ticks-=1;return
 query.transform=shape.global_transform
 # The direct query is independent of the character's exception list.
 # It observes the actual closed/open collision at the final angle.
 var overlaps:=actor.get_world_3d().direct_space_state.intersect_shape(query,128)
 for result in overlaps:
  if leaf_rids.has(result.rid):return
 _release()

func _release()->void:
 if is_instance_valid(actor):
  for leaf in ignored:
   if is_instance_valid(leaf):actor.remove_collision_exception_with(leaf)
 ignored.clear();leaf_rids.clear();actor=null;shape=null;motion=null
 set_physics_process(false)

func _exit_tree()->void:_release()
