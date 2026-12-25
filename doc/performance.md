# Performance

What a frame and a start cost since the performance work of December 2026, where the time went, how
to measure it, and what new code has to keep to. The looks were not to change (doc/graphics.md):
every step was compared with pictures of the build before it, the loading with a dump of the whole
world.

## The numbers

Measured on the VPS on 25 Dec 2026, quality "medium", 844 × 390 at two pixels per point as on a phone, five
fixed spots (park, Oststadt, Kirmes, Ritterburg, Möwenbucht), standing and walking, old and new build in turns,
mean of two runs. "Before" is commit 7b3ea3f.

| | before | now | |
|---|---|---|---|
| Scripts per physics tick, natively | 2.78 ms | 0.27 ms | 10.4 × |
| A whole frame natively, without drawing | 3.58 ms | 0.72 ms | 5.0 × |
| Longest tick within four seconds, natively | 5.7 ms | 2.0 ms | 2.8 × |
| **A frame keeps the page busy (browser)** | 9.5 ms | 3.4 ms | 2.8 × |
| … scripts in it, per tick | 4.6 ms | 0.66 ms | 6.9 × |
| … scripts in it, per frame | 1.15 ms | 0.85 ms | 1.3 × |
| Draw calls in it: park, Oststadt, Kirmes, Ritterburg, Möwenbucht | 902, 704, 749, 335, 550 | 273, 308, 316, 171, 165 | 2.6 × |
| **A phone's GPU per frame (Mali-G57), worked out** | 50 million cycles | 27 million | 1.9 × |
| Download before the game starts | 80 MB | 12.5 MB | 6.4 × |
| Building the park in the browser | 11.4 s | 6.2 s | 1.8 × |
| Oststadt, Kirmes, Ritterburg, Möwenbucht | 6.5, 3.4, 2.5, 2.8 s | 4.0, 2.1, 1.8, 2.4 s | 1.2–1.6 × |

The owner asked for ten times. The scripts of a tick got there, a whole frame cannot without looking worse:
an empty page costs 0.6 ms, 250 draw calls 1.1 ms, and the GPU has to colour 1.3 million pixels, at about 13
cycles each by now. The GPU is worked out, not measured (below): real phones will differ, the ratio should
not by much.

## People and cars take turns

- **`Crowd`** (`src/actors/crowd.gd`): nobody but the player's character has a `_physics_process`. A
  step (needs, plans, steering, collisions) comes every 0.07–0.15 s for those on the screen, every
  0.2–0.5 s for the others, once a second for who is at home; the time in between adds up, so everybody
  still walks, hungers and plans at the same speed. Nobody goes further than 0.7 m in a step, or they
  could skip over a wall.
- In between, whoever is seen **glides** to where the step wants them, in every frame
  (`Actor.glide_on`), and their bodies move the more often the bigger they are on the screen (`POSES`:
  every frame up to 7 m from the camera, six times a second at 100 m).
- **`Traffic`** does the same with the town's cars. Parked cars are melted together (`ParkedCars`) and
  leave the melted mesh the moment they are touched.
- Turns lie in fixed physics ticks. So whoever has to wait for something shared must ask for the very
  next tick (`Crowd.hurry`): a vendor who always came right after somebody that spent the tick's path
  searches never planned anything again.
- Paths: the search looks at the goal more eagerly (`ParkMap.EAGER`, 9 ms → 1 ms through the town, 2 %
  longer ways), its smoothing reads the map's arrays directly.

## Few draw calls

A draw call costs the browser about 4–5 µs of processor time, whatever is in it.

- **`StaticBatch`** melts everything that never moves: one mesh per square of 64 m, material and reach
  (`REACHES`), one more per 32 m square with the bare shape of all that casts shadows. Builders just
  call `add()`; what has to stay a node of its own (it moves, it can be hidden) takes `add_own()`, single
  copies that may vanish (herbs) a `loose` `InstanceBatcher`. A switchable part of the world (a backdrop)
  needs a root of its own and `StaticBatch.finish(root)`.
- What melting takes away from the shaders comes along in `CUSTOM0`: where a plant stands, or where a
  corner lies on its own plank, wall or trunk, so patterns stay where they were.
- **`TreeField`**: far trees are one mesh per 130 m, near ones one per 32 m square, made while the camera
  comes closer. Which of the two shows a tree is decided in the shader, tree by tree. On the low level the near
  ones have the far ones' few leaves, but bark, wind and lamplight like the others.
- Lighter versions for the distance (`MeshKit.lods`, `lighter_piece`) come from Godot's importer, which
  works in the exported game, too. They are worked out once per thing, not per melted square. An angle of
  62° keeps the sides of a box apart.
- Natively in bulk: `Transform3D * PackedVector3Array`, `append_array`, `fill`. Even triangles are moved
  that way: numbers from 2²³ on count up in the last bit of a float (`MeshKit.Heap.i`).

## Shaders on a phone's GPU

Arm's offline compiler (`malioc`, not part of the project) says what a shader costs on a Mali: vertex
shaders are bound by what they read (every attribute, varying and global value costs a cycle), fragment
shaders by arithmetic. Hence:

- Global values a corner needs are packed (`now`: time of the year, wind, tree distance, snow).
- Work moves from the pixel to the corner where nobody sees it: the light on grass, flowers and far
  leaves, haze, the shadows of the clouds.
- `ALBEDO`, `EMISSION` and the sky's `COLOR` are read as sRGB, made linear and turned back: three gamma
  curves per pixel. `FOG = vec4(linear, 1.0)` with `ALBEDO = vec3(0.0)` is the only linear way out
  (`plant_far`, `sky`); lit shaders hand their colour over in `light()`.
- What covers much of the picture is drawn last (`Materials.ORDER`), so nothing is worked out that
  something in front hides. Without the depth prepass on the web: it drew everything twice.
- `solid` and friends lose switches that are off by a uniform: a branch on a uniform is free, a value
  that is only multiplied by zero is not.

## The page

`html/head_include` in `export_presets.cfg` (both web presets, checked by
`test_melting::test_web_exports_draw_straight_onto_the_canvas`):

- The picture goes straight onto the canvas. Godot's glue code draws it into a buffer of its own, copies
  that over and asks the GPU process for its state twice per frame; the page stood still for it.
- Of every shader Godot compiles four variants with lightmaps before anything is drawn, 164 of 250
  programs, and this game never uses one. Their text begins without `DISABLE_LIGHTMAP`; the page leaves
  them out. Nobody waits for a single shader any more, only for the finished program.

If a new Godot version compiles differently, the texts no longer match and everything is as Godot does it.

## Loading

- **What has to be downloaded**: the recorded voices were nine tenths of the package. On the web they are
  a file of their own (`voices.pck`, `tools/pack_voices.gd`), fetched while the world is built
  (`Voice._fetch`); until it is there, lines are only read. The other files are packed once, with brotli,
  when the image is built (`Dockerfile`, `nginx.conf`), and their dates come from their content, so a
  deploy that did not change a file does not make anybody load it again.
- **Grids** (`ParkMap`): row by row from tables, hills and shores only where they are, runs of equal cells
  at a time. A cell asked by a function call costs a hundred times what a line in a loop costs.
- **Shapes** (`MeshKit`): boxes, cylinders, balls and rings are built corner by corner once, one unit in
  size, then stretched and coloured natively (`_stamp`).
- While an area is built every mesh keeps its corners at hand (`MeshKit.melting`): asking the mesh for them
  means waiting for the graphics card, more than a thousand times.
- **Later**: the seasons' decorations are made when their season comes, or step by step while the one
  before runs out (`SeasonalDecor.prepare`); ambient sounds when they are first heard; the map screen shows
  the baked picture (`MapImage`).
- **Shaders** (`ShaderWarmup`): the specks behind the loading screen need the sun on their own layer, or
  their versions with sunshine and shadow are missing and compile on the title screen instead. At last one
  real picture is drawn behind the loading screen.

## Measuring

```bash
scripts/bench.py cpu                    # script time per tick and frame, natively, all spots
scripts/bench.py profile park city      # the GDScript functions behind it
scripts/bench.py web park,city          # the page in headless Chromium: how long a frame keeps it busy
scripts/bench.py web parts:park         # a frame taken apart: without scripts, HUD, shadows, people, plants, world
scripts/bench.py gl park                # a whole native frame with its draw calls and triangles
scripts/bench.py cpu --path <checkout>  # another version, e.g. a git worktree
```

- `tests/bench.gd` runs in the game (dev option `bench=`), `tests/web/bench.cjs` drives the page. Draw calls
  do nothing there, or the software renderer would hide everything else.
- Nothing else may run meanwhile: a gallery left open doubles the times and takes 2.5 GB.
- Loading times: `BANKFREI READY`, `BANKFREI CITY` … in the console.
- The looks: `scripts/gallery.py` takes the same view from two checkouts, on all three levels, by night and in
  winter, too. "Niedrig" lost the bark of its trees and every branch its snow, and only a picture of just that
  told.
- Changed how something is built? Compare the worlds, not only pictures: the map's grids, trees and
  triangles before and after are the same or they are not.

## For new code

- Nothing per frame that could run ten times a second, nothing for everybody that could be asked of those
  near by (`World.actors_near`, `City.cars_near`). Count in seconds, not in frames: tests run with long
  frames.
- Scenery goes through `add()`; look at `scripts/web_test.sh perf` afterwards.
- A new shader: `scripts/bench.py web` shows its draw calls, not its price on a phone. Few varyings, no
  second gamma curve, light through `LIGHT_UP`.
- New sounds, pictures or meshes that only some players see: make them when they are needed.
