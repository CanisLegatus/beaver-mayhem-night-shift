# Encounter director — profiles and guaranteed events

Night Shift uses active watch seconds (14 real minutes = 840 seconds), not the
compressed wall-clock shown in the booth. The director does not change campaign
tasks, payout, checkout, or day progression. Every current campaign day uses the default: scaled thief/radio quotas (2–4 / 5–7 / 8–11 / 12–14 total visitors) and original seeded raccoon chance. Older saved shifts retain their original duration and appointments.
New standard shifts do not schedule decorative ground observers. The single
roof observer role participates in the rare coordination scenario (8% roll, at most one, 105–560s; omitted
when fewer than two future ordinary appointments remain). The coordinator
selects one of six distinct crouched lookouts on two neighboring buildings
outside the yard. All six can be illuminated from collision-clear positions
within the existing flashlight range. The event-only route IDs do not change
the established catalog or its save indices.

## Editing

All authoring is in one small data file:
`scripts/nightshift/enemy_director_profiles.gd`. Set `DAY_PROFILE[day]` to a
named profile, and optionally patch `DAY_OVERRIDES[day]`. Dictionaries are merged
recursively; a replacement timeline is an array, not a merge by position.
`PRESETS`, `DAY_PROFILE` and `DAY_OVERRIDES` are deliberately empty. The
current feature supplies the architecture, not authored future days. New
story profiles can be added later by the game director. Synthetic test
profiles exist only in the regression script; none is selected in gameplay.

Each enemy policy has `enabled`, `mode`, `chance` (0..1), `min_count`,
`max_count`, `earliest`, `latest`, optional `route_id` and `options`.
`legacy` delegates to the existing seeded scheduler for the active duration. `directed` replaces
only that enemy kind, with independent deterministic chance/count/window rolls
plus exact authored events. `enabled:false` disables the kind.
Random counts are *appointments*, not the number of NPCs within one event.
For raccoons, `options.animals_min/animals_max` controls the animal roster.

A guaranteed timeline entry:
```gdscript
{"id":"chapter_3_opening","kind":"thief","at":120,"count":1,
 "route_id":"front_green_bin_attempt"}
{"id":"roof_look","kind":"observer","at":300,"count":1,
 "route_id":"north_tenement_rooftop_silhouette"}
{"id":"raccoon_story","kind":"raccoons","at":540,"count":8}
{"id":"coordination_story","kind":"coordinator","at":660,"count":1,
 "options":{"wave_count":2,"signal_window":22.0,"flashlight_hold":2.0}}
```
Timeline entries ignore probability rolls, but must have their kind enabled and
directed. IDs must be unique, names stable, and times between 32 and 802s on a
14-minute watch. Route IDs are validated against the existing authored catalog
and must match the role. For ordinary thieves, omit route_id to choose one
deterministically, or set `options.style` to `auto`, `direct` or `cautious`.
For observers, use a real observer route or omit route_id. If the editor creates
an incompatible profile (e.g. unknown route, two ordinary visits <38s apart),
`validate_profile` reports errors. The test catches these before release.

## Player encounters in the guard yard

The ordinary thief has two distinct encounter rules. An exposed, walking
actor retreats as soon as the existing 10 m awareness and unobstructed
world-geometry visibility check detects a player outside. Route tangent,
waypoint arrival and whether the guard stands in the next lane do not gate
this reaction. A genuinely covered, stationary hiding actor uses the separate
1.45 m close encounter check; a wall or other solid occluder still blocks
detection. The existing retreat and retry lifecycle remains authoritative,
and a thief already carrying a sack keeps the existing one-way departure.
The observer and roof-specific scripted actions retain their own rules.

## Finite budgets and existing constraints

Directed thief appointments replace the existing single-visit schedule and
disable the random legacy radio quota for that profile: author the desired
whole-shift total explicitly (0–24, subject to the available time window). Ordinary rows preserve the game's existing
watch format and ≥38s nominal spacing; a real appointment can still wait for
its physical actor/cast slot. The five-actor gameplay cap, dog, sacks and wages
stay unchanged. Coordination doesn't manufacture new thieves: it reserves
existing future ordinary indices and releases them to the normal bounded actor
queue after its fictional sequence. A guaranteed coordination slot requires
enough future appointments to be authored or preserved; invalid budgets are
reported, never silently expanded. Its exact scene may be deferred by physical
capacity or player intervention; no false teleport to meet the timestamp.

The current raccoon runtime supports one infestation during a watch (0–1
appointments, 2–25 animals). Observer slots support up to four authored
background encounters; only one observer can be physically live at a time.
Coordinator supports at most one per watch, with a 2–4 visitor wave,
4–24 seconds of signal time (22 by default, enough to hear the cue and look outside) and 0.5–4 seconds of continuous flashlight
exposure (strictly shorter than the signal window). Cross-kind events can be authored
at the same second. These limits are deliberate until their scene/save systems
are extended; configuration errors are surfaced instead of overloading Android.

## Persistence / integration

`EnemyDirector.ensure(night)` runs before `GuardRadio.attach` and actor setup
on a new paid campaign watch. It builds once; old already-running saves with no
director are inert and retain their original data. The plan, per-kind indices,
cursor and fired IDs are plain save data validated by `GuardNight.valid`.
`pop_due(night, kind)` advances a cursor only when a consumer accepts events.
It checks at most the next appointment plus already-due records, no per-frame
random rolls or scanning the whole schedule. If the scene is deferred, its
consumer must persist the pending event. Never reroll when opening a book,
redealing cards or restoring a save.

`GuardRaidGroup` consumes the directed thief/observer appointments through
their original schedule/index; raccoon state is seeded at the authored event
time with its authored roster. The coordinator consumes its own cursor.
The plan itself is independent of every scene. A future enemy type can extend
KINDS/LIMITS/SPACING and add one consumer instead of editing the campaign
mission system.

## Verification

Run the headless pure and runtime-adapter regression:
`godot --headless --path . --script res://tests/nightshift/enemy_director.gd`.
The test checks 1000 deterministic classic seeds against the original schedules,
rare budget/slots, explicit route and encounter timings, disabled types and
save/resume idempotency. `tests/nightshift/coordinated_incident_live.gd` mounts
the real paid scene and drives a guaranteed profile through the actual tick,
including the recorded radio cue, flashlight branch, ordinary repair and wave
without increasing the appointment budget. Physical Android testing remains separate.
