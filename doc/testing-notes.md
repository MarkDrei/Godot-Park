# Testing and debugging notes

Practical lessons from working on this project. Each one cost time once; read this before
debugging, and add to it when you learn something new (see `CLAUDE.md`).

## Quick reference

| Goal | Command | Duration |
|---|---|---|
| Unit tests only | `scripts/test.sh unit` | ~1 min |
| Scenario tests (play with real input) | `scripts/scenario.sh [file[:test]] …` (catalogue: `doc/test-scenarios.md`) | ~5 min all, 10–80 s per file |
| Scenario files that cover your changes (since `origin/main`, incl. uncommitted) | `scripts/scenario.sh --changed` (`LIST=1` only prints them; map: `tests/scenario_map.txt`) | 0–5 min |
| Unit + scenarios | `scripts/test.sh scenarios` | ~7 min |
| Everything (unit, scenarios, half-day simulation next to them) | `scripts/test.sh` | ~7 min, run in the background |
| GDScript errors in the whole project | `scripts/check.sh` | ~1 min |
| Parse a single script | `scripts/godot.sh --headless --path . --check-only -s src/x.gd` (only scripts without autoloads: anything using `GameState`, `Clock` … fails with "Identifier not found"; use `scripts/check.sh`) | seconds |
| Native run with dev options | `scripts/godot.sh --headless --path . --quit-after 1500 -- --control=jens --minigame=boule` | ~1 min |
| Browser screenshots (no input) | `scripts/web_test.sh <preset> …` (presets in `tests/web/shots.cjs`) | ~3 min incl. export |
| Minigames as on a phone (WebGL, 844 × 390, touch) | `scripts/web_test.sh phone_tug phone_cans …` (`phone_*` presets) | ~2 min each |
| Native screenshots in seconds (seasons, hours, quality levels, areas; changed shaders without a restart) | `scripts/gallery.py start`, then `take <view>…`, `seasons <view>`, `sheet <name> <view>…`, `profile <view>`, `run <script.gd>` (views: `tests/gallery_views.json`, doc/graphics.md) | ~10 s start, 4–6 s per picture |
| A film of a minigame, played by a bot (`tests/game_players.gd`), as one sheet of pictures in phone format | `scripts/gallery.py start`, then `film <id> --every 0.5 --from 1 --count 12` (`--idle`: nobody plays, `--full`: every picture on its own, `burg_rings@winter@t21`) → `build/gallery/film_<id>.png` | 5–60 s |
| UI layout checks (desktop, phone, tablet; keyboard and touch) | `scripts/scenario.sh layout` | ~35 s |
| Phone screenshots of a scenario file | `scripts/web_test.sh scenario:layout` → `build/screenshots/layout/` | ~20 min, background |
| Re-bake the map image (Oststadt/Westpark before loading, "Gesamtkarte") | `scripts/bake_map.sh` (`--changed`: only if a map input changed; release.sh does that) | ~20 s |
| Release | `scripts/release.sh "msg"` (unit tests + `scenario.sh --changed`; `FULL=1` for everything) | 1–6 min + the deploy (1–10 min) |
| Draw-call budgets at fixed spots (browser) | `scripts/web_test.sh perf` (`budget` of the `perf_*` presets in `tests/web/shots.cjs`) | ~15 min incl. export, background |
| What a frame costs (script time, functions, the browser's page), at fixed spots | `scripts/bench.py cpu`, `profile <spot>`, `web <spots>`, `web parts:<spot>`, `gl <spot>` (doc/performance.md); nothing else may run meanwhile | 1–4 min |
| Does the same seed play the same? (determinism) | `SCENARIO_STATE=1 VERBOSE=1 JOBS=1 scripts/scenario.sh > a.txt`, the same with `JOBS=3 > b.txt`, then `diff <(grep ^SCENARIO_STATE a.txt \| sort) <(grep ^SCENARIO_STATE b.txt \| sort)`; `SCENARIO_STATE=full` prints every actor's place | ~25 min |
| Voice clips: what is missing, make them, a test clip (ElevenLabs) | `scripts/voices.py check`, `generate [speaker]`, `say <speaker> "Text"` (skill `elevenlabs-voices`) | seconds per line |
| Frame rate, frame/script time, draw calls on a device | Einstellungen → "Leistung anzeigen" (overlay bottom left) | – |

Look at screenshots in `build/screenshots/*.png` with the Read tool. That is the only way to check
visuals, layout and placement.

## Graphics (doc/graphics.md)

- The gallery is the way to work on looks: modifiers after the view, e.g.
  `take pond@autumn@p0.6@t17 jens@winter@qlow`; every request reads the shaders again, a change in
  GDScript needs `start` again. `run file.gd` calls `func run(game)` of a script in the open game (timings,
  counts, hiding parts). It uses Mesa's software OpenGL ES 3 from `~/.local/opt/godot-park/xgl` (packages
  unpacked without root on first use). Stop it (`gallery.py stop`) when you are done: with all areas it takes
  2.5 GB. One forgotten for an hour beside a build brought the machine to its knees and doubled every
  measured time.
- Xvfb needs `/usr/bin/xkbcomp`, a fixed path: `gallery.py` blanks that path in its own copy of the
  binary so that it is found through `PATH`. "Failed to activate virtual core keyboard" means it did not.
- Software rendering says little about a GPU: MSAA and SSAO are dear there, overdraw is cheap. Compare
  numbers only with each other (`profile`, `frame=… ms`), draw calls and primitives count for both.
- The Compatibility renderer reads `ALBEDO` and `EMISSION` as **sRGB**. MeshKit's vertex colours are linear:
  used directly they come out twice as dark and too colourful, and nobody notices until something
  is compared. New lit shaders end with `LIGHT_UP` (light.gdshaderinc), which handles it.
- Shader language: a varying can't be assigned in a function other than `vertex`/`fragment` (hence the
  macros `LIGHT_UP`, `FALLEN_VERTEX`), nor in `light()`; `global uniform sampler2D` works in Compatibility
  and can be set at run time; `CAMERA_DIRECTION_WORLD` points **backwards** (to the viewer).
- `if (noise < amount)` patterns (fallen leaves) show specks at amount 0 once the edge is softened with
  `smoothstep(amount - e, amount + e, …)`: guard with `step(0.01, amount)`.
- Flat shadows on leaf cards show stripes (shadow acne) whatever the bias: in the shadow pass
  (`IN_SHADOW_PASS`) the plant shader moves leaves 30 cm away from the sun instead.
- A MultiMesh of a whole tile (130 m) is drawn whole into every shadow split: far trees casting shadows
  tripled the Nordwald. Only near trees cast them (`TreeField._cast_shadows`).
- Holes in the ground show the sky's colour and pass for water or haze: the castle's and the bay's
  backdrops ended two metres before the neighbours' ground (`int(size / STEP)` cuts the rest off: `ceili`
  and `.min(hi)`), the sea had a strip missing. `scripts/gallery.py run tools/find_holes.gd` looks down
  on every area with a pink sky and counts what is pink.
- A texture's `.import` file is written with mipmaps off, and nothing says so: the distance flickers.
  `tools/textures/make_textures.py` patches it, `tests/unit/test_graphics.gd` checks it.
- Loading took twice as long in the browser because the whole world was drawn behind the loading screen
  for every step and every warm-up frame (`viewport.disable_3d`, `camera.cull_mask`): compare `BANKFREI READY`,
  `BANKFREI CITY` with the live site (`node tests/web/shots.cjs … https://godot-park.ironstrike.de <dir> city_street`).
- Headless runs keep no MultiMesh transforms (`get_instance_transform` returns the identity) and compile
  no shaders: tests look at the lists and flags, pictures at the rest.
- `web_test.sh` waits for the game's `BANKFREI READY` (and `BANKFREI CITY` …) lines now; a preset's `wait`
  only adds time to settle.

## Minigames: films, bots, helpers (doc/minigames.md)

- **Look at a film after the last change**, not only after the first: a later change of a shared part (the hand,
  the net, the panel) broke pictures that had been fine. Look at the end and at a bad round, too.
- The first pictures of a film may show "Bank frei! Auf zur Kirmes …": that is the area loading; start with a
  later `--from`. Areas loaded by an earlier film stay: a view of the coast's east then shows the castle's rock.
  `gallery.py stop` and `start` before judging a landscape.
- A new `class_name` (or a parse error in a file everything uses, like `ItemIcons`) shows as dozens of "Failed to compile
  depended scripts": look for the first other error. `scripts/check.sh` before starting the gallery.
- A variable named like one in an outer block (`for s in …` where the function has a `var s`) is a parse error in GDScript,
  reported only as "could not resolve class".
- `pingpong()`, `move_toward()`, `wrap()` … are builtins: a static method of the same name in a base class is silently
  not called (`Minigame.there_and_back`).
- Ternaries and `Callable.call()` have no type: `var x: float = a.call()`.
- Rigid bodies (Dosenwerfen): `continuous_cd` swallowed the momentum of small fast balls; mass and friction decide more
  than the shape. With the tests' big time steps they fall differently: such games set `Engine.time_scale = 1.0` while
  precision counts and put it back.
- Shaders in the Compatibility renderer never convert `source_color` uniforms: `to_linear(colour.rgb)`.
- MultiMesh with custom data needs `use_colors = true` and white colours, or it is black.
- `CPUParticles3D` and ripples are not made in headless runs (`GameFx.burst`, `ripple` return at once), so a test
  cannot count them.
- An error that repeats every frame without a script line (`Condition "!v.is_finite()"`): some transform is NaN. Print
  every node whose `transform.is_finite()` is false. It was the pedal boat's paddle wheel, `speed / top` with a top
  speed of 0 during the countdown.
- The camera's `near` plane cuts open what is closer than 5 cm; single-sided quads vanish from behind: a hull or a stall
  one looks into needs its inside.
- A game started on the full hour between 11:00 and 18:00 found its host on horseback: the knights' show. Hosts who
  ride are "not there" (`Burg.in_show`); a test or film that needs them ends the show first (`end_show`).
- "Every game" means every key of `Gameplay.minigames`: the drive-in cinema lives in `src/game/` and was nearly forgotten.
- Never touch a log a background job still writes to (`sed -i` replaces the file): the rest of its output is lost and
  the run looks shorter than it was.
- `Sound.play` with a place detunes by ±6 %, without a place it cuts off the sound before it: music needs `Sound.note`.
- The film of a walking game (`free_roam`) starts where the player happens to stand: `game_film.gd` puts them at the
  game's own place (bottles: beside the kiosk). An idle film of such a game shows nothing worth knowing: let a bot walk.
- A ring or a hole "on the ground" in a sandbox, on a stage or a pier lies under the boards: `ground()` knows only the
  terrain. Add the height of what was built on it (sandbox: 0.12 m).
- `hud.bubble`, `pop` and hints are drawn in canvas pixels: 720 high on every screen, 390 on a phone.
- A minigame in the open world (`free_roam`) keeps the panels of the world; `slim` hides them (the test: `UI.hud.left_panel`
  is back afterwards).

## Memory (the VPS has ~8 GB, shared with everything else)

- Two sessions crashed because one Godot run took all memory. Start Godot only through
  `scripts/godot.sh`: it runs Godot in a systemd scope with `MemoryMax` (default 3G, `GODOT_MEM`)
  and no swap, so only Godot gets killed (exit code 137). `scenario.sh` uses 1G per process and
  runs 3 files at once; keep all Godot/browser processes together under ~3-4 GB.
- A normal game run needs ~220 MB. `scenario.sh` prints the peak per file and "killed, over the
  memory limit" with the last started test.
- The limit only kills on real heap growth. Under memory pressure from file-backed pages (the
  binary) Godot gets slow instead; a run that times out (124) with a tiny limit is that case.
- Memory exploding within seconds usually means an endless loop that allocates. Example: a
  `while child_count > 5: get_child(0).queue_free()` loop never ends, because `queue_free`
  removes the node only at the end of the frame (`remove_child` first).

## Finding errors

- `check.sh` often shows only the end of a chain of errors ("Could not resolve class BouleGame,
  because of a parser error"), not the cause. To get the real line, parse that script on its own
  with `--check-only -s`. Errors like "Identifier not found: GameState/UI" are expected there,
  because autoloads are missing when a single script is checked.
- "Expected statement, found elif" means new code was inserted in the middle of an
  `if/elif` chain. Put shared per-frame code after the whole chain.
- For behaviour that depends on input or timing, add a temporary `print("DBG …")`, run natively
  with `--quit-after N` and dev options (or `VERBOSE=1 scripts/scenario.sh file:test`), then grep
  the output for `DBG`. Remove the prints afterwards (`grep -c DBG` should print 0).
- Godot buffers stdout into pipes: when a run is killed (timeout, memory), the last lines are
  lost. Capture with a pseudo terminal: `script -qfc "scripts/godot.sh …" out.log`. The scenario
  runner prints `  > file::test` before each test, so the log shows where it stopped.
- Shaders compile in headless runs too: a broken shader prints `SHADER ERROR` with the line,
  and `scenario.sh` fails on it (it did not before, a car shader with `return` in `fragment()`
  slipped through a green run). `return` is not allowed in `fragment()`: set variables instead.
- "Expected expression for match pattern": a `match` as the last statement of an inline lambda
  that is an argument (`put(p, yaw, func(kit) -> void: match …`) with the closing `)` on the
  last arm. Move the body into a method and pass `method.bind(args)`.
- "Cannot infer the type of x" (parse error) on a value from an untyped Dictionary or a
  `Variant`: write the type, `var cam: CameraRig = d["camera"]`.
- `==` on two Dictionaries compares their contents, not whether they are the same object: an
  NPC carrying the same things as the player looked like the player's bag. Use `is_same(a, b)`.
- GDScript lambdas capture local variables by value: `n = 5` inside a lambda does not change the
  outer `n`. Return the value, or use an Array/Dictionary as a container.

## Test suite behaviour

- `test.sh` returns a non-zero exit code on failure. Piping it (`| tail`) hides that, so redirect
  to a log file and check `$?`, or grep for `TESTS FAILED`.
- Unit tests must use the game's constants (e.g. `Food.GOURMET`), not copies of lists. Copies
  break as soon as content is added.
- The simulation is reproducible now: `--fixed-fps` (fixed frame time) plus `--seed=N` gives the
  identical `TEST STATS` for the same code. Before, `stuck_total` varied between 7 and 33. A
  change in the numbers is caused by the code change, but one seed is one sample: compare a few
  seeds (`SEED=2 scripts/test.sh`) before judging a trend. Most stuck entries are swimming ducks
  and the jogger.
- `--fixed-fps 30` runs much faster than real time (a play-through went 528 s → 201 s). With
  `Engine.time_scale` above ~4 at 30 fps the physics needs more than 8 steps per frame and falls
  behind: use 60 fps for speed 6 (the simulation does).
- The simulation fails on `TEST INVARIANT` lines (money, needs range, NaN, outside the park,
  human in the water, seats). Add new rules in `DevOptions._invariants_loop`.
- The simulation runs with all four areas awake (`--areas=all --city=1 --fair=1 --burg=1`, since
  2026-10-21; before only the park and the Oststadt): the one place where everybody lives side
  by side as on a PC; the scenario tests run split. ~2:20 min, still shorter than the scenario
  files next to it. Its first run found Nordwald people wandering behind the Waldweg gate
  (`World.random_path_point` took any way north of the forest edge, the castle's too);
  `visitor_in_forest` now names what the person was doing.
- "N ObjectDB instances were leaked at exit" (`AudioStreamWAV`, `AudioStreamPlaybackWAV`) after
  the simulation: ambient loops still playing when the run quits; the count changes from run to
  run with the same code (0, 8, 15). Harmless, `test.sh` does not fail on it.
- `test.sh` imports once and passes `SKIP_IMPORT=1` to `scenario.sh` and `run_headless.sh`;
  run alone, they import themselves. The simulation runs next to the scenario files (four Godot
  processes, ~2 GB together).
- Gameplay code must not use the wall clock (`Time.get_ticks_msec`) or `create_timer` without
  `process_always = false` for anything the game decides: under `--fixed-fps` the wall clock
  depends on the machine's load, so a run behaved differently with three parallel jobs than
  alone (pedestrians dodging the taxi). Use `Clock.now()` (seconds of play) for cooldowns.
- The same seed plays the same (checked 2026-10-20: all 454 tests end with the same fingerprint
  with 1 and 3 jobs, `SCENARIO_STATE`). Before, `Navigator.busy()` timed the path searches of a
  tick (4 ms) and brains waited when it ran out: even two runs of one file alone ended with the
  Oststadt's people hundreds of metres apart, and tests like `traffic::test_allee_lanes` failed
  now and then. Scenario runs count searches instead (`Navigator.counted`, set by `scenario=`;
  `--fixed-fps` can't be read from the game: Godot keeps it out of `OS.get_cmdline_args()`).
  A test that fails now fails every time with that seed: debug it, don't rerun it. Making the
  runs deterministic showed one latent case: `playground::test_ride_the_seats` found both spring
  seats reserved by children walking there from outside `clear_around`'s radius; `clear_around`
  now frees the seats in its radius and takes a `hold` time. Later ones: `traffic_off` parked
  a car that held a crossing (`Traffic.release` was missing), so both Allee cars waited at
  green: the old flake of `traffic::test_allee_lanes`; Lena stood on top of a playground device
  when `quests::test_mime_quest` talked to her (no talk prompt there).
- Never `rng.randomize()` in game code: the taxi job drew its fares from a randomized RNG, so
  `mg_city::test_arrow_leads_to_the_target` got another fare in every run and failed now and then
  ("21 m left"). `Minigame.rng` is seeded from the global RNG at every start; other systems seed
  theirs with `randi()` (follows `seed=`).

- `CityRoute.route` starts at the car itself, so its first leg runs diagonally from the car's
  lane to the next crossing's centre. Anything drawn along the street (the ground arrow) must
  start from the street axis instead (`CityRoute.snap(p).pos`, `RouteArrow.axis`) and be moved
  into the lane, or it lies across the lanes.

## Scenario tests (`tests/scenario.gd`)

- `scenario.sh --changed` picks files by `tests/scenario_map.txt` (glob → files, `*` = all,
  `-` = none). A changed path without a line runs every file and is named in the output: add a
  line when you add a source file. Files the whole game goes through (actor, world, player
  controller, autoloads, park builders, `tests/scenario.gd`) run everything on purpose.

- A script error inside a test aborts the test function; the runner may still print
  "SCENARIO ok" for it, but `scenario.sh` greps "SCRIPT ERROR" and fails the file. Always read
  the error lines above a green test. A parse error in a scenario file is reported as "script does not load"; parse
  it with `--check-only -s` to see the line.
- Headless windows are 64×64 px. The runner sets `root.size` to 1280×720, otherwise touch taps
  and button positions are wrong.
- Real input works natively: `Input.parse_input_event` with `InputEventAction`, `InputEventKey`
  (set `keycode` for code that reads keys directly), `InputEventMouseButton`,
  `InputEventScreenTouch/Drag`. A touch on a button in a headless desktop run is consumed by the
  button; the phone bug where it also reached the 3D view did not reproduce here, so touch bugs
  still need a real device.
- Every test draws its own random numbers: `reset()` reseeds the global RNG, `Clock`, `World`,
  `City` and `Fair` from `seed=` and the test's name, so a test gets the same numbers alone and
  in its file. A test that still passes alone but fails in a file depends on leftover state
  (duck hats, Nessie, a minigame's delayed result, inventory, where NPCs and AI cars are). Make
  `reset()` clear it instead of reordering.
- `wait_until` checks once per frame, right when the frame starts; several physics steps run
  between two checks. Something that lives less than a frame (bread a duck eats at once) is
  never seen: count it through a signal (`world.food_eaten`).
- A lambda that captures a node and runs later (timer, tween) fails with "Lambda capture at index
  0 was freed" when the node is gone, before any `is_instance_valid` inside it runs. Capture a
  `weakref(node)` and check `get_ref()` (`ChopGame._split_fx`).
- `reset()` puts the Oststadt and the Westpark to sleep when the previous test did not ask for
  them (`city()`, `fair()`; `in_car`/`new_car` call `city()`). A test that reads `world.city` or
  `world.fair` must call `city()`/`fair()` first, or it sees a hidden, unprocessed area. Waking an
  area places all its people anew (`Game.place_by_schedule`), which is why town files keep it awake.
- A change to where people stand at the start (e.g. vendors at their stands) breaks tests that
  relied on the old random spots: "Aktion" sat the player on a bench next to Mia instead of
  talking, a vendor's advert sat under the craft screen, an AI scooter drove off before the bump.
  Put the people a test needs where it needs them (`hold_npc(id, at)`, `_mia_on_the_meadow`), and
  hold still what would move away (the other scooters: `fair.process_mode` off for the push).
- New simulation invariants find start artifacts first: right after the start every vendor was
  "away" because `place_by_schedule` put them on random paths. Trace one actor with a `DBG` line
  in `_invariants_loop` (distance, activity, `_lead_hours()`) before loosening the rule.
- `world.nav.find_path` into a built but sleeping area still finds a way (through the gate),
  into an area never built it finds none: check `Area.is_built()` and `is_open()` yourself before
  sending someone there. `ParkMap.city_open` is true for a town that was never built. In a test,
  `put_player` before `_split(true)`, or the area the player was left in by the previous test stays awake.
- Cast ids must be unique over all areas: the castle's "gertrud" and "sepp" shared their ids with
  Oma Gertrud and Säger Sepp, `world.find_actor` returned the park's one and the castle's post
  check saw her feeding ducks in the park. `grep -o '{"id": "[a-z_0-9]*"' src/core/cast.gd | sort | uniq -d`.
- `Game.place_by_schedule` putting someone out on the map must also set `inside = false`: a
  worker still "inside" from before was sent back to the area's gate by its brain and walked to
  the post from there (only in the whole file, alone the test passed).
- Things placed when an area is built must not ask `map.is_solid`: it says solid for an area
  that is asleep (split mode), and the placement would differ between runs. Check the cell's
  ground and `solid` flags instead (`HerbSpots._free`).
- A shop that also buys things shows "Handeln: …" instead of "Einkaufen: …" (`open_menu` takes
  both).
- Timing games: a key press through `press()` takes a few frames, the horse runs ~0.6 m meanwhile. Let the
  bot play (`play_game(m, timeout, until)`), or use `m.press_down()` / `m.let_up()` in the frame the
  condition holds. `m.pace` (< 1) slows a game down for tests that need a certain moment.
- The castle's joust show starts on the hour from 11 to 18, also right when the castle loads at
  the tests' start time 11:00, and blocks Tjost and Ringstechen for ~15 s: game tests set 14:30
  and end a running show (`world.burg.end_show()`).
- `web_test.sh scenario:<file>:<test>` takes one scenario per call; a second one in the same
  call fails with ERR_CONNECTION_REFUSED.
- `test_save::test_read_stats_are_written` finds stats by their literal names: a stat read as
  `GameState.stat("x")` must also be written with a literal (`set_stat_max("x", n)`), not through a
  helper taking the name as a variable. Read a dynamic name dynamically too (`"bq_" + id`).
- `test_items::test_every_item_has_an_icon`: a new item needs its drawing in `ItemIcons`.
- A point exactly on a border line belongs to the area south of it (z = −90: the Westpark) or
  east of it; `is_solid` there asks that area. Check a gate's opening from inside the area
  (z −91, x −131).
- `world.fair` is set only once the Westpark is complete (`FairArea._build` awaits between its build
  steps); code running in between sees `null` (FairStories crashed on half-built props).
- Helpers for common setups live in `tests/scenario.gd`: `hold_npc(id, at)` (brain paused for
  10 min), `open_menu`/`buy` (shops), `car_to` (car placed standing), `traffic_off(near)` (AI
  cars aside, back in `teardown`). Add new ones there, not as copies in the files.
- `RenderingServer.frame_post_draw` never fires headless; code that awaits it hangs (the photo
  minigame now uses a blank image when `DisplayServer.get_name() == "headless"`).
- NPC timing bugs (stands opening late) only show over game hours, and only in some RNG states:
  a test passed alone and failed inside its file. Trace one NPC with a `DBG` line every 10 game
  minutes (`brain.doing()`, distance, needs). People walk only ~66 m per game hour, so any walk
  across the park costs hours.
- `open_shop` sets the vendor's hunger to 30: after a long test a hungry vendor goes eating
  instead of to work.
- The world has no physics colliders (navigation is a grid in `ParkMap`); raycasts find nothing.
  Check blocking with `world.map.is_solid()`, visibility with browser screenshots.
- Expect tests to find real bugs: in their first week they found nine (list at the end of
  `doc/test-scenarios.md`).

- Where people spend their day (share at the post, walking, per activity): a throw-away scenario
  that samples every human once per game minute and prints one line per person, three seeds in
  parallel (`scripts/godot.sh --headless --path . --fixed-fps 60 -- --scenario=<probe> --seed=N
  --time=5`, `Engine.time_scale = 6`, ~2.5 min for 05:00–23:30). Pitfalls: `TEST_TIMEOUT` is 900
  game seconds = 15 game hours (1 game minute per second), raise it locally for a whole day; to
  start the day at home set `inside = true` before `Game.place_by_schedule`, otherwise a worker's
  lead is measured from the stale position (`_lead_hours`) and they start somewhere far away.
  First result (Oct 2026): 60 % of the time walking, hosts at their post 56 % of the working day.

## Layout checks and phone screenshots

- `shot(label, targets)` in a scenario runs `check_layout`: boxes on screen, no overlaps, targets
  (world positions) visible and not under UI. Natively it resizes the headless window to each of
  `Scenario.SCREENS`; the project stretches with `canvas_items` + `expand`, so every screen is
  720 canvas px high and only the width changes (phone 1558, tablet 1280×960).
  It also checks the speech bubbles of passers-by: a `shot()` in a busy place fails when
  someone happens to talk behind a HUD button ("speech of hannes … is hidden under
  'Wechseln'"). For a look at the scenery use a `web_test.sh` preset (`cam=`) instead.
  `shot()` also takes game time natively (it resizes the window to every screen): in a timing
  game take it with the game frozen (`m.set_process(false)`, shot, `set_process(true)`), or the
  ring you were about to hit is gone (`burg_games::test_ring_tilting`).
- In the browser run (`web_test.sh scenario:<file>`, WebTests export with `tests/` included) the
  game prints `SHOT <label>`, pauses, and waits until the page sets `window.__shot`. Software
  rendering gives ~1 test per minute; time runs at real speed there (toasts fade after 4 s).
- Godot imports every PNG inside the project folder, including screenshots in `build/` (14 MB in
  `.godot/imported`). The scripts keep `build/.gdignore`; recreate it if `build/` is deleted.
- Things placed with `position = …` after one frame (dialog, switch menu) stay where they are
  when the window size changes; `UI._on_resized` re-centres them.

- Driving with real input along a route (`mg_city::test_arrow_leads_to_the_target`): steer
  for `RouteArrow.info["aim"]` only. An extra "keep right" offset on an aim that starts at the
  car adds up every step and drifts the car onto the parking strip, where it sticks at a parked
  car. Move the AI traffic aside (`traffic_off()`), or a car in the way decides the test. Count
  its time in game seconds from the physics frames: a `drive(gas, 0.12)` step takes two frames
  (0.2 s), so adding 0.12 per step gave it ~250 s instead of the 150 s it claimed.

- A screenshot preset that shows only dark green circles (`pavilion`, looked like the title
  backdrop): the `cam=` point sits inside a tree crown, after the trees were planted anew. Find
  trees near the camera from a throw-away scenario (`world.trees`, `"pos"`, `"height"`) and move the
  camera to a spot with free view.

- Scenario screenshots in the park (`web_test.sh scenario:playground…`) can need more than
  Playwright's default 30 s per `page.screenshot` with software rendering ("Timeout 30000ms
  exceeded … fonts loaded"); `shots.cjs` allows 120 s for them and for the presets.

- A driving test that "passes" in one build and fails in the next without a driving change:
  look for an AI car standing in the lane (`world.city.cars` near the test car); park them with
  `traffic_off(near)` (`city_people::test_petra_sees_a_red_light`). With 22 AI cars in the bigger
  town a queue at a red light caught `driving::test_glancing_the_curb_slides_along` (0 m slid).
- A scenario run that ends with "last test started" and only a GDScript backtrace (no failed
  check, no message) is a crash: usually a freed object used in a `wait_until` lambda. Removing
  AI cars "near" a spot with `world.city.remove_car` also removed the test's own car spawned a
  moment before (`traffic::test_allee_lanes`); park traffic with `traffic_off(near)` before
  spawning instead.
- Placing things at a block's edge (bus stops, benches) must keep clear of house doors: the
  houses change whenever the blocks change (each block has its own seed since the bigger town),
  and a bus shelter in front of a door failed `city::test_parks_gardens_and_street_furniture`
  and kept Opa Egon from his door.

- A layout test that passes alone but fails in the whole file: the file runs on one seeded
  simulation, so any change in AI timing moves who stands where and who speaks. Read the failure
  as a real (latent) layout case, not as flakiness: e.g. the bench prompt with a talk prompt was
  too wide on touch (now two lines), speech bubbles behind a full-screen screen are not checked.
  A car that won't move in such a test has somebody in front (it brakes for people): clear the
  stretch first (`driving.gd` `_clear_ahead`: `clear_around` + `traffic_off`; the same in
  `traffic::test_traffic_stops_for_the_player_on_foot`, which failed only with three parallel jobs
  after NPCs walked other ways; it now keeps the lane clear during the whole wait).

## Browser (web) tests

- Browser runs are for screenshots only; `shots.cjs` sends no clicks or keys any more. Test
  behaviour with scenario tests.
- Load time in headless Chromium varies by several seconds, so presets that depend on timing
  (e.g. "screenshot during the throw") are flaky. Prefer static presets (`freeze=1`, `cam=…`) or
  states that last.
- Simulated input does not reliably reach the game in headless Chromium: Playwright clicks and key
  presses, and even `Input.parse_input_event` via the `press=` dev option, did not trigger a boule
  throw there, although the same `press=` works natively. Verify input-driven logic natively.
- The bundled UI font lacks symbols such as ▼ ▲ (they render as boxes). Draw shapes with
  `draw_colored_polygon` instead of using special characters.

## Dev options that help testing

All options are in `src/game/dev_options.gd`. They work as URL query or CLI args after `--`.

- `lineup=a,b,c` lines people up for close-ups; `lineup_zoom=N` brings the camera N times
  closer, `lineup_y=h` puts it at eye level h (presets `people_faces`, `people_kemal`).
- `ui=map` / `ui=map_whole` opens the map / the "Gesamtkarte" (presets `map`, `map_whole`).
  `bake_map=res://assets/map/world.png` builds every area, saves the whole map image and quits
  (`scripts/bake_map.sh`). `areas::test_baked_map_is_up_to_date` failing means the town's or the
  Westpark's drawing changed: re-bake (a new input file belongs into `INPUTS` in the script).
- `items=log:5,apple:2` puts items into the bag, `ui=bag` / `ui=chest` / `ui=workbench` /
  `ui=campfire` opens that screen
  (screenshot presets `bag`, `bag_touch`, `hud_items`).
- `burg=1`: loads the Ritterburg at the start (`at=` in it does it too); scenario tests call `await burg()`.
  Presets `burg_*`, `people_burg1..4`, `map_burg`.
- `city=1`: loads the Oststadt at the start (`at=` east of the park and `drive=` do it too);
  `drive=<kind>` puts the player into a car (`small`, `taxi`, `tow` …, `CarSpecs.KINDS`). In
  the browser the town takes several seconds to build: city presets wait ~20 s, or the
  screenshot shows the loading screen. Scenario tests call `await city()` / `in_car()`.
- `fair=1`: loads the Westpark with the Kirmes at the start (`at=` west of the park does it too).
  Scenario tests call `await fair()`. Presets `fair_*` and `map_fair` (they wait ~16 s for it).
- `areas=split|all`: setting "Bereiche" (only the player's area awake, or everything built).
  Scenario runs default to `split`, as on the phone (since 2026-10-20; before, everything ran
  with all areas awake and the phone's mode had only the gate tests). Every test starts in the
  park; `city()`, `fair()`, `burg()` enter their area (the player stands behind its gate, the
  park sleeps), `next_to(id)` and `open_shop(id)` enter the person's or the shop's area first,
  as through a gate (the NPC stays where the test put it). A test about "Alles" calls
  `await all_areas()`; a file about the gates sets `start_areas = "all"` in `_init`
  (`areas.gd`, `burg.gd`), its split tests `_split(true)`. Waking an area places its people
  anew: wait for them to pick activities (`performance::test_rain_reaction_spread`), and park
  traffic near a test's lane (`traffic_off`), a woken town puts cars anywhere. In split mode
  `put_player` into the other area swaps the areas (loading screen, no gate question).
  The full run got ~10 % faster (355 → 318 s): a town test no longer simulates the park.
  Presets `split_town_west`, `all_town_west`, `split_gate`.
- `at=x,z`: puts the controlled character there, e.g. `at=-30,-150` (Nordwald); with
  `ui=map` the map opens on the Nordwald view. Presets `forest_*` in `tests/web/shots.cjs`.
- `cam=x,y,z,tx,ty,tz` + `freeze=1`: fixed camera, e.g. to check placement of new props.
- `quality=low|medium|high`: a fixed graphics level (default "auto", which never changes by itself in
  headless and gallery runs).
- The automatic quality level stays as it started in runs with `cam=`, `freeze=1`, `autotest=1` or a scenario;
  the browser presets use `quality=medium` (what phones get) unless they name another.
- `gallery=<request file>`: what `scripts/gallery.py` starts (tests/gallery.gd).
- `control=<id>`, `minigame=<id>`: start directly in a minigame.
- `sit=1`: tired player on the nearest bench (fatigue recovery, HUD trend arrows).
- `press=<action>@<s>[@<repeat s>]`: simulated input (native runs).
- `touch=1`: phone layout (joystick, round buttons) in the desktop browser.
- `stats=1 speed=6`: simulation statistics and invariants, used by `test.sh`.
- `seed=N`: fixed random seed (global RNG, clock weather, world); same seed = same simulation.
- `save=<name>`: own save file `user://save_<name>.json`, deleted at start. Parallel test runs
  must not share `user://save.json` (scenario runs use `save=scenario_<file>` automatically).
- `scenario=<file>[:<test>]`: runs `tests/scenarios/<file>.gd` (what `scenario.sh` does).

## Game-specific pitfalls

- Achievements unlocked during a minigame wait until it ends (`UI._achievement_queue`): one then
  pops up after the game, also in the next test's screenshot unless `reset()` clears it (it
  does). A popup shown when a game starts is shown again after it.
- The UI font lacks arrow symbols (◀ ▶ ▲ ▼ render as boxes, also in labels): use words or
  draw the arrow (`CoastBoatRace.TargetArrow`). Only a phone screenshot shows it.
- Gates: after crossing, a gate asks again only once the player was more than 5 m away from it
  (`AreaGates._asked`). A test that crosses and walks straight back gets no question: walk a few
  steps away first. Putting the player within 10 m of a gate with "Bereiche: Alles" starts
  loading the area beyond (`AreaGates.approaching`); a `set_split` while it loads is ignored
  (`enter_area` returns while `loading()`), so start split tests farther away.
- `GeometryInstance3D.visibility_range_end` counts from the node's origin: a backdrop mesh built
  in world coordinates under a node at (0,0,0) is "near" from everywhere within range of the
  park's middle. Build such meshes round their own middle and put the node there
  (`CoastBackdrop`).
- The grid has 540 rows since the Möwenbucht (`ParkMap.COAST_Z0` = 360): loops that meant "the
  bottom of the world" with `ParkMap.H` mean `COAST_Z0` for the park, the Westpark and the town;
  the baked map image changed size with it (`scripts/bake_map.sh`).

- GDScript: `(dict[key] as PackedInt32Array).append(i)` appends to a *copy* (packed arrays
  are values); nothing is stored. Use an `Array` in the dictionary or write the array back.
- A mesh whose TANGENT equals its NORMAL comes out with broken normals (Godot packs both into
  one octahedral attribute); don't abuse TANGENT for a second normal.
- Driving tests near a curb: the parking strips (2.5 m along each curb) hold seeded parked cars
  and street trees (car obstacles). A car spawned there overlaps one and cannot move at all
  (`pose_blocked` is not "" at the start): check the start pose, or move parked cars away.
- Turning a car about its centre swings the tail into the curb; corrections turn it about the
  rear axle (`Car._about_rear_axle`). When the nose touches something, turning pushes the front
  corner forward by width/2 × angle: back off at least that much.
- "Aktion" (`press("interact")`) prefers things: next to an NPC who stands at a stand or a
  minigame spot (Jacques at boule, Thrain at the switch tower) it uses the thing, not the NPC.
  Talk with `press("talk")`; `talk_prompt()` shows whom "Ansprechen" would address.
- Surface patterns (`surface.gdshader`) look fine up close but vanish a few metres away: the
  `detail(p, size)` fade is too strict for that pattern (gravel needed 0.14, not 0.05). Judge at
  playing distance with `web_test.sh path_gravel path_trail bridge_wood`, not from a close-up.
- `web_test.sh` presets with `fair=1` need `wait: 22000` when the camera is close: at 16 s the
  "Auf zur Kirmes …" loading overlay can still be in the shot. A batch of ~10 presets takes over
  10 minutes: run it in the background.
- Every MeshKit surface is a draw call per instance: nine finishes on a booth cost +80 draw calls
  on the booth street (`perf_fair_all` prints them; compare with a `git worktree` of HEAD). Put
  variants of one finish on one surface with a vertex-alpha flag (`MeshKit.use(surface, alpha)`),
  and give parts that exist many times (gondolas, seats, horses, cars) a single surface.
- `InstanceBatcher` costs a draw call per mesh, per surface and per 65 m chunk: 15 tree and prop
  kinds in the town's yards cost +60 draw calls although each is one MultiMesh. Merge scenery
  that never moves into one mesh per area (`MeshKit.add_mesh`, `CityDecor`): then variety is
  free and only the materials count (all plants, bark and leaves, are one surface: `plant`). Measure with `perf_city`/`perf_city_south`
  against a `git worktree` of HEAD (Oststadt looks: 284/200 before, 284/181 after, with a car as one draw call).
- Fair finishes (`fair.gdshader`): the sky reflection is emission, so a dark lacquer still shows a
  sheen in the shade; judge colours by day and at night (`fair_stalls`, `fair_stalls_night`).
- `ShaderMaterial.get_shader_parameter()` returns `null` for a uniform that was never set, not
  its default from the shader; compare with `in [null, 0]` in tests.
- `MeshKit.tri_uv`/`quad_uv` and plain `tri` must not share a surface: SurfaceTool fixes the
  vertex format at the first vertex, so switch surfaces with `kit.use()` (curbs vs. path strips).
- The grid is 1040 × 360 (Westpark, park and Nordwald, the Oststadt twice as wide since the
  Kastanienallee), with `ORIGIN` at x = −390: park cells start at column `ParkMap.PARK_X0`
  (260), the town at `CITY_X0` (520). Never loop from column 0 for the park.
  `in_world` covers park, Nordwald, town and Westpark; the 1.2 m strip along the fence between
  park and Westpark is outside both, so walking checks use `ParkMap.in_bounds` (that strip is
  walkable, the fence is an obstacle row with the Westtor gap).
- `walk_to` plans its path once: towards an area that is not built yet (Westpark, Oststadt) the
  path ends at the fence and the walker stops there. Walk up to the gate, wait for
  `world.fair` / `world.city`, then walk on.
- Load time grows with the grid: a per-cell GDScript loop over all plazas/areas took 1.3 s
  natively on the park part alone, several seconds in the browser. Time the build steps with a
  `DBG` print in `World._step` (each print shows the step before it) and loop over bounding
  boxes (`ParkMap._fill_box`) instead of every cell; `BANKFREI READY in … ms` prints the total.
- A Label inside a freshly created Button with `set_anchors_preset(BOTTOM_RIGHT)` and a
  `position` lands one tile too far: the button has no size yet when the anchors are applied.
  Set only `position` for children of not-yet-laid-out controls.
- Trees are MultiMesh instances (`InstanceBatcher`): `add()` returns a handle, the tree dict
  keeps it as `"inst"`, and `world.tree_batch.set_instance_visible(handle, false)` hides a felled
  tree. Gathering spots regrow by absolute game hours (`Clock.day * 24 + hour`); a test that
  wants regrowth must advance `Clock.day`, `set_time` alone does not count days.
- People of the Nordwald (`"forest": true` in `Cast.FOREST`) never go into the park and park
  people never into the forest (`World.allowed`). They come and go by `World.home_of(actor)`:
  the forest gate or the Waldtor nearest their work, the dwarves by the mine portal. Their way
  to work is long: a vendor who arrived too early wandered off and opened late; their visit
  hours start an hour before work.
- Skipping the night (bench, inn) first sends everybody home who is out of hours or on the way
  home (`PlayerController._send_home_for_the_night`); otherwise they stood far away at sunrise.
- `next_to(id)` keeps the NPC still for 5 s (`think`) and waits 0.25 s, because the player picks
  a new focus only every 0.15 s and an NPC out of its hours walks home through the next gate at
  once (Lukas at the south gate: "options []").
- A `x if c else [y]` with a typed `Array[Vector3]` fails at runtime ("Trying to assign an array
  of type Array"): the literal is untyped. Assign in two steps or cast with `as Array[Vector3]`.
- `stuck_total` in the simulation jumped from ~10 to 53 after unrelated changes (other bushes,
  other routes): Sabine walked into a playground prop. Walkers switch waypoints early and cut
  corners by ~0.6 m, so path shortcuts (`Navigator._shortcut_ok`) need 0.65 m room on both sides;
  a stuck walker also plans once more from where it stands. Find who is stuck with
  `PARK_DEBUG_STUCK=1 scripts/godot.sh …` (prints `STUCKDBG`), and who starves with the
  `TEST STARVING` line.
- A leashed dog follows in a straight line and got stuck at the pond shore while the player
  walked around it; a dog more than 8 m behind its owner now catches up at once.
- Vendors work all day and starved by the evening; they eat a packed lunch at the stand.
- `sign` is a built-in GDScript function: a method named `sign(...)` fails with "Too many
  arguments for sign() call".
- Park visitors and park animals must not walk into the Nordwald: use `World.allowed(actor, p)`
  for any new target picker (seats, places), `random_tree()` only returns park trees and
  `nearest_tree()` stays on the side of the fence it is asked from.

- `get_theme_stylebox()` on a control that is not in the tree yet returns Godot's default
  (dark) style, not `UiTheme`. Build styles from `UiTheme.button(state)` directly. This made the
  round touch buttons dark with unreadable text; check them with the `touch=1` screenshot.

- Input events reach every node's `_unhandled_input` until one calls
  `get_viewport().set_input_as_handled()`. Without it, M opened the map in `PlayerController`
  and `UI` closed it again with the same key press (same for J and Esc).
- A mouse press on a UI element (map) can be followed by a release on the 3D view: only treat a
  release as a click when the press was on the view too (`PlayerController._pressed_on_view`).
- A ride that ends inside `ride_update` (the coaster, back in the station) must not run the
  rest of `Ride._process`: `_place_rider` and `look` put the player back on the car and took the
  camera again after `end()`, so the player was stuck on the track. Check `active` after any
  call that may end a minigame.
- Scenario runs go faster than real time: per-frame steps are several times bigger than in
  play. Judge motion per metre (the coaster's turn in °/m), not per frame. Far from the
  camera `Fair._process` moves things only every 6th frame.
- Minigames end after a short pause (`end_after`), guarded by `session`; a bare
  `await timer; end()` ended the next game when the player quit and restarted quickly.
- A list that does not scroll on phones: a `PanelContainer` (or any Control with the default
  `MOUSE_FILTER_STOP`) as a row swallows the finger, so the `ScrollContainer` never sees the
  drag. Give rows `MOUSE_FILTER_PASS`. To test it headless, set `Input.emulate_touch_from_mouse =
  true` (ScrollContainer drags only when `DisplayServer.is_touchscreen_available()`, false in a
  headless run otherwise) and send `InputEventScreenDrag` with `relative` set (the emulated mouse
  motion copies it). See `screens::test_notebook_scrolls_by_touch`.
- Touch input: `InputEventScreenTouch` reaches `_unhandled_input` even when the finger is on a
  button (Godot buttons only consume the emulated mouse events). Without a `UI.point_blocked`
  check, every button press also counts as a tap on the 3D view. Example: on a bench, pressing
  "Spezial" stood the player up first, so the special action became a wave instead of a nap.
  Touch bugs like this don't show up with mouse or keyboard testing.

- Camera override (`camera.set_override`) jumps straight to the new transform once the initial
  blend is done. For smooth camera moves inside a minigame, interpolate eye and look-at yourself
  every frame (see `BouleGame._focus`).
- NPC speech bubbles are huge when the NPC stands close to the camera. Keep minigame hosts out of
  the camera's picture.
- New props near paths: trees and benches avoid `PLACES[id].r`. A small radius lets trees grow
  directly behind a stand. Check new placements with a `cam=` screenshot.
- Speed changes for the player must not count as "running" for needs: `Actor._need_state` compares
  against `walk_speed * _speed_boost()`.
- `ParkMap.path_dist_at` returns the value of the nearest 1 m cell, off by up to half a metre.
  Main-path curbs used it to detect joining paths and came out as dashes. For anything finer than
  a cell, interpolate between cell centres (`TerrainBuilder._path_dist_smooth`).
- `bridge_deck(b, p)` at an exact bridge end can return NAN: `t` comes out a hair above 1.0.
  Tests that check the ends compute the deck from `h0`, `h1` and `ParkMap.deck_lift`.
- Ground cells are 1 m squares. Anything with a curved or diagonal edge (paths) needs its own
  mesh on top, with the cells under it drawn like the surrounding ground; otherwise the edge is
  a staircase.
- Bruno the bridge troll is not sent home at 4:00 (`role != "troll"` in
  `HumanBrain._should_interrupt`): he leaves only when his performance times out (up to 7 game
  hours). Waiting for `inside` in a test timed out even after 480 s; send him home directly
  (`suspend`, `inside = true`, `visible = false`).
- Gathering spots lie close together: Action at forest tree 45 picked the mushrooms next to it
  instead of felling the tree (a full-bag test suddenly had two slots more). Use the trees the
  other gathering tests use (40, 50, 60, 70, 80).
- `Seat.approach_point()` lies 0.65 m in front of the bench, inside the bench's own obstacle
  cell, so `map.is_solid()` there is true for every bench. Check reachability ~1.3 m in front.
- Talking to an NPC in a test: Action picks the nearest interactable, so a dog or another NPC
  standing closer gets greeted instead (prompt "Mops Krümel begrüßen"). Where NPCs live changes
  with any change to the map, so suspend and move bystanders away (`quests::test_marker_on_quest_giver`).

- A follow-up dialog from a dialog option's action: `UI.dialog_then(...)` opens it in the next
  frame, after the input that chose the option is done.
- The park's outer fence was never an obstacle: the `in_world` margin was the wall. With the
  Oststadt the world reaches x = 650, so the east fence is an obstacle row with gaps at the two
  gates (`ParkDecorator._city_fence`); the town's cells stay solid until it is built (`World.load_area("city")`).
- Yaw 0 faces +z, yaw PI/2 faces +x: a growing yaw turns *left*. The right-hand side of a
  heading f is `Car.right_of(f) = (-f.y, f.x)` (lanes: eastbound at z + 1.75, southbound at
  x − 1.75; on the Kastanienallee x ± 3.25 inner and ± 6.75 outer: `CityLayout.lane_offset`).
- Street widths differ (the Kastanienallee is 22 m wide with a median): use
  `CityLayout.half`/`gap`/`lane_offset`/`park_offset` of the street (`x_street`, `street_along`)
  or a crossing's `hx`/`hz`, not `ROAD_HALF`/`BLOCK_GAP`, which are the ordinary street only.

- Westpark placement: `scenario` code can paint the grid into an `Image` (ground, `path_dist`,
  `is_solid`, bench positions) and save a PNG to look at; that showed a booth on a path end, a
  path through the swing boat and benches at junctions. `fair::test_furniture_off_the_paths`
  guards it now.

- `Activity.walked()` is true as soon as the actor stands still, also after a test teleported it
  away mid-walk. An activity that then starts something "at the target" does it at the wrong
  place: Lena flew from the great meadow towards the climbing net and missed her greeting
  (`characters::test_human_waves_and_neighbour_waves_back`, only in the full file). Check the
  distance before starting (`Playground.use` needs the actor at `start_point`).
- `TEST INVARIANT visitor_in_forest` for a Nordwald person at (131, −160): they come and go
  through the forest entrances, whose outside point lies in the Oststadt strip. The invariant
  allows the forest entrances like the park gates; any change that shifts the simulation's random
  course can make such a gap show up.
- Playground riders are placed every frame by `Playground._carry`, motions by
  `_run_motions`: `Actor.teleport` stops both, other position changes do not stick while an
  actor rides or moves on a device.
- Voices (doc/voices.md): `ResourceLoader.exists()` is still true for a deleted
  `assets/voice/**/x.mp3` while its `.mp3.import` and the imported data exist, so a test that
  "removes" a clip that way keeps passing. Change the line's text in voices.json to see a
  failure, delete mp3 and .import together for real.
- Voice lines marked `"pending": true` in voices.json have no clip yet (credits used up);
  `test_voices.gd` skips them, `scripts/voices.py check` lists them.
- Bubbles you see but don't hear: run a scenario with `VOICE_SAY_LOG=1 VERBOSE=1`; every
  `Actor.say` prints `VOICE_SAY` with the voice, whether it has a clip, whether a dialog is
  speaking, the metres from the camera and the text. Count the `false` rows per line.
- `tests/voice_lines_dump.tscn` (for `scripts/voices.py sync`) must run as a scene: with `-s`
  the autoloads are missing, every script that names one fails to compile, and `VoiceLines.of`
  quietly loses the lines from those classes (Shop, TaxiJob …) while still printing JSON.
- A dialog with a voiced line stays silent when its title names nobody `Voice.speaker_of` knows
  (anonymous "Kind Lia", a ghost, "Drive-in …"): `VOICE_DIALOG` logs an empty speaker. Add the
  title to `Voice.SPEAKERS`, or the person registers their crowd voice (`Voice.register`).
- Talking to a vendor at their stand (the coast's Uwe): `press("talk")`, not `interact` (that
  opens nothing or the shop); enter the area first (`await coast()`), else `present()` asserts
  "unknown actor".
- `dialog_text()` (scenario.gd) returns the title and the body; compare with `in`, not `==`.
- In headless runs the dummy audio driver plays nothing: check `Voice.last_played` (the clip
  that started) rather than sounds; `Voice.is_speaking()` is reliable only while lines are
  queued.

## Performance

How it works and what it costs: doc/performance.md. `scripts/bench.py` measures; do not write probes by hand.

- Where a scenario file's time goes: ~6 s to start (2.7 s engine and compiling the project's GDScript, ~2.4 s
  building the park, 0.6 s the people), the rest the tests; all 51 files take ~5 min with 3 jobs. More jobs need
  more memory (only ~2 GB free); a higher `TIME_SCALE` coarsens physics and changes the games. `scenario.sh`
  starts the longest files first (`build/scenario-times.txt` from the last run).
- **People take turns** (`Crowd`): something that happened within one frame before may now take up to half a
  second for somebody off the screen. Tests that jump in time or set a state wait for its effect
  (`wait_until`), they do not look at once.
- **Count seconds, not frames.** Tests run at 30 fps and three times the speed, a slow phone at 20: "every 4th
  frame" was 0.4 s there, and a dog walk ended in the wrong area.
- A test that times something with the wall clock breaks when the game gets faster (felling a tree: 64 ms
  against 105): count physics frames (`Engine.get_physics_frames`).
- Somebody never does anything any more, though their brain runs: is a budget per tick spent before it is
  their turn, always by the same neighbour? (`Navigator.busy`, `Crowd.hurry`.)
- Meshes are indexed: `surface_get_arrays()[ARRAY_VERTEX]` holds every corner once. Count triangles and look at
  faces through `ARRAY_INDEX`.
- **Changing how something is built**: dump the world before and after (map grids, trees, every triangle in
  world coordinates, hashed) and compare. Pictures miss a tree that moved; equal dumps end the discussion.
  Quantize with odd steps (0.0137, not 0.01): models have round coordinates, and those fall on the edge.
- `surface_get_arrays` on a mesh reads back from the graphics card: natively nobody notices, in the browser
  each call waits for it. The same for `Texture2D.get_image`.
- GDScript in the browser takes 2.2 times as long as natively, loops over grids three times.
- A shader is compiled per *use*: with or without instancing, sunlight, lamps, shadow pass. A warm-up that
  does not draw the same combination warms nothing (the sun was on another layer than the specks).
  `Playwright`'s page can list what is compiled when: wrap `shaderSource` and `getProgramParameter`.
- `\n` in a value of `export_presets.cfg` is a line break in the exported page: a script there needs `\\n`, or
  the whole script is a syntax error, silently.
- In the browser `HTTPRequest` takes one small piece per frame: a 70 MB file took minutes. Let the page `fetch` it and
  hand it over with `engine.copyToFS`.
- nginx: `rewrite … last` to the same name is a loop and an error 500. Try a new configuration in a throwaway
  container of the live image, with `Accept-Encoding: br`, `gzip` and nothing.
- `perf_burg_all`, `perf_burg_split`: draw calls vary with who is in view when the game is ready; run them twice
  before you look for a cause.
- The overlay's "Physik" and "Skript" (`Performance.TIME_PHYSICS_PROCESS` / `TIME_PROCESS`) are
  the *longest single* step of the last second, not an average: a three-digit "Physik" means
  single ticks of 100+ ms (a stall), not a slow simulation.
- Stalls in rain were path searches: ~95 % of a path was the GDScript string pulling (`Navigator._smooth`),
  not the native A*. Keep per-sample work free of function calls; when changing `_smooth`, compare its output
  with the old version on a few hundred real paths.
- Headless Chromium (`web_test.sh`) renders in software at ~1 FPS: fine for draw calls and screenshots, useless
  for frame times (`bench.py web` lets draw calls do nothing instead).
- `Actor.lod_distance` existed for years but was never set (always 0), so no LOD ran. If a
  distance-based shortcut seems to have no effect, check that its input is really updated.
- The cost was "everybody checks everybody": ~170 cars (most parked) × walkers, 104 actors ×
  cars. Use `World.actors_near` / `City.cars_near` (bucket grids), never `for a in world.actors`
  in per-frame code. Driving moves cars with `Car._set_pose` (no grid reset); `Car.place` and
  `Actor.teleport` reset the grids so a test sees the new position at once.
- Skipping `Rig.animate` for actors off screen also stopped `update_overlays`: speech bubbles
  never ran out and `is_speaking()` stayed true (layout test "speech of harry … hidden").
  Per-frame bookkeeping (timers, overlays) must keep running when a visual step is skipped.
- Test runs (`save=<name>`, set by `scenario=` and the simulation) have their own settings file
  `user://settings_<name>.cfg`, fresh with the defaults: a test that changes settings doesn't
  change them for the parallel or later runs, nor for playing.
- Sleeping areas (split) are hidden and disabled, not freed: `OS.get_static_memory_usage()` stays
  the same; compare draw calls/triangles and `Actor.ticks` per frame instead.
- The loading screen sets the UI modal; hiding it used to clear the modal even when the settings
  were still open underneath (game input went through the pause menu). `hide_loading` gives the
  pause menu its modal back.
- `pkill -f "<pattern>"` also matches the Bash command that runs it (exit 144, the shell is
  killed). Kill by PID from `ps` instead. The same holds for `while pgrep -f "<pattern>"; do
  sleep …` as a wait: it finds itself and never ends. Wait for the PID (`wait $pid`) instead.

- The saved game is loaded at start-up, before the title screen (the park behind it shows the
  saved state). "Neues Spiel" therefore has to reset everything a save restores: `Clock.reset()`,
  `Actor.reset_for_new_game()` and `Game.place_by_schedule` for everybody (`Game._new_game`).
  Autoloads (`Clock`, `GameState`) survive `reload_current_scene`.

## Deploy and platform

- `scripts/release.sh` runs the unit tests and the scenario files that cover the changes
  (`scenario.sh --changed`), commits, pushes `main`, waits for the webhook deploy
  in `~/clones/config/logs/deploys.jsonl` and checks the live site, download page and APK.
  It prints every failure line (FAIL with its details, script errors, invariants, killed runs) and
  keeps the whole test output in `build/release-tests.log`; it once showed only the last 30
  lines, and a flaky test's FAIL line above them was lost.
- The deploy dashboard code lives in `~/clones/config/webhook` (platform repo, owned by the
  orchestrator). Changes there need a webhook restart (`kill` the node process, systemd restarts
  it). That restart is the user's call; the session may not do it.
