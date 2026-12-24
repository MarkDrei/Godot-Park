# Minigames

How the minigames are built: the shared pieces, what every game shows, and how to see and test
one. How to *design* one (rules, workflow, traps, checklist) is the skill
`.claude/skills/minigame-design/SKILL.md`. Rules and prices of each game stand in its area's doc
(`playground.md`, `nordwald.md`, `oststadt.md`, `kirmes.md`, `burg.md`, `moewenbucht.md`).

Since 2026-12 all games follow one idea, asked for by the owner: **the player always knows what to
do, and knows it from the scene.** No message says "press now".

## The pieces

| Class (`src/minigames/`) | What it does |
|---|---|
| `Minigame` | Base class. Start and end, fee and reward, the one main action, camera, scene, HUD access. |
| `GameHud` | What is on the screen: a slim panel at the top (title for the first seconds, score, tries as pips, time bar), the host's words, buttons at the bottom, one hint above them, numbers that pop up in the scene, thought bubbles. |
| `GameFx` | What the world answers: `burst` (splinters, sand, water, feathers, stars, confetti …), `ripple`, `glint` (the sun on glass, seen from afar), `spot` (a still ring), `shadow`, `Trail`. |
| `GameAim` | Where the player points: a finger drags relatively, the mouse points or drags, keys and stick push. |
| `GamePick` | Choosing a thing in the scene: tap it, or walk to it with the arrows and take it. |
| `GameHand` | The player's own right hand before the camera with something to throw. |
| `GameExtra` | Somebody who belongs only to this game (drummer, customer, kart driver, passenger): stands, walks (`go`), sits in things (`sit_in`, `kart`), poses (`puppet`). |
| `GameGull` | A big gull with a beak that opens. |
| `BallSim`, `GolfCourse` | Rolling balls; the six lanes. `trace` and `along` give the way a ball *will* take: the ring shown is the result. |
| `AimBooth`, `BoothGame` | Booths of the Kirmes: across the counter, tickets, stamp. |
| `Ride` | Rides: a seat (`mount`), hands on the bar (`hands`), other riders (`company`), a camera that may look through the rider's eyes (`inside`), dragging looks about. |
| `ArcadeGame`, `ArcadeArt` | The machines: the cabinet up close, a 240 × 180 picture on its screen, pixel letters and sprites. |
| `Lookout` | Tower and lighthouse: once round, with the names of the places. |
| `DriveJob` | Driving jobs: light pillar, street arrow, radio. |
| `GameSounds` (`src/core/`) | Synthesised sounds (drum, hoof, glass, arrow in straw, tin, piano, 8-bit blips …); `Sound.play(name)` finds them. Music goes through `Sound.note(name, semitones)`: in tune and several at once. |

### `Minigame` in short

```gdscript
func begin() -> void:            # build the scene, place people, set the camera
	keep_clear(place, 4.0)       # passers-by out of the picture
	put(mesh, transform)         # a thing in `scene`: gone when the round ends
	lamp(place)                  # light for a stall in the shade
	look(eye, at); zoom(50.0)
	main_button("Werfen")        # the one action: button, E, space, gamepad A, a finger in the view
	hint("Halten, bis der Ring stimmt · Ziehen dreht")
	set_pips(_pips)              # tries: LEFT, HIT, MISS, PERFECT
func act() -> void: …            # pressed (reacts on the press, not the release)
func let_go() -> void: …         # released; `holding` says whether it is down
func _process(delta):            # glide(eye, at, delta) and zoom(fov, delta) move the camera
	show_time(left, total)
func cleanup() -> void:
	go_home()                    # the player back where they started, visible, hands empty
```

- `learned()` hides the hint once the player got it right; `remind()` brings it back after a
  miss; by itself it comes back after 9 s without any input.
- `pop("+3", place)` writes a number where it happened, `crowd(true)` lets the people around
  clap, `kick(0.2)` shakes the camera, `later(secs, what)` waits (only while the same round runs).
- `hud.aside = true` puts the panel into the corner when a face or the target is at the top
  middle; `hud.bare = true` hides it (the arcade writes its score on its own screen).
- `slim = true` (with `free_roam`): driving in a small field, only stick and pedals stay on the
  screen (bumper cars, karts, pedal boats, fishing contest).
- `hud.bubble(key, place, [item icons], left)`: what somebody wants, with their patience.
- `GameHud.picture(button, icon)`: a picture beside the word on a button.
- `tap_anywhere = false` where a tap in the view means something else (a cup, a gull, a field).
- `host_stays = true` in a `free_roam` game whose host has a part in it (Mika, Gesche): without it they go
  on with their day. In all other games the host stays anyway.
- `hide_signs(place, radius)`: the world's lettering away for the round (seen from above it lies on the board).

## The games: gesture, and what shows the moment

| Game | Main action | One sees when and how |
|---|---|---|
| **Park** Boule, Minigolf, Frisbee | hold, let go; drag turns | a ring wanders over the ground: there it will lie |
| Foto | drag, tap | Peggy smiles, she and the landmark are in the frame |
| Futterchaos | tap the water | hungry ducks think of bread; Gustav's way to the piece |
| Hütchenspiel, Tic-Tac-Toe | tap a thing | the cups under Harry's hands; the crosses |
| Schatzsuche | walk, dig | the ring in the sand under the feet, pennants from blue to red on the holes |
| Schaukel-Duell | hold on the way forward | the legs, the rope, the cloud before the feet |
| Trampolin | tap, hold | the feet in the mat; high up the body turns |
| Pfandjagd | walk | bottles by the benches flash in the sun; a ring before the machine |
| **Nordwald** Axtwerfen | tap | the target swings past the chalk line |
| Holzhacken | hold, let go | how high the axe is, how thick the log |
| Stellwerk | tap | what lies in the cart, where the arrows on the track go |
| **Oststadt** Schrottkran | drag; hold | the magnet's shadow; what sticks out tumbles |
| Zapfsäule | hold | petrol rises towards the mark in the glass |
| Waschstraße | choose | mud, foam, wet and dull |
| Kart, taxi, jobs | drive | light pillar, arrow, hazard lights, waving people |
| Eiswagen | choose | the ice cream in the child's bubble |
| Autokino | tap: the horn is the applause | the film; headlights that flash back on the screen |
| **Kirmes** Dosen, Darts | drag, hold, let go | the ring over the target, the calm hand |
| Ringwurf | hold, let go | the ring's outline over the bottles |
| Entenangeln | tap | the hook's shadow on the duck |
| Maulwurf, Glücksrad | tap a thing | the mole; the colours |
| Hau den Lukas | hold, let go | the mallet right up, the arms before they sink |
| Rides | drag looks about | – |
| Geisterbahn | hold shuts the eyes | five dots for five ghosts looked at |
| Schlangenfraß, Ziegelbrecher, Astro-Abwehr | swipe / drag, hold | the machine's own picture |
| Mandelstand | choose, hand over | the bubble over the customer |
| **Ritterburg** Ringstechen, Tjost | hold lifts, let go sinks | the lance's tip and the ring, the shield |
| Bogenschießen | hold, drag, let go | the ring closes, then trembles; the pennant shows the wind |
| Tauziehen | tap | the drummer's mallet, the beat, Kunibert's back |
| Würfel, Kristallkugel, Wette | tap | the dice; colours and tones in the mist; the fight |
| **Möwenbucht** Sandburg | tap | the bucket and its shadow over the last storey |
| Volleyball | tap | ball, its shadow and the ring in the sand, the waiting arms |
| Möwenalarm | tap the gull | the gull gets bigger, its shadow, its eyes on the roll |
| Flitschen | hold, let go | rings on the water: as many as there will be skips |
| Tretbootrennen | drive | the next buoy blinks, the pointer |
| Wettangeln (all fishing) | tap | the float twitches, then goes under (`FishingLine`) |
| Fernrohr, Leuchtturm, Turm | drag | names of what is in the glass or below |

## Seeing a game: films

```bash
scripts/gallery.py start
scripts/gallery.py film coast_gulls --every 0.5 --from 2 --count 12   # -> build/gallery/film_coast_gulls.png
scripts/gallery.py film burg_rings@winter@t21 --full                  # night, winter, every picture on its own, too
scripts/gallery.py film boule --idle                                  # nobody plays: what does the hint look like?
scripts/gallery.py stop                                               # before running tests (memory)
```

A film is one sheet of pictures in a phone's format, taken from the real game, played by
`GamePlayers` (`tests/game_players.gd`): bots that decide **only from what the screen shows**,
with a person's delay. They drive the scenario tests too (`Scenario.play_game`). Every new game
gets a bot; if one cannot be written without hidden numbers, the game does not show enough.

## Tests

- `tests/unit/test_minigames.gd`: no text calls out the moment, hints are at most 56 characters
  and name no keys, every sound exists and is clean, the ring shown is where the ball lies.
- Scenario tests per area (`burg_games`, `mg_*`, `boule`, `playground`, `fair_*`, `coast_games`):
  the bot plays to the end, and the game is played wrongly: too early, too late, not at all, a
  mere tap in a holding game.
- `layout`: panels and buttons on phone, tablet and desktop.
