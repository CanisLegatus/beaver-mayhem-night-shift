# Physical tabletop interaction contract

Use one `scripts/systems/tabletop_interaction.gd` instance per active
physical player rig. Guard's shared cards, original FreeCell and all
intellectual games use the **same instance**; a venue does not own another
touch or gaze engine. New locations configure the controller with their
camera, logical and rendered viewport sizes, player look sensitivity, camera
pose/tween callbacks, and focus callback.

A game supplies its independent rules/state and physical surface adapter:
- `press(viewport_px) -> bool`: claims an actual card/tile/figure hit.
- `drag(viewport_px, viewport_delta) -> bool`: natural manipulation while
  maintaining the claim; false passes the gesture to free camera movement.
- `release(viewport_px, logical_delta, held_ms, claimed)`: validates and
  commits a game action (or cancels); the controller never makes a rule move.
- `cancel()`: removes only uncommitted previews/pointer state.
- Optional `resume_hit(viewport_px)`: real board plane hit while glancing;
  tapping it resumes view without also making a move.

The controller owns touch/mouse identity, projection, edge/swipe arbitration,
cancellation, return angle and camera transition initiation. A small glance
settles automatically at release, and a larger glance returns on alignment or
a real board tap. Venue callbacks alone hide/restore the HUD and held model;
the underlying board and saved state stay parked in the location.

Do not create a new gesture/camera loop per game. Keep rule validation
independent, supply the board extent and physical hit coordinates, and reuse
the shared camera framing/HUD gutter. Reserve the right HUD gutter and lower
toolbar space; no world card or tile may be behind a live touch control.
Guard pause cancels the shared pointer before pausing and retains the game.
Legacy Durak's old GUI hand renderer remains an adapter to the pre-existing
world free-look path; migrating its bespoke GUI hand is out of this pass.


## Shared physical ray and fixed-camera adapters

Use the static picking primitives on the same controller for every surface:
- `viewport_pixel(at, control_size, render_size)` transforms logical touch
  coordinates to the actual 3D viewport. Do not mix root GUI pixels and
  SubViewport resolution.
- `ray_plane(origin, direction, frame, height, extent, epsilon, forward_only)`
  returns a local hit XYZ and original world-ray parameter W (INF on miss).
  Pass each moving mesh's *current* transform; compare W for nearest-hit
  ordering even on differently scaled or rotated cards.
- `plane_point(camera, px, frame, height, extent)` returns a local point
  or null. Per-game coordinate/grid conversion belongs to the stage.
- `ray_aabb(origin, direction, world_transform, bounds, max_distance)`
  returns the hit world point, with optional finite segment for mechanical
  pieces. Local AABB comes from the actual physical object.

Chess/Go/backgammon use `configure_projection()` and `route(..., false)` on
the existing controller. Such fixed-camera rooms need no gaze rig or fake camera
poses. Preserve each game's press/release conventions and explicit focus
cancellation. Billiards uses the same plane math but retains its separate
physical aiming/strike policy. Its fixed movement-pad and board/aim thumb
channels reuse the same route independently (dual-thumb input); the meter's
two-step strike remains an intentional press-timed GUI action, not a gaze
gesture. Opposite-channel fingers cannot claim the same event. The puzzle
console may still delegate an in-world monitor hit to its SubViewport. Book gesture/picking and world physics
interaction are complementary adapters, not replacements for this contract.
