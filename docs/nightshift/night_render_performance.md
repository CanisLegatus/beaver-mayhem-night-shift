# Night lighting — zero-contribution render work

Baseline: v0.4.7, official main f9621eabdfee72223659efca3dc46cc57fddcfee
(tree 1de68fa0f87cc7c5f957c7045b3cf975b9e90da0).

## Changes
- The directional key is invisible only when the original calculated direct
  solar **and lunar** energy is exactly zero. Nonzero energy, direction,
  cull mask, and shadow settings are unchanged. Daylight and twilight retain
  all actual shadows; the exterior fill, room and yard fixtures, wet optics,
  and handheld shadowed spotlight retain their original settings.
- The atmospheric cloud baker skips the high ice lookup and solar-facing
  low-cloud density/self-shadow calculation only at exactly zero direct
  solar weight. This saves at most 21 3D texture samples per integrated texel
  at 10 steps. The existing opacity integral, indirect scattering, sample
  count, cache size, update frequency, and weather are unchanged.
- Avoid some unchanged light/HUD property assignments; explicitly include
  the handheld flashlight tick in the optional CPU profile.
- The flashlight itself is not simplified. Range 18 m, cone 24 degrees,
  original shadow atlas and mesh/material/receiving/casting layers retained.
  Analysis found its actual held mesh is entirely behind its own beam; the
  renderer already rejects those bounds at the original test pose. No
  speculative layer or caster overhaul shipped.

## Verification
- Full mounted deterministic clock sweep: 781 samples including 384 exactly
  zero and 397 positive energy points; 2346/2346 assertions, preserving
  original energy formula and shadow configuration.
- Native GL Compatibility shader A/B: 12 conditions × 128×128 RGBA, 6/10
  march steps, exact -10° and ±0.001° twilight, night, day, storm and clear.
  All 786,432 bytes identical. Reproduce with the pristine 0.4.7 shader:
  `git show v0.4.7:scripts/atmosphere/sky_integrator.gdshader > /tmp/sky-before.gdshader`
  then `godot --path . --script tests/nightshift/night_cloud_shader_ab.gd -- /tmp/sky-before.gdshader`.
  Software GL timer readings are asynchronous, not usable GPU timings.
- Actual mounted scene at 640×360, MSAA 2×, same stationary camera and zero
  direct energy, animation/time paused for A/B; actual visible directional
  key vs hidden key. Four sampled rendered frames per phase after settle.
  The loading logic and audio prewarm ran; the full rendered warmup was
  skipped to isolate this diagnostic on the software GL runner.

| Scenario | Visible draw calls before→after | Shadow primitives rasterized before→after |
|---|---:|---:|
| Blackout, handheld off | 854→408 | 390452→0 |
| Blackout, handheld on, stationary | 1156→413 | 400792→0 |

The second row's zero means no shadow primitives rasterized on those sampled
stationary frames, not that the flashlight stopped casting shadows: positional
shadow-map caching is active. The actual held spotlight remains enabled. No
shadow quality or distance reduction. Image comparison: blackout 275 of
230400 pixels differed, handheld on 273 of 230400; all differences were in
a 154×9 pixel strip seen through the window (mean RGBA code difference
0.00131 and 0.00128 respectively; max 11 and 9). Entire interior and beam
were identical in the captured images. Repeat old image also differed
slightly from first old image because some shader/renderer state is temporal.
- Movement A/B: same seven sampled camera bearings with a live held
  flashlight, A/B/A (original visible zero-energy key / hidden / original).
  Native medians in repeat original vs candidate: 1269→571 visible draw
  calls (−55.0%), 593126→191826 shadow primitives (−67.7%), with
  nonzero actual portable shadow pass retained. 1194.65→745.596 ms software
  renderer wall median, not a hardware benchmark. At matched bearing the
  207 changed pixels are all confined to the same small outside-window
  strip (mean absolute RGBA delta 0.000803); interior beam unchanged.
  Reproduce: `godot --path . --script tests/nightshift/night_light_turn_ab.gd`;
  photos saved under `user://night-light-ab`.
- Regression: flashlight battery ledger 13/13, power grid 385/385, sky 9/9,
  sky portal 2000/2000, scripted weather 35/35, wet film 8/8, smoke 48/48.
- 120 toggle check: scene node count unchanged (3128); original held mesh IDs
  stayed resident, no repeated instantiation.
- Physical Poco X7 Pro / Redmi A5 unavailable: native counters are software
  GL metrics, not Android GPU/FPS. Small deterministic A/B samples are not
  statistically valid P99/P99.9 estimates. No claim that every hitch is fixed.
