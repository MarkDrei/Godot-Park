---
name: minigame-design
description: How to design, build, film and review Bank frei! minigames (also rides, booths, arcade machines and driving jobs) so that a player on a phone knows from the scene itself what to do and when, sees what it did, and enjoys looking at it. Use when adding a minigame, when changing a game's controls, rules, camera, texts, difficulty or feedback, and when the owner says a game is confusing, too obvious, ugly, dull or hard to play.
---

# Minigames that explain themselves

The owner's bar (2026-12-24, about the castle's games): a message that says when to press is too
blunt. "Das sollte subtiler sein, der Spieler soll immer wissen was zu tun ist, aber das soll sich
aus dem Spiel ergeben."

So at every moment the picture alone has to answer three questions:

1. **What is mine to do?** (Whose hand, which thing?)
2. **When, or how far?** (What meets what?)
3. **What did it do?** (Where, and why?)

If a text has to answer one of them, the scene is not finished. Don't write a better text: change
the scene.

The pieces (`Minigame`, `GameHud`, `GameFx`, `GameAim`, `GameExtra` …), a table of all games with
the thing that shows their moment, and the film tool are described in `doc/minigames.md`. Read it
first. Then read one finished game that is close to yours: `coast_volleyball.gd` (timing),
`coast_skipping.gd` (hold and let go), `burg_rings.gd` (hold to steer), `burg_archery.gd` (aiming),
`coast_gulls.gd` (tap the thing), `almond_shift.gd` (choosing), `coaster_ride.gd` (a ride).

## 1. Find the cue in the real thing

Before any code, answer in one sentence: **what does somebody look at who really does this?** The
angler looks at the float, the smith's helper at the hammer, the volleyball player at the ball
over the arms. That thing is the cue. Build it, make it big, and compute the result from it.

How games of this project got from a message to a scene:

| Was | Is |
|---|---|
| Volleyball: the ball turns green, "JETZT!" | The ball drops to the waiting arms, its shadow runs into the ring in the sand |
| Stone skipping: a gauge with green and red | Rings on the water: one close by when steep, ten far out when flat. As many as there are, it skips |
| Sandcastle: a ring turns green | The bucket's shadow lies on the last storey; the new one stays where it fell |
| Gull alarm: red ring, "!", three buttons | A gull flies at the roll and gets bigger; one taps the gull |
| Fishing: "Biss! Schnell Aktion drücken!" | A float that twitches, then goes under |
| Tug of war: a bar with a zone | A drummer's mallet comes down, Kunibert heaves |
| Piet misses at random | Piet starts too late, because the ball was played cleanly into the corner |

Good carriers of a moment: two things that meet (tip and ring, shadow and target), a body that
winds up (arm back, crouch, on tiptoe), a rhythm one hears and sees, something that grows, sinks,
trembles or tightens, a face. Bad ones: words, traffic-light colours, bars with a zone, a flash
out of nowhere.

## 2. One of four gestures

One main button (bottom right, E, space, gamepad A, or a finger anywhere in the view), and it
reacts to the press, not to the release.

1. **Tap** when two things meet.
2. **Hold for strength, let go.** Show the result while it is held: a ring where it will land.
3. **Hold to steer**: held it rises, let go it sinks.
4. **Drag to aim** (finger relative, mouse, keys). One finger must be able to do 2 and 4 together.

Choosing means tapping the thing itself, not a button called "Links". More buttons only for what a
hand would really take (small bag, big bag, cinnamon), with a picture on them.

A mere tap in a holding game (< 0.16 s) costs nothing and brings the hint back. A press far from any
chance costs nothing.

## 3. What is seen is what counts

- One geometry. The hit test reads the position of the mesh the player watches (the lance's tip,
  the hook's shadow, the storey below), or the mesh is placed from the hit test. Never a hidden number
  beside a decorative animation.
- A preview is a promise: the same function draws the ring and moves the ball
  (`BallSim.trace`, `CoastSkipping.touches`). Scatter only so much that nobody notices.
- Luck needs a visible reason, or a visible die.
- Opponents play by things one can see (Kunibert's shield moves, Holger swings at his pace).

## 4. Camera first

Most bad games here had a bad camera. Decide it for the **decision moment**, then for the start, the
flight and the result.

- **Close.** What decides fills a fifth of the picture's height or more; on the phone (844 × 390) nothing one
  has to watch is under 40 px, a moving marker not under 25. People and hands at 2 to 3 m, FOV
  45 to 56. A telephoto lens (FOV 40) instead of a small target.
- **Across the motion, not along it.** A lance seen from behind is a dot.
- **Through the player's eyes** where one throws, aims, serves or rides: the own hand in the lower right,
  the actor hidden. Show the player from outside for a second first in rides.
- **Beside, not behind** somebody who works on something before them: past the shoulder to the
  float, the jack, the stone.
- Behind the counter rather than before the stall: faces look at you, and gulls fly at you.
- Follow the result (arrow, stone, ball), then come back by itself. Glide, don't cut; a pan is
  smoothed, a first-person seat is not (it lags in curves).
- The horizon, the sea or a crowd in the background; the light from the side. `lamp()` in a stall.
- The panel is at the top middle: if a face or the target is there, `hud.aside = true`.
- Check the first frame: is anything in front of the lens, does it look the right way?

## 5. Real things and somebody there

- The tool is a mesh in a hand: `actor.puppet = {"l": …, "r": …}` puts the fists at places in the
  world. An arm reaches 0.6 m from the shoulder (1.4 m up): stand within half a metre, and give `crouch`
  and `bend` until it reaches. Seen through the eyes: `GameHand`, or `GameHand.fist` on the thing.
- Never a generic animation (`throw`) as the deed itself.
- The thing changes: storeys pile up, logs lie beside the block, arrows stay in the target, the car
  gets clean. After a round one sees what one has done.
- Nobody plays alone: a line of customers, riders in the other seats, a host who stands in the
  picture and claps (`GameExtra`, `company`, `crowd`). But `keep_clear` strangers who walk
  through the picture, and move the host out of the line of sight.
- Close to the camera a model needs 10+ rings on spheres, rounded edges, an inside where one looks
  in, and no seam between parts (`MeshKit.tube` for bent rods). Look at it from the game's camera, not from
  the park.

## 6. Every press is answered within 0.2 s, where it happened

Use three or more of these at once, stronger for the better result:

1. **The thing itself**: it sticks, splinters, topples, flees, sinks.
2. **Bits and rings**: `GameFx.burst` in the right material, `ripple`, `Trail`.
3. **Sound** of the material (`GameSounds`), its pitch climbing with a streak.
4. **People**: the host's line, the crowd, the player cheers.
5. **A number or two words at the place** (`pop`): "+8", "Sauber!", "Plopp!".
6. The camera: a small `kick`, a pull-back at the end.

A miss is told by what happened (the storey slides off, the ring clinks against the bottle), then in
two or three words what was wrong: "Zu früh", "Falsche Tüte". A near miss looks different from a
wild one. After a mistake one goes on: an early swing costs half a second, not the point.

## 7. Few words

- **One hint**, a line of at most 56 characters: what the gesture does, in the words of the thing.
  "Halten hebt die Lanze, Loslassen senkt sie". "Halten, bis der Ring stimmt · Ziehen dreht". It may
  name what one sees ("Einholen, wenn der Schwimmer abtaucht"), never call out the moment itself.
  It goes with `learned()`, comes back with `remind()` or after 9 s without input.
- No key names in it (they stand on the button), no "drück", no "jetzt!", no colours as orders.
- The button says the deed: "Stülpen!", "Baggern!", "Reichen".
- The host says one line in character. Changing a voiced line needs a new clip (skill
  `elevenlabs-voices`), so change lines deliberately; new two-word lines are cheap.
- The panel: score, tries as dots, time as a bar. No sentences.
- `tests/unit/test_minigames.gd` checks these.

## 8. Difficulty

- First chance after 1.5 s or more, slow; a round 30 to 90 s, or three to five tries.
- Windows of ±0.15 to 0.2 s at the start, ±0.1 s at the end. Make it faster with success, not with
  time alone.
- The strike of luck has to be possible: a perfect hit, a rare golden thing.
- Somebody who fails sees the end quickly and gets "Nochmal" at once. Joy and a little pay even then.
- Old records: `goal_done`, achievements and high scores were made for the old difficulty; check them.

## Workflow

1. **One sentence and one picture.** Write down the gesture, and the picture at the decision moment: what
   is where, how big, what moves. If you can't, don't start coding.
2. Build the scene and the camera; look at a film with `--idle`. Would a stranger know what to do?
3. Rules from the geometry; feedback; sounds; people.
4. **Write the bot** (`tests/game_players.gd`): it may only use what is on the screen. If it needs a hidden
   number, go back to 1.
5. **Film it**, several times, and look at every picture:

   ```bash
   scripts/gallery.py start
   scripts/gallery.py film <id> --every 0.5 --from 1 --count 12
   ```

   - Cover the texts with your thumb: is it still clear what to do?
   - Which picture is the decision moment? Is what decides big, in front, and lit?
   - Is anything in the way (post, panel, button, hand, passer-by), cut off, floating, hollow, too dark?
   - After the press: what happened, and why?
   - Is it beautiful? Would one take a picture of it?
   Film the ending and a bad round, too (`--from` later, a bot that stops), once at night and in winter.
6. **Tests**: the bot to the end; then too early, too late, nothing, a mere tap; hands off at the end
   (`player().visible`, `puppet` empty, `custom_motion` false, hidden props back).
7. Browser at phone size (`scripts/web_test.sh scenario:<file>:<test>`): text sizes, buttons under the thumbs.
8. Docs in the same commit: the table in `doc/minigames.md`, the area's doc, `doc/test-scenarios.md`;
   voices; lessons here and in `doc/testing-notes.md`.

Work through games in small batches, and film each after the last change to it, not only the first time.

## Traps (each cost time once)

| Symptom | Cause and cure |
|---|---|
| Green tests, unplayable game | The test pressed from internal state. Use the bot. |
| "Why did I get points?" | Zones or distances not drawn, or drawn elsewhere than tested. |
| Camera inside a head, a wall, a windmill | Look at the first frame and at every glide; hide the actor when near (`visible`), glide past the shoulder. |
| A wall or a stall seems cut open | The camera's near plane; or single-sided quads: from inside a hull is invisible. |
| Hands beside the thing | Out of reach (see 5), or left and right swapped: with the actor facing -Z their left is world -X. |
| Two shadows, or one like a target | Turn off the thing's sun shadow, keep `GameFx.shadow` right below it. |
| Something hides the counter or the lane | Props of the stall: put them into a group and hide them for the game (`booth_deco`, `fish_goods`), show them again in `cleanup`. |
| The panel covers a face | `hud.aside`; look at the first three seconds, when title and host line are there. |
| The hint covers the thing, or stays for ever | Shorter; `learned()`; `later(9.0, …hint(""))` for rides. |
| Too fast for people, fine for the bot | Work out the window in seconds: width / speed. |
| Forty storeys in 45 s | Let a perfect bot play: is the limit sensible, does it still look right (ladder, camera)? |
| Nobody at the counter | Don't borrow visitors with a life of their own (they walk off): `GameExtra`. |
| The host calls "Heiß!" from the climbing net | Walking about (`free_roam`), hosts go on with their day: `host_stays = true`. |
| One game was never looked at | It was not in `src/minigames/` (the cinema). Compare the films with `Gameplay.minigames`, not with a folder. |
| "Find the things", and one finds none | An idle film did not show it. Walking games need a bot that walks; what one seeks has to stick out of the grass and be seen from 30 m (`GameFx.glint`), and lie where one would look first. |
| The opponent is a number in the panel | They stand 15 m away, out of the picture. Put them beside the player, with their own float, block, ball. |
| Tries fill from the wrong side | Pips: used ones first, `HIT if i < used else LEFT`. |
| `NaN` transforms, things vanish | Dividing by a speed that is 0 during a countdown. |
| Physics games fall differently in tests | Big time steps: `Engine.time_scale = 1.0` while precision counts. |
| `pingpong(t, secs)` behaves oddly | It is a GDScript builtin; use `there_and_back`. |
| Colours too light or dark in a shader | This renderer does not convert `source_color`: `to_linear()` yourself. |

## Checklist

- [ ] The three questions are answered by the picture, with the texts covered.
- [ ] One gesture; a tap or a far press wastes nothing.
- [ ] Result computed from what is drawn; the preview is the outcome.
- [ ] Decision moment ≥ 40 px, unobstructed, lit; first frame and ending looked at.
- [ ] Real tool in real hands; the thing changes; somebody is there.
- [ ] Three kinds of feedback at the place, a miss tells its reason.
- [ ] One hint ≤ 56 characters, no keys, no "now"; panel without sentences.
- [ ] Window ≥ ±0.15 s at the start; recovery instead of instant loss.
- [ ] Bot plays from the screen; films looked at after the last change; failure paths tested.
- [ ] Phone browser shot; docs, voices, scenario rows, lessons.

## What the owner has said so far

- **2026-10-22**, castle games: points without knowing why, a lance that never reached the ring, a
  crosshair that sat behind the target, arrows one could not see. Cause: what was drawn was not what was
  tested, targets far away, generic animations, eight games in one batch. The first version of this skill
  answered with big "JETZT!" cues. That was the wrong cure for "I don't know when".
- **2026-12-24**: those cues are too blunt; it has to follow from the game. All games were rebuilt by the
  rules above. When in doubt, take away text and show more.
