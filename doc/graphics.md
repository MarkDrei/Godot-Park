# Graphics

How the picture is made since the graphics overhaul of December 2026, what each part costs, and
how to look at it. Renderer: Godot's Compatibility (OpenGL ES 3 / WebGL 2) on every platform.

## The idea

- **One light for everything.** Every lit shader ends with `LIGHT_UP(…)` from
  `src/shaders/light.gdshaderinc`: light from the sky above and thrown back by the ground below, the
  sun with shadows, drifting cloud shadows, the lamps at night, haze in the colour of the
  horizon, one tone curve. Colours look the way they are written in the code.
- **The shaders know the land.** `LandMaps` draws the grid of `ParkMap` into textures (heights, how
  high grass grows, crowns and corners, lamp light). Grass stands on the ground, water knows its
  depth, leaves lie under the trees they fell from, without a node or a draw call per thing.
- **The year is a palette.** `SeasonPalette` holds the course of every kind of plant through the
  year: two leaf colours, the share of leaves on the plant, the share in blossom. Trees read it a
  little earlier or later each, so a wood turns bit by bit. New season looks = new keys there.
- **Few draw calls.** One surface per plant, movement in the vertex shader, and everything that stands
  still melted into large meshes ([performance.md](performance.md)).

## Why not the engine's own lighting

The Compatibility renderer lights a surface in sRGB: lit ground burns out, shadows drown. And it
expects **sRGB in ALBEDO**, while MeshKit writes linear vertex colours; until this overhaul every colour
was darkened twice. So `fragment()` works out all light itself: `lit_base` (sky, ground, lamps, glow) and
`lit_main`, what the main light adds where it is not shaded. The one thing it cannot know is the
shadow: `light()` puts the two together and hands over the finished colour. Consequences:

- `render_mode ambient_light_disabled, fog_disabled` in every lit shader; `ALBEDO` and `EMISSION` stay 0.
- The colour leaves as `SPECULAR_LIGHT`: the only output of a lit shader that costs one gamma curve and
  not three (doc/performance.md). Lamps add up in `DIFFUSE_LIGHT` meanwhile, an `ALBEDO` of 0 keeps
  that out of the picture.
- There is always exactly one directional light, the sun or the moon, and its values are the global
  `main_dir` and `main_light` (`EnvironmentController`).
- An unshaded shader hands its colour over as `FOG = vec4(colour, 1.0)`, linear (`plant_far`, `sky`).
- All colours inside the shaders are linear; `tone(c)` at the very end.
- Vertex and fragment share at most 15 varyings on phones: ground and plant shaders are near it.

## Files

| File | What |
|---|---|
| `src/shaders/air.gdshaderinc` | global light values, tone curve, haze, `sky_env` (mirror image of sky and land) |
| `src/shaders/light.gdshaderinc` | `LIGHT_UP`, `light()`, cloud shadows, `lamp_light` |
| `src/shaders/land.gdshaderinc` | land maps, `season_colour`, `grass_mix` |
| `src/shaders/common.gdshaderinc` | noise, snow, wetness; `relief`, `fallen`, `rock`, `field` for their users |
| `plant_near`, `plant_far`, `plant` `.gdshader` | trees round the camera, further trees (lit per corner), all other plants; `plant_body` and `plant_kinds` `.gdshaderinc` are what they share |
| `chips`, `puff`, `ripple`, `trail` `.gdshader` | what flies, spreads and leaves a track in the minigames (`GameFx`, doc/minigames.md) |
| `haunted.gdshader` | inside the ghost train: up to twelve lamps and a fright's flash, no sun, no sky |
| `crowd`, `crystal`, `crt` `.gdshader` | the spectators in the castle's stands, Morwen's ball, the tube of an arcade machine |
| `src/world/environment_controller.gd` | sun path by season, table `LIGHT` by the sun's height, weather, all global values |
| `src/world/season_palette.gd` | colours of the year per kind of plant |
| `src/world/land_maps.gd` | the maps; `mow()` keeps grass short round small things, `add_crown()` |
| `src/models/plant_kit.gd`, `nature_models.gd` | trees, bushes, hedges from tubes and leaf cards |
| `src/actors/body_kit.gd`, `human_body.gd` | people as one smooth skinned mesh; body, clothes, faces, hair, hats |
| `src/actors/human_rig.gd` | their bones and poses, arms that reach (`_reach`), how things are held (`GRIP`) |
| `src/world/tree_field.gd` | three levels of detail for trees, melted together, shadow shapes |
| `src/world/static_batch.gd` | everything that stands still in few large meshes (doc/performance.md) |
| `src/world/grass_field.gd` | blades and wild flowers round the camera |
| `src/world/drift.gd` | rain, snow, leaves, petals, pollen, fireflies, butterflies, birds |
| `src/world/seasonal_decor.gd`, `sky_life.gd` | Easter tree … lit firs; balloons, kites |
| `src/world/lamp_halos.gd`, `blob_shadows.gd` | shine round lamps; discs instead of shadows (low) |
| `src/game/graphics_quality.gd` | levels, automatic choice |
| `src/game/shader_warmup.gd` | compiles shaders behind the loading screen |
| `tools/textures/make_textures.py` | draws all textures (`uv run …`), nothing is downloaded |

## Textures

`tools/textures/make_textures.py` draws them and writes their import settings: mipmaps on (without
them the distance flickers and a phone's GPU reads far too much memory), no alpha border fix and no
VRAM compression, because the channels hold different data. `plant.gdshader` reads one mipmap
sharper (bias -1) and adds a little alpha in the smaller ones, or crowns would thin out far away.
A new texture: draw it, `scripts/godot.sh --headless --path . --import`, run the script again (it
patches the `.import` file Godot wrote), add a global uniform in `project.godot`.

## Surfaces for models (`MeshKit.use`)

`solid` props · `plant` (PlantKit only) · `wildflower` flower cards · `roof` tiles on any slanted face ·
`window` via `kit.pane()` a room behind the glass · `facade` a wall full of windows · `rock` (alpha
< 1 gets grass on ledges, 0 is a wooded slope seen from afar) · `flame` via `kit.flame()` · `glow` lamp
glass · `ground` (alpha 1: lawn in the season's colour, 0: bare) · `snow`, `nosnow` · `unshaded` marks
that keep their colour day and night · the path patterns and fair finishes as before (`asphalt`
knows the town's streets: tyres clear two tracks per lane in the snow). A leafy ball for tubs and
trellises: `NatureModels.leaf_ball`; stems and long leaves: `PlantKit.blade`.

## People

A person is one mesh with one material (one draw call, 4 000 vertices on average; the boxes and balls
before had 9 400). `BodyKit` builds tubes of rings round the bones whose vertices hang on up to four
bones, so elbows, knees and skirts bend without gaps; `HumanBody` holds the shapes as tables for
somebody of 1.75 m (`TRUNK`, `ARM`, `LEG`, `HEAD`) and dresses them: clothes lie a few millimetres over
the body and end in a hem, pockets, lapels and aprons are cushions on the trunk (`_panel`), hair and
hats are shells over the head down to an edge (`_cap`, `_edge(front, side, back)`). `COLOR.a` tells the
shader the material: cloth with folds, skin, hair with strands and sheen, what gleams.

Poses: `HumanRig._reach(side, at, elbow)` bends an arm so that the fist is at a place given on the
standing body (`_on_body(x, y, z)`), for everything that has a place: a cup at the mouth, a phone at the
ear, hands on the lap, on a steering wheel or on oars (`Car.hand_places`). `GRIP` says what stays
upright in the fist (umbrellas, ice cream, balloons) and what both hands hold before the chest. A new
look (a hat, a top): a case in `HumanBody`, its name in `tests/unit/test_people.gd`.

## Quality levels

| | low | medium | high |
|---|---|---|---|
| for | slow phones | phones | PCs |
| lines of the 3D picture | 576 | 800 | 1440 |
| sun | one pass, disc shadows (`BlobShadows`) | shadows to 45 m | shadows to 80 m, 4096, softer |
| trees in full detail | none (within 26 m bark, wind and lamplight on their light shape) | 34 m | 60 m |
| grass | coarse tufts | fine to 10 m, flowers | denser, further |
| water | sky and tree line mirrored | same | mirrors what stands there |
| relief, ripples, caustics | – | yes | yes |
| glow, contact shadows, MSAA | – | – (PC: MSAA 2x) | yes, 4x |

**Auto** (`GraphicsQuality`) starts with medium on phones and high on PCs, watches the frame rate on
the title screen and while playing (windows of 4 s), and goes down when it falls below 27 (phone: one
that saves battery draws 30) or 43 (PC) frames per second: first the picture gets coarser (85 %,
70 %), then the level. With three good windows in a row it goes up again, but not back to what was
too much; every start tries one step more. When a whole level less is hardly faster (frames capped by
the browser, a busy processor), it goes back to where it was and leaves the picture alone. The
result is kept in the settings (`auto_rank`, `auto_ceiling`); choosing "Auto" again starts over.

**Loading**: the world is not drawn behind the loading screen (`UI.show_loading` sets `disable_3d`), and
the warm-up shows the camera only its specks. New shader = new surface name in
`ShaderWarmup.PARK` or `AREAS` (one per shader is enough).

Software rendering, 1280 × 720, milliseconds per frame before → after: low 139 → 150 (path),
143 → 160 (pond), 110 → 105 (meadow); draw calls 549 → 332, 705 → 416, 474 → 273.

## Looking at it

`scripts/gallery.py` keeps the game open on a virtual display and takes pictures on request, a
few seconds each; shaders are read again from disk every time (doc/testing-notes.md).

```bash
scripts/gallery.py start
scripts/gallery.py seasons pond                       # four seasons on one sheet
scripts/gallery.py take path@winter@t16 jens@qlow     # season, hour, quality level
scripts/gallery.py profile forest                     # what costs draw calls there
scripts/gallery.py film boule                         # a minigame, played by a bot (doc/minigames.md)
```

The browser stays the reference for WebGL: `scripts/web_test.sh title pond winter`.
