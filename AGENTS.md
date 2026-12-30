# Night Shift development guide

- This separate repository is Beaver Mayhem: Night Shift; do not make changes to the old global-world repository unless the owner explicitly requests them.
- Before changing any visible game art, lighting, materials, UI, characters or props, read `ART_DIRECTION.md` in full. Follow its reference contract and latest correction benchmark; do not reinvent the art direction. No uniform blue tint, grayscale mud, placeholder primitives or screenshot-only effects. Keep all existing physical 3D interactions, camera and mobile gameplay.
- Use actual Godot gameplay captures with matching conditions and review visual quality independently of test status. Keep Android target budgets and document the distinction between desktop/packed tests and physical Android testing.
- Preserve real recorded game audio and verify the production menu-to-shift path against exported resources (`tools/release/night-shift-packed-boot.gd`). Keep the menu theme slow, mysterious piano/Rhodes jazz and documented CC0/public domain.
- Keep release preparation separate from public publication; use the existing automatic Android workflow and explicit user release command. Keep the signer and package identity stable. Do not remove used assets or degrade quality to optimize performance.
