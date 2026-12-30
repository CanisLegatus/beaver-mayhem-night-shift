# Night Shift — standalone acceptance

Source baseline: Beaver Mayhem v0.40.0 commit `f04068215361fd4e663553bc6e6b53b9702c6d19`. Four physical solitaire fixes originate from preview `a4238e8912da7e0f1da8dbde8a5a46b15ee55c36`; compact HUD latest `5b2050b01339fd4fcc416452dd0c3e45927511c9`. Source file selection and exact blob provenance are in `EXTRACTION.json`. Original Godot 4.7.2 `.import` sidecars restored after local 4.8 testing. No global scene, world pack, faction, metro, harbor, career loop, or `scripts/game.gd` shipped.

## Local real Godot 4.8 headless checks

- Direct standalone public title/actual room routes: 43/43; 37/37 separate smoke including Escape/Android Back and pause/resume, original 3D chess, Go, billiards, 21, kitchen, Jigota and new backgammon.
- Physical street-to-terminal touch route: 34/34. Gate, yard, door and chair remain actual spatial controls.
- Payroll: 20/20. Physical terminal one payout, PEST debt withholding, phone, receipt and actual walking through the gate.
- Cold save/restore: 10/10. 52 physical card instances restored, same unfinished layout, shared wallet, books, cabinet, stock, elapsed clock, unpaid dawn. A newer explicit save cannot be overwritten by an older asynchronous snapshot. Autosave runs on a bounded worker, 10s cadence.
- Card core: 139/139; physical guard cards: 44/44; final solitaire parity: 74/74 including stand, look, draw, shot, exact same card layout and non-overlapping HUD.
- Intellectual core 19/19, 21 complete modules 381/381, physical guard shelf/books 32/32.
- Night duration: 39/39.
- Backgammon: 2740/2740 rule tests, 8 complete AI games, real room 9/9. Short backgammon without doubling/stakes.
- Public layout in bounds at 960×540, 1280×720, 1200×540, 960×450, 720×540.

Independent graphics acceptance of parity in original project: 78/78 exact Godot 4.7.2, headless 74/74. Local standalone testing above is headless 4.8, not physical Android FPS. Some multi-room headless shutdown runs warn about 0-reference RefCounted objects under Godot 4.8 (intermittent 2–4); individual cold-save, checkout, physical tabletop and pure rule runs are clean. Local audio players explicitly stop/release streams. Do not equate these tests with Android hardware profiling.

Pinned 4.7.2 graphical standalone QA is defined in `.github/workflows/night-shift-gameplay-qa.yml`; native Android export/sign/package checks are separate. New repo has independent package and save location; no automatic original game save migration.
