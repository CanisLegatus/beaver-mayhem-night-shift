# Night Shift — art correction pass

Visual acceptance: the rainy bicycle/workbench is the benchmark. Compare the same camera and weather in the actual game. Deep navy and cyan natural illumination, local amber lamps, individually functional mains and flashlight. Avoid lifting the global black level indiscriminately. Natural forms, controlled hand-painted surfaces, weathered but not noisy, real interactive models, all shift mechanics preserved.

## R3 material provenance
Original source atlas generated with OpenAI ImageGen for Night Shift specifically, unlit albedo requested. Source is preserved as qa/final/imagegen-r3-source-atlas.png (do not ship). Generator: qa/imagegen_r3.py makes original art-directed periodic tiles, 192x192 exactly, independent palette and roughness/normal/ORM maps. The generated imagery is exclusively used as texture data on actual geometry. It is not a game screenshot. Normal maps are modest art-directed inferred surface relief, not physically measured; blue metallic mask and green roughness are deliberately authored physically appropriate controls. UV texture repetition inspected in qa/final/imagegen-r3-tiled-preview.png; all five albedo edge value means exactly zero difference, largest normal mean difference 0.988 pixel-channel value, roughness/metallic packed ORM edge difference <= 0.010. No additional GPU texture memory, shaders or samplers. Five existing families updated, remaining materials stay unchanged.

Full unexported source atlas and tiling evidence retained with the art QA.
