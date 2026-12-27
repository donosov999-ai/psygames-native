# Runner pilot: sources and offline assets

- `decoration-tents.glb`: Kenney, **Racing Kit**, CC0. Based on
  [Starter Kit Racing, pinned commit](https://github.com/KenneyNL/Starter-Kit-Racing/tree/2f2e5f2646dda89cb21d4e8539bab60c6e955dc8);
  [upstream license statement](https://github.com/KenneyNL/Starter-Kit-Racing/blob/2f2e5f2646dda89cb21d4e8539bab60c6e955dc8/README.md#license).
  Bundled GLB includes the original texture so it loads entirely offline:
  upstream model blob `f1592cf96c3d1f2316950bb891cd3c533f57a84d`,
  upstream texture blob `3450571406e10d758b4dad6b32c43f61caecfc9b`,
  combined model blob `4973b46a15c23eddd07e328fb98212bcaedd847c`.
  No Godot runtime, code, audio, or network asset loading.
- [Flutter Games Endless Runner, EndlessWorld](https://github.com/flutter/games/blob/e3ba3c566e332c6f6c0dd54ce2a6306b7abf114b/templates/endless_runner/lib/flame_game/endless_world.dart):
  separation of world objects from the camera and removal of spent objects.
  The pilot adapts this idea to depth culling, a bounded bolt lifetime and a
  reusable render-node pool. No upstream source, graphics, or audio copied.
- Bird, spacecraft, asteroids, targets and star field are original procedural
  geometry. The app uses its already bundled Flutter Scene renderer.
- `tiles/*.webp` — 13 обложек карточек «3D-забеги», по одной на хаб, имя файла = `RunnerHub.id`.
  Нарисованы для PsyGames 26.12.2026 (светлая «Аврора»), переданы архивом `runner-hub-tiles-13.zip`.
  «Языки» ждут первого забега в этом хабе.
