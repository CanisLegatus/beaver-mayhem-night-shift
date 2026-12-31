# Night Shift — distinct fictional visitor vignettes
The 25 existing route IDs remain unchanged for old saves. New scenarios are
separate and appended. Ordinary direct routes are retained. The new scene
catalog includes 22 distinct start positions and 20 distinct endpoints.
Seventeen non-stealing observer scenes are supplemental appointments and never
reserve/alter sacks; eight theft vignettes participate in the ordinary theft
schedule. Five of those have explicit, different departure routes.

## Production geometry audit
- Five entries go over different actual solid street-facing fence panels,
  rather than through a gate or only the original side fence.
- Different window vignettes use the two physical front panes, compact final
  stance, and timed pauses; one subsequently attempts a sack from near side.
- The red skip is genuinely open; the selected compact interior body envelope
  (radius 0.18 m, height 0.70 m) fits between existing debris at the measured
  floor height. Visual QA rejected the first narrow location; the revised center also fits an oriented .44 × .62 × .20 m compact torso at four yaws. Actual visual rig still needs native acceptance.
  The green bank has closed lids, so its elevated sentry stays **on** the lid;
  it does not enter closed geometry. Behind-bin observers remain separate.
- Workshop vignettes differ in actions and outcome (peek toward bicycles,
  crouched sentry, tool pause before a theft, rear transit and departure).
- Four non-playable rooftop observers approach and depart from behind actual
  buildings. The far side ground starts were all ray-occluded from four
  representative playable yard eyes. Real rendered roof triangles were
  queried for each timed standing waypoint, not an imaginary height plane.
- The separate booth roof inversion is anchored at the exact sloping front
  eave above the left window; the head target lies in the physical pane's
  height range. Its model pose is handled by the actual scene runtime.
- The roof-to-sack leap remains its own stealing archetype and has the
  original single physical airborne trajectory and one-way post-landing exit.

Run `godot --headless --fixed-fps 30 --path . --script tests/guard_thief_scenario_geometry.gd -- --nightshift-test`.
The geometry fixture checks all ground paths, compact footprint, continuous
observer departures, alternate theft departures, actual rails, roof support
and rooftop starting occlusion against production scene geometry. Set
`NIGHTSHIFT_CAPTURE_DIR` under native graphical Godot for diagnostic overlays;
these are inspection views, not normal player HUD or runtime gameplay shots.
