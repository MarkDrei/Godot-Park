# Test scenarios

Catalogue of everything a player can do in "Bank frei!", and whether an automated scenario test
covers it. Scenario tests run the real game natively and headless (no browser) and play it like a
player: real input actions (`interact`, `special`, `move_*` …), keys, mouse clicks, touch taps on
buttons, dialog choices. They check the game state afterwards.

```bash
scripts/scenario.sh                         # all files (3 in parallel, ~6 min)
scripts/scenario.sh shops bench             # some files
scripts/scenario.sh bench:test_nap_via_touch_button   # one test
scripts/scenario.sh --changed               # the files that cover what changed since origin/main
VERBOSE=1 scripts/scenario.sh secrets       # with the game's own output
```

Files: `tests/scenarios/<area>.gd`, base class and helpers: `tests/scenario.gd`.
`scripts/test.sh` runs them after the unit tests.

**Keep this file up to date:** when you add a feature, add its rows here; when you add a test, set
its status. A feature is only "done" with a ✅ row.

## Legend

| Status | Meaning |
|---|---|
| ✅ | Scenario test with real input (keys, clicks, taps, dialog choices) |
| 🔶 | Tested, but through a shortcut: a start state set directly, or an internal call instead of the input (reason in the row) |
| ⬜ | Not tested yet; the row says how to test it |

## Start states and reach tests

Tests may start directly at the interesting point instead of walking there. Every shortcut needs
a **reach test** that gets to the same point by playing, so the way there stays covered.

| Start state (helper in `tests/scenario.gd`) | What it skips | Reach test |
|---|---|---|
| `reset(who, hour)`: fresh game, `who` on the great meadow, rested, camera behind, 11:00 sunny | title screen, choosing a character | `screens::test_title_new_game_with_starter`, `screens::test_title_continue` |
| `in_minigame(id)`: game started directly (no fee, host present) | walking to the game, paying | `minigames_reach::*` (all 8 games, fee, no money, host away) |
| `on_bench(fatigue)`: seated on the nearest free bench | walking to a bench, sitting down | `bench::test_reach_bench_and_sit` |
| `open_shop(id)` + `at_shop(id)`: vendor at work, player at the counter | waiting for opening hours, walking there | `shops::test_reach_donut_stand_and_buy` |
| `in_car(kind, p, yaw)`: in a new car on a lane (Oststadt loaded with `city()`) | finding a car, getting in | `driving::test_get_into_a_parked_car` |
| `next_to(id)`: player teleported next to an NPC | finding and walking to the NPC | `quests::test_dog_walk` (walks to the meadow and back to Mia), `minigames_reach::test_*_by_talking_*` |
| `put_player(pos)`: player teleported to a spot (gnome, fountain, statue …) | walking there | `secrets::test_find_all_gnomes_by_walking`, `secrets::test_nussi_stash` |
| Direct state for rare outcomes: `m.board` (ttt), `m.total`/`m.strokes` (minigolf), `m.time_left`/`m.score` (ducks), `GameState.add_stat` for "x times" achievements | dozens of games or a lucky shot | the normal game flow is tested in the same file (full game by input) |

Other helpers: `press(action)`, `hold(action, s)`, `move(dir, s, run)`, `key(KEY_x)`,
`type_text("quak")`, `click_at(pos)`, `click_button(text)`, `tap_button(text)` (real touch event),
`tap_screen(pos)`, `choose(option)`, `dialog_text()`, `prompt()`, `toasted(text)`,
`walk_to(pos)` (pathfinding, like tap-to-walk), `wait(s)`, `wait_until(cond, s)`,
`play_until_done(minigame, step, s)`.

## 1. Movement and camera — `movement.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Walk with WASD/arrows (camera-relative) | ✅ | `test_walk_with_keys` |
| Run with Shift, faster than walking | ✅ | `test_run_is_faster_than_walking` |
| Player 2× NPC speed without counting as "running" for needs | ✅ | `test_player_walk_does_not_tire_like_running` |
| Touch "Rennen" toggle | ✅ | `test_touch_run_toggle` |
| Tap on the ground walks there | ✅ | `test_tap_to_walk` |
| Left click on the ground walks there | ✅ | `test_click_to_walk_with_mouse` |
| Tap on the sky does nothing | ✅ | `test_tap_on_sky_does_nothing` |
| Unreachable target shows "?" | ⬜ | Pathfinding always finds the nearest open cell (8 m search), so no pond point is unreachable. Needs a closed-off area; a script error in this path was fixed (`actor.rig.emote_text`) |
| Tap on a character: talk (< 3 m) or walk to it | ⬜ | `tap_screen(camera.unproject_position(npc head))`, check dialog / `is_moving()` |
| Virtual joystick (touch): drag walks, lifting the finger stops | ✅ | `test_virtual_joystick_walks_and_runs` |
| Joystick > 92 % = running | ✅ | `test_virtual_joystick_walks_and_runs` |
| Gamepad: left stick walks, Start opens the pause menu, a pad button leaves touch mode | ✅ | `test_gamepad_stick_and_buttons` (the other buttons are the same input actions as the keys) |
| Mouse wheel zoom | ✅ | `test_mouse_wheel_zoom` |
| Touch zoom buttons +/-, limits 0.45–3.5 | ✅ | `test_touch_zoom_buttons_and_limits` |
| Pinch zoom with two fingers, no walking | ✅ | `test_pinch_zoom` |
| Camera keys `,` `.` | ✅ | `test_camera_keys_turn` |
| Camera drag with mouse / one finger | ⬜ | `InputEventMouseMotion` with button mask / `InputEventScreenDrag`, check `camera.yaw` changes and no walking |
| Camera follows behind a moving player after 2.5 s | ⬜ | Orbit away, walk, check yaw returns to `actor.yaw + PI` |
| Swimming (ducks, goose) | ✅ | `test_duck_swims` |
| Humans cannot enter water | ✅ | `test_humans_stay_out_of_the_water` |

## 2. Benches, sitting, nap, sleep — `bench.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Walk to a bench, prompt "Hinsetzen", sit with Aktion, stand up with Aktion | ✅ | `test_reach_bench_and_sit` |
| Bench counted for Bankdrücker | ✅ | `test_reach_bench_and_sit`, `secrets::test_bench_presser` |
| Sitting lowers fatigue (84/h) | ✅ | `test_sitting_recovers_fatigue` |
| Nap with Spezial, prompt "Aufwachen", wake with Aktion, still seated | ✅ | `test_nap_with_special_and_wake_with_action` |
| Nap ends by itself when rested ("Ausgeschlafen!") | ✅ | `test_nap_ends_when_rested` |
| Walking away ends the nap | ✅ | `test_walking_away_ends_nap` |
| Phone: Spezial button naps (bug from 4d5025a), Aktion button wakes | ✅ | `test_nap_via_touch_button` |
| Night sleep: nap after dark → fade, morning 06:00, rested, stat `nights_on_bench` | ✅ | `test_night_sleep_until_morning` |
| Hunger rises over the night (max 85) | ⬜ | In `test_night_sleep_until_morning`: set hunger 50 before, check 50 < hunger ≤ 85 |
| "Bank besetzt" when all seats are taken; "Aktion" does not sit | ✅ | `test_bench_taken` |
| Bench plaque toast | ✅ | `secrets::test_bench_plaque` |
| Other seats: picnic tables, swings, chess stools, blankets | 🔶 | swings: `playground::test_ride_the_seats`; tables, stools, blankets: `put_player` at `world.benches` with `kind`, Aktion, check `seat.kind` |
| Animals can sit on benches | ⬜ | Decide first whether that is wanted (`Bench.can_interact` ignores species) |

## 3. Food, stands, money — `shops.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Walk to a stand, prompt "Einkaufen: …", menu dialog, buy | ✅ | `test_reach_donut_stand_and_buy` |
| Stand and vendor apart: Aktion (E) buys, Ansprechen (T, thumb button) talks to the vendor; the HUD shows both; layout on all screens | ✅ | `test_stand_and_vendor_apart` |
| Every menu item of all five stands and both snack machines has the right price | ✅ | `test_every_menu_item_of_every_stand` |
| Snack machines (west and east gate): open at night without a vendor, "Klonk!" toast | ✅ | `test_snack_machine_at_night` (screenshot `snack_machine_night`) |
| Vendors stand behind the carts; inside donut stand and kiosk behind the open window | 🔶 | `test_vendors_behind_the_counter` checks positions; visibility only in the browser screenshots `vendor_*` |
| Food effects on hunger, fatigue, joy (hot dog, fries, coffee) | ✅ | `test_food_effects_on_needs` |
| Closed stand: prompt "(geschlossen)", toast, no menu | ✅ | `test_closed_stand` |
| Not enough money: toast, nothing bought | ✅ | `test_not_enough_money` |
| Duck bread from the kiosk (+5) | ✅ | `test_duck_bread_from_kiosk` |
| Water gives a deposit bottle; kiosk takes it back (25 ct) | ✅ | `test_water_gives_deposit_bottle_and_kiosk_takes_it_back` |
| Balloon and newspaper are held | ✅ | `test_balloon_and_newspaper_are_held` |
| Feinschmecker (5 snacks) | ✅ | `test_gourmet_achievement` |
| Zuckerschock (5 donuts in a row, coffee resets) | ✅ | `test_sugar_rush` |
| Dog begs at the hot dog stand | ✅ | `test_dog_begs_at_hotdog_stand` |
| Begging cooldown "Du schon wieder? Nein!" | ⬜ | Beg twice without resetting `_beg_cooldown`, check `vendor.last_said` |
| Stands close after working hours | ✅ | `world::test_stands_close_at_night` |
| Stands open on time: a strolling vendor goes to the stand when work starts | ✅ | `test_stand_opens_on_time_after_a_stroll` |
| After a night on a bench every stand opens by its start hour (vendors come early, at the gate near the stand, no trip to eat right before work) | ✅ | `test_stands_open_after_a_night` |
| Vendor adverts when a human is near | ⬜ | Stand near an open stand for 45 s, check `vendor.last_said` in `Shop.SHOPS[id]["ads"]` |
| Nussi steals a donut from a seated player | ⬜ | Buy donut, sit on a bench near Nussi's tree, wait; check toast "Nussi hat dein Essen geklaut!" and no hunger effect |
| HUD money label | ✅ | `screens::test_hud_shows_money_and_clock` |

## 4. Characters, switching, special actions — `characters.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Q opens the switch menu, choose a character, confirm "Zu … wechseln?" | ✅ | `test_switch_with_key_and_menu` |
| Cancel the menu; "Abbrechen" in the question and Enter there (focus) keep the character; nobody near → toast | ✅ | `test_switch_menu_cancel_and_nobody_near` |
| Switch by talking ("Zu … wechseln"), asks first too | ✅ | `test_switch_by_talking` |
| Touch button "Wechseln" (top bar; no thumb button any more) | ✅ | `test_touch_switch_button` |
| Verwandlungskünstler (10 characters) | 🔶 | `test_shape_shifter_achievement` switches via `player.control()`; the menu path is tested above |
| Human waves, neighbour waves back | ✅ | `test_human_waves_and_neighbour_waves_back` |
| Dog barks, cat and pigeon flee | ✅ | `test_dog_bark_scares_cat_and_pigeon` |
| Cat grooms; pounces on mice; Katz und Maus | ✅ | `test_cat_and_mouse_achievement` |
| Squirrel climbs a tree, F climbs down; Kletterass | ✅ | `test_squirrel_climbs_trees` |
| Squirrel: no tree → toast | ✅ | `test_squirrel_climbs_trees` (first press) |
| Duck, duckling, goose, mouse, pigeon, hedgehog, fox specials | ✅ | `test_duck_goose_mouse_pigeon_hedgehog_fox_specials` |
| Dance (R); Regentänzer in the rain | ✅ | `test_dance_and_rain_dancer` |
| Dog rolls on R | ✅ | `test_dog_rolls_on_emote` |
| F while the squirrel is still climbing up is ignored | ⬜ | Decide whether it should climb down; today only works at the top |
| Talk to every character of the park, the Oststadt and the Westpark: the options of all quest modules and minigames build without script errors | 🔶 | `test_talk_to_everybody` (calls `Conversations.talk` for each; talking by input is tested per quest) |
| Controlling a vendor closes the stand; controlling a host disables the game | ✅ | `test_playing_a_vendor_or_host` (switch menu, spot prompt "… ist nicht da", no start) |
| People walk slower right next to the player (half speed at 1 m, own pace from 3 m) | 🔶 | `test_people_slow_down_near_the_player` (compares `current_speed()`) |
| Spoken to while walking, a person stops, faces the player during the talk and goes on afterwards | ✅ | `test_talked_to_person_stops_and_faces_the_player` |
| People look friendly and round: smooth shading, big eyes, round hands, a mouth that stands out on every skin tone | 🔶 | `test_people_are_smooth_and_friendly` (normals, hands, mouth colour); visual: `scripts/web_test.sh people_faces people_kemal people1` |

## 5. Minigames

Reach tests for all games: `minigames_reach.gd` (spot + Aktion for boule, minigolf, shell, ttt,
ducks, bottles; talking for frisbee, photo, shell; fees 2 € for minigolf and shell; no start
without money; "(… ist nicht da)" when the host is away).

All games are played by `Scenario.play_game`: the bots of `tests/game_players.gd` decide from what the screen
shows, with a person's delay (doc/minigames.md). The rules every game keeps to (no text calls out the moment,
short hints without keys, every sound clean, the ring shown is where the ball lies) are unit tests:
`tests/unit/test_minigames.gd`. What a game looks like: `scripts/gallery.py film <id>`.

### 5.1 Boule — `boule.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Start at the court / via Jacques | ✅ | `test_reach_by_walking_to_the_court`, `test_reach_by_talking_to_jacques` |
| Dragging and keys turn the throw | ✅ | `test_aim_by_dragging_and_keys` |
| Held, a ring wanders over the ground; let go, the boule comes to rest there; a mere tap throws nothing | ✅ | `test_boule_stops_at_the_ring` |
| Passers-by stay out of the picture and are back afterwards | ✅ | `test_court_is_kept_clear` |
| Full game (six boules, petanque turn order), result, money on a win | ✅ | `test_full_game` |
| Esc quits | ✅ | `test_quit_with_pause` |
| Jacques sometimes shoots at the player's ball | ⬜ | Seed + many AI throws, check a player ball moved |
| Boule-König (3 wins) | ⬜ | 🔶 possible: `GameState.add_stat("boule_wins")` ×3 |

### 5.2 Minigolf — `mg_minigolf.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Dragging and keys turn the putter | ✅ | `test_aim_by_dragging_and_keys` |
| The ring runs up the lane, off the walls too; the ball stops where it was | ✅ | `test_ball_stops_at_the_ring` |
| A mere tap is no stroke | ✅ | `test_tap_does_not_count` |
| A slow ball drops, a fast one runs over the cup | ✅ | `test_cup_catches_slow_balls` |
| The windmill's sails stop the ball where they are seen | ✅ | `test_windmill_sails` |
| Water: one stroke more, the ball back | ✅ | `test_water_costs_a_stroke` |
| Full round of six lanes, result | ✅ | `test_full_round` |
| Hole-in-one counts (Ass!); under par: money and Minigolf-Profi | 🔶 | `test_hole_in_one_counts`, `test_under_par_pays_and_unlocks_pro` (state set) |

### 5.3 Hütchenspiel — `mg_shell.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Nut shown, then Harry's hands push the cups | ✅ | `test_shows_nut_then_shuffles` |
| Pick with keys 1–3, right cup wins 4 € | ✅ | `test_right_pick_with_key_wins` |
| Pick with the arrow keys and Aktion, wrong cup loses, streak reset | ✅ | `test_wrong_pick_with_arrow_keys_loses` |
| Pick by clicking a cup | ✅ | `test_pick_by_clicking_the_cup` |
| Adlerauge (3 wins in a row) | ✅ | `test_eagle_eye_after_three_wins` |
| No picking while shuffling | ✅ | `test_no_pick_while_shuffling` |

### 5.4 Tic-Tac-Toe — `mg_ttt.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Key places a cross (numpad layout), Boris answers, occupied cells ignored | ✅ | `test_key_places_cross_and_boris_answers` |
| Click on the board; arrow keys and Aktion | ✅ | `test_click_on_board`, `test_arrow_keys` |
| Win: 4 €, Großmeister; draw: 1 € | 🔶 | `test_win_pays_four_euro`, `test_draw` start one move before |
| Full game with keys; Esc quits | ✅ | `test_full_game_with_keys`, `test_quit_with_pause` |
| Boris wins | ⬜ | Board where Boris wins next, player move elsewhere |

### 5.5 Futterchaos — `mg_ducks.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| A tap on the water throws the bread there | ✅ | `test_tap_throws_there` |
| Hungry ducks (bread in their bubble) that get a piece are full: +1 | ✅ | `test_feeding_hungry_ducks_scores` |
| Gustav the goose gets a piece: one away | ✅ | `test_goose_takes_one_away` |
| Time runs out: result, money 20 ct per duck, best score | 🔶 | `test_time_runs_out` sets `time_left`/`score` |
| Own bread stays untouched | ✅ | `test_bread_inventory_untouched` |
| Futterchaos achievement (15) | ⬜ | `m.score = 15`, let time run out |

### 5.6 Pfandjagd — `mg_bottles.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| 14 bottles spawn, free walking; "Pfandflasche aufheben", return at the machine, 25 ct each | ✅ | `test_collect_and_return_bottles` |
| Most bottles stand by benches; for each one returned another appears; a ring before the machine while bottles are in the bag | ✅ | `test_bottles_by_benches_and_more_of_them` |
| Bottles flash in the sun, to be seen from 30 m | 🔶 | film `bottles` (no effects headless) |
| The camera stays out of the kiosk beside the machine | ✅ | `test_camera_stays_out_of_the_kiosk` |
| Esc opens the pause menu, game keeps running | ✅ | `test_esc_pauses_instead_of_quitting` |
| "Beenden" button; time up → result | ✅ | `test_beenden_button_and_timeout` |
| 10+ bottles: 1 € bonus; Pfandkönig (50) | ⬜ | Return 10 in the game (`add_item("empty_bottle", 10)` + machine), check bonus; 50 via machine |
| Litter appears near benches over the day, gardener Kalle collects it | ⬜ | Simulation: count `world.bottles` over game hours |

### 5.7 Frisbee — `mg_frisbee.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Held, the ring runs out; let go, the disc flies there and Balu catches it | ✅ | `test_throw_and_balu_catches` |
| Too far away from Balu: it lands in the grass | ✅ | `test_too_far_away_from_balu` |
| Five throws end the game, catches saved | ✅ | `test_five_throws_end_the_game` |
| Play as Balu: Lukas throws, run to the disc, catch | 🔶 | `test_play_as_balu_and_catch` runs with `go_to` instead of the stick |
| Frisbee-Profi (5 catches) | ⬜ | As Balu, catch all five |

### 5.8 Foto für Peggy — `mg_photo.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Look around by dragging and keys, zoom, shoot, busy while the print is shown | ✅ | `test_look_zoom_and_shoot` |
| Peggy whole, the landmark on it and a smile: perfect | ✅ | `test_perfect_photo` |
| The print says what was missing; three photos end the game, money ≥ 1 € | ✅ | `test_three_photos_end_the_game` |
| A second game with Peggy works | ✅ | `test_play_twice` (regression) |
| The print's picture | ⬜ | Only with rendering: `scripts/gallery.py film photo`; headless uses a blank image |

### 5.9 Axtwerfen, Holzhacken, Stellwerk (Nordwald) — `mg_forest.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Axe throwing: the axe flies at the chalk line; thrown a little before the target swings there it sticks; five throws, faster each time, 30 points to win | ✅ | `test_axe_throw_full_game` |
| Thrown while the target is far out: into the wall | ✅ | `test_axe_miss_scores_nothing` |
| Wood chopping duel: as high as the log needs, beat Holger, firewood into the bag, halves pile up | ✅ | `test_chop_duel` |
| A blow from low down sticks, the next finishes it; a tap does nothing | ✅ | `test_chop_weak_blow` |
| Switchman: ore and gems to the furnace, rock to the dump, 15 right wins (Thrain's job) | ✅ | `test_switchman` |
| Three wrong carts end the shift; left and right set the switch directly | ✅ | `test_switch_mistakes_end_shift` |
| Start spots at the target, the block and the signal box; fee 1 € for axe throwing | ✅ | `test_reach_forest_games` |
| Layout on all screens | ✅ | `layout::test_mg_axes`, `test_mg_chopping`, `test_mg_switch`; screenshots `mg_axes`, `mg_chopping`, `mg_switch` |

### 5.10 Taxi, tow truck, parking, petrol pump (Oststadt) — `mg_city.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Taxi: get into a taxi at the taxi company, start a shift, four fares, paid by way and time; Tanja on the radio (panel and voice), the fare talks from the back seat with a crowd voice („Zur Lindenstraße, bitte!“), Tanja's last word in the result | 🔶 | `test_taxi_shift_from_the_taxi_company` (getting in played; the car is placed at each stop) |
| Driving jobs go with their vehicle: a taxi shift starts anywhere in a taxi, whatever Tanja does (at home); "Aktion" starts it, getting out moves to the other button; a spot of its own (drive-in counter) wins over it; the host keeps their day | ✅ | `test_taxi_shift_anywhere_without_tanja`, `test_drive_in_before_the_taxi_shift` |
| Fares, deliveries and other targets at a house are only given where a street runs past it (some houses on the town's edge look down a street that ends before them) | ✅ | `test_fares_wait_by_a_road` |
| Taxi only in a taxi; getting out ends the shift; fare and tip | ✅ | `test_taxi_only_in_a_taxi`, `test_taxi_ends_when_getting_out`, `test_taxi_fare_and_tip` |
| Tow truck: start in the tow truck, hook a broken car, tow it, unhook in the yard, three cars; Kurt on the radio | 🔶 | `test_tow_three_cars` (truck placed at the car and in the yard; towing a stretch is driven) |
| Parking practice: Friedrich puts you into the driving school car, three boxes, stars | 🔶 | `test_parking_by_talking_to_friedrich` (car placed in the boxes), `test_parking_forward_by_driving` (driven), `test_parking_rating` |
| Petrol pump: the petrol rises to the mark, fill up to the cent, three rounds, Toni pays; not letting go overflows; only with Toni at his station (25 m) | ✅ | `test_fuel_game_at_the_pump`, `test_fuel_overflows`, `test_fuel_points`, `test_fuel_game_needs_toni_at_the_station` |
| The games are in the notebook | ✅ | `test_city_games_in_the_notebook` |
| Navigation: the route along the streets (crossings, U-turn, out of a lot by its driveway) and the next turn | ✅ | `test_route_along_the_streets` |
| Navigation arrow on the road in front of the car in driving jobs: following only the arrow (real input) reaches the fare; the panel shows metres and the next turn; it goes with the job | ✅ | `test_arrow_leads_to_the_target` (traffic moved aside) |
| The arrow lies in the car's lane; half a block before a turn it runs to the crossing and bends into the cross street's lane ("straight on, then right"); facing away it is a U | ✅ | `test_arrow_bends_before_a_turn` |
| Into the Kastanienallee the arrow bends into the outer lane after a right turn, the inner one after a left turn | ✅ | `test_arrow_into_the_allee_lanes` |
| Job views look right (light pillar, arrow, panels) | ⬜ | `test_taxi_shift…` / `test_arrow…` / `test_parking…` / `test_fuel…` shots (layout); visual: `scripts/web_test.sh drive_arrow scenario:mg_city` |

### 5.11 Driving test, car wash, delivery, karts, ice cream van, garbage, crane, rally (Oststadt) — `mg_city2.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Driving test: Friedrich, the route checkpoint by checkpoint (along the Südring, north on the Kastanienallee's inner lane, left into the Nordstraße), the licence | 🔶 | `test_driving_test_passed` (car placed at the checkpoints) |
| Driving test: speeding in the 30 zone is an error | ✅ | `test_driving_test_speeding_is_an_error` |
| Car wash: every part shows what it needs (mud: foam, foam: brushes, wet: wax), twelve steps in time make it blitzblank and free; the wrong one costs time only | ✅ | `test_car_wash`, `test_car_wash_wrong_button` |
| Delivery: in the van without an order the prompt sends you to Bodo; on foot Bodo hands out the orders ("Lieferaufträge übernehmen", toast where the van is), getting into the van starts them; three orders, warm bonus; Bodo on the radio | 🔶 | `test_delivery_three_orders` (van placed at the addresses) |
| Kart race: grid, countdown, three laps, place | 🔶 | `test_kart_race_win` (the player's kart placed along the track); AI karts drive: `test_ai_karts_drive_the_track` |
| Ice cream van: stop in a residential street, jingle, children come and ask, the right flavour | ✅ | `test_ice_cream_van` (van placed in the street) |
| Garbage collection: eight bins, stop beside each, the arm lifts it | 🔶 | `test_garbage_round` (truck placed at the bins) |
| Scrapyard crane: move with the keys, grab, stack; off the stack it tumbles | 🔶 | `test_crane_stacks_wrecks` (keys tested, then the magnet placed), `test_crane_off_the_stack_tumbles` |
| Oldtimer rally: ask Egon first, getting into the oldtimer starts it; riddles (15 places, five of them east of the Kastanienallee) read out by Egon on the radio, photo stops, time (fast: 5 minutes); the driver is seen in the open car | 🔶 | `test_oldtimer_rally` (car placed at the places) |
| All in the notebook | ✅ | `test_more_games_in_the_notebook` |
| Look right | ⬜ | `scripts/web_test.sh mg_crane mg_karts mg_parking` and `scenario:mg_city2` |

## 6. Quests and jobs — `quests.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Dog walk: accept at Mia, walk to the dog meadow, dog plays, bring it back, 4 € | ✅ | `test_dog_walk` |
| Switching character cancels the walk, dog back to Mia | ✅ | `test_dog_walk_cancelled_by_switching` |
| Only humans get the job | ✅ | `test_dog_walk_only_for_humans` |
| Gassi-Profi (5 walks) | 🔶 | `test_dog_walker_achievement` adds the stat |
| Mime gets stuck (hourly, 50 %), hint from Pierre, key from Lena, free him | ✅ | `test_mime_quest` |
| Troll riddle at night: right answer → Brückenrätsel, no more riddles | ✅ | `test_troll_riddle_right` |
| Wrong answer blocks the rest of the night | ✅ | `test_troll_riddle_wrong_blocks_the_day` |
| Notebook: the running quest is the first row, highlighted | ✅ | `test_running_quest_on_top_of_the_notebook` |
| Task board shows each quest step ("Bring … zurück zu Mia") | ⬜ | Open J in each walk state, check the row text |
| Gold ring under a quest giver with an open quest, only near (< 18 m), none while the job runs | ✅ | `test_marker_on_quest_giver` (screenshot `ring_mia`) |
| Gold ring under Pierre and Lena (mime stuck) and troll Bruno (riddle open) | ✅ | `test_markers_on_mime_quest_and_troll` |
| Gold ring at unfound garden gnomes, gone once found | ✅ | `test_marker_on_gnome_until_found` |
| Blue ring at minigames whose notebook goal is open | ✅ | `test_marker_on_minigame_until_done` |
| A driving job's blue ring lies under its vehicle (as big as the vehicle, moves with it, not under the one the player drives); an order job rings its host until the order is taken, then the vehicle | ✅ | `mg_city2.gd::test_job_rings_under_the_vehicles` (screenshot `ring_taxi`) |

## 7. Secrets and easter eggs — `secrets.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| 7 garden gnomes, walk to each, Zwergenjäger | ✅ | `test_find_all_gnomes_by_walking` |
| Gnome found twice → "schon gefunden" | ✅ | `test_gnome_found_twice` |
| Wishing fountain (20 ct, stat, Wunschbrunnen) | ✅ | `test_wishing_fountain` |
| Fountain without money | ✅ | `test_wishing_fountain_without_money` |
| Animals look into the fountain | ✅ | `test_animal_looks_into_fountain` |
| Wish outcomes: sun, confetti, 2 €, pigeons, quack | ⬜ | Seed per outcome, check weather / money / pigeons' state |
| Pet the duck statue 5× → duck hats, Quak! | ✅ | `test_pet_duck_statue_five_times` |
| Type "quak" → hats on, again → off | ✅ | `test_type_quak` |
| Nessie in fog, seen from the shore | ✅ | `test_nessie_in_fog` |
| No Nessie on a sunny day | ✅ | `test_no_nessie_on_a_sunny_day` |
| Nessie at night 23:00–04:30 | ⬜ | Like the fog test at 23:30 |
| UFO at 00:30, looking up over the great meadow | ✅ | `test_ufo_at_night` |
| Nussi's stash: walk there, "Astloch untersuchen", Diebesgut | ✅ | `test_nussi_stash` |
| Bench plaques | ✅ | `test_bench_plaque` |
| Info boards open the map | ✅ | `test_info_board_opens_map` |
| Nachteule at midnight | ✅ | `test_night_owl_at_midnight` |
| Vier Jahreszeiten | 🔶 | `test_all_seasons` calls `Clock.set_season` (a real year is 12 game days) |
| Sparschwein (50 €) | 🔶 | `test_saver` adds money directly |
| Bankdrücker (25 benches) | ✅ | `test_bench_presser` (teleport to each bench, Aktion) |

## 8. Achievements (105)

| Achievement | Status | Where |
|---|---|---|
| Entenflüsterer (20 ducks fed) | ⬜ | Buy bread, "Brot zuwerfen" at a duck 5×, check `ducks_fed`; rest via stat |
| Zuckerschock | ✅ | `shops::test_sugar_rush` |
| Bankdrücker | ✅ | `secrets::test_bench_presser` |
| Boule-König | ⬜ | see 5.1 |
| Ass! | 🔶 | `mg_minigolf::test_hole_in_one_counts` |
| Minigolf-Profi | 🔶 | `mg_minigolf::test_under_par_pays_and_unlocks_pro` |
| Adlerauge | ✅ | `mg_shell::test_eagle_eye_after_three_wins` |
| Frisbee-Profi | ⬜ | see 5.7 |
| Starfotograf | ⬜ | see 5.8 |
| Pfandkönig | ⬜ | see 5.6 |
| Gassi-Profi | 🔶 | `quests::test_dog_walker_achievement` |
| Futterchaos | ⬜ | see 5.5 |
| Großmeister | 🔶 | `mg_ttt::test_win_pays_four_euro` |
| Verwandlungskünstler | 🔶 | `characters::test_shape_shifter_achievement` |
| Nachteule | ✅ | `secrets::test_night_owl_at_midnight` |
| Regentänzer | ✅ | `characters::test_dance_and_rain_dancer` |
| Vier Jahreszeiten | 🔶 | `secrets::test_all_seasons` |
| Sparschwein | 🔶 | `secrets::test_saver` |
| Katz und Maus | ✅ | `characters::test_cat_and_mouse_achievement` |
| Kletterass | ✅ | `characters::test_squirrel_climbs_trees` |
| Feinschmecker | ✅ | `shops::test_gourmet_achievement` |
| Zwergenjäger | ✅ | `secrets::test_find_all_gnomes_by_walking` |
| Unsichtbare Hilfe | ✅ | `quests::test_mime_quest` |
| Seeungeheuer! | ✅ | `secrets::test_nessie_in_fog` |
| Brückenrätsel | ✅ | `quests::test_troll_riddle_right` |
| Wunschbrunnen | ✅ | `secrets::test_wishing_fountain` |
| Diebesgut | ✅ | `secrets::test_nussi_stash` |
| Unheimliche Begegnung | ✅ | `secrets::test_ufo_at_night` |
| Quak! | ✅ | `secrets::test_pet_duck_statue_five_times` |
| Holzfäller, Glück auf!, Petri Heil, Handwerker, Händler, Ehrenzwerg (Nordwald) | 🔶 | `gathering::test_nordwald_achievements` (counters; felling, mining, fishing, crafting, trading and the dwarf jobs are played for real in `gathering`, `crafting`, `forest_people`); gems counted: `gathering::test_gem_counts` |
| Fettnäpfchen | ✅ | `forest_people::test_gnome_insult` |
| Familienessen, Popcornkino | ✅ | `drive_ins::test_family_order_memory_game`, `drive_ins::test_film_in_the_evening` (stats; unlock by the stat target) |
| Taxifahrer, Gelber Engel, Einparkprofi, Punktlandung | 🔶 | stats counted in `mg_city` (10 fares / 5 cars need several shifts) |
| Führerschein, Blitzblank, Heiße Ware, Kartchampion, Eiskönig, Saubere Stadt, Kranführer, Rallye-Ass | 🔶 | stats counted in `mg_city2` (licence, perfect wash, rally within 5 minutes unlock there; the others need several rounds) |
| Autonarr (5 kinds of car), Rotlichtsünder | 🔶 | `cars_driven` set by `PlayerController.enter_car`; `city_people::test_petra_sees_a_red_light` counts `red_lights` |
| Oasen-Entdecker, Zuckerschock 2.0 (Westpark) | ✅ | `fair_people::test_oases_rest_faster`, `fair_people::test_food_stands` |
| Karussell-Profi (Westpark) | 🔶 | `fair_rides::test_closed_card_and_profi` (counter; the rides themselves are played in `fair_rides`) |
| Stempelpass voll (Westpark) | ⬜ | All 16 stamps: play every ride, booth and a machine once (`FairPass.STAMPS`) |
| Highscore-König (Westpark) | ✅ | `fair_arcade::test_highscore_king_and_layout` |
| Der verschwundene Assistent, Geisterstunde, Zauberlehrling, Teddy-Retter; hidden: Goldene Ente, Goldene Gondel, Vogelschwarm, Retro-Code, Hinterzimmer (Westpark) | ✅ | `fair_stories.gd` (one test each) |
| Maulwurf-Jäger, Dosenkönig, Hauptgewinn (Westpark) | 🔶 | `fair_booths::test_whack_a_mole` (counter), `test_can_king_and_miss`, `test_lots_and_prizes` |
| Goldener Maulwurf (hidden) | ⬜ | Rare (2.5 % per mole); `WhackAMole.whack` sets `golden_mole` |
| Spielplatz-Profi, Spielplatzbande, Bis in den Himmel; hidden: König Bruno (playground) | ✅ | `playground::test_slide_climb_jump_and_balance`, `test_the_gangs_wishes`, `test_swing_duel`, `test_brunos_chest` |
| Möwenbucht: Leinen los!, Kapitän, Petri Heil an der Küste; hidden: Ein Paar Gummistiefel | ✅ | `coast_stories::test_achievements` |
| Möwenbucht: Robbenfotograf, Flaschenpost, Leuchtfeuer | ✅ | `coast_stories::test_seal_photo`, `test_message_in_a_bottle`, `test_beacon` |
| Möwenbucht: Hummer!, Bernsteinjäger, Tretboot-Champion, Flitzpiepe, Sandburgbaumeister, Volleyball-Ass, Möwenschreck, Angelkönig, Leuchtturmblick | 🔶 | their stats are written by the games and catches (`coast_games.gd`, `coast_beach.gd`); unlocking by stat as all the others |
| Achievement popup and reward money | ⬜ | Unlock one, check `UI._achievement` visible and money + reward |

## 9. Screens and menus — `screens.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| M opens/closes the map, Esc closes it (no pause) | ✅ | `test_map_opens_and_closes_with_m` |
| HUD button "Karte", "Schließen" | ✅ | `test_map_hud_button` |
| Click on the map walks there | ✅ | `test_map_click_walks_there` |
| Click on an unreachable map point → "Da kommt … nicht hin." | ⬜ | Click the pond centre on the map as a human |
| Notebook (J): tabs, achievement count, tasks | ✅ | `test_notebook_tabs` |
| Done task marked "geschafft" | ✅ | `test_notebook_marks_done_task` |
| "Parkbewohner" tab (click): everybody, what they do, played ones marked | ✅ | `test_notebook_residents_tab` |
| Notebook opens on the player's area and the open tasks; area chips with counts (Überall with a header per area), Offen/Erledigt/Alle; every task has an area | ✅ | `test_notebook_filters_by_area_and_done` |
| Notebook lists scroll with a finger (rows let the drag through) | ✅ | `test_notebook_scrolls_by_touch` (also in the phone browser: `scripts/web_test.sh scenario:screens:test_notebook_scrolls_by_touch`) |
| Pause (Esc): time stops, Weiterspielen | ✅ | `test_pause_menu_stops_time` |
| Save from the pause menu, load restores money, stats, character | ✅ | `test_save_from_pause_menu_and_load` |
| Settings: quality buttons, back | ✅ | `test_settings_quality_and_back` |
| Settings: volume (no sound at 0), music, voices ("Stimmen"), camera sensitivity sliders by mouse | ✅ | `test_settings_sliders` |
| Settings: performance overlay (FPS, frame and script time, draw calls, triangles, active actors), layout on all screens | ✅ | `performance::test_performance_overlay` |
| Help screen | ✅ | `test_help_screen` |
| "Neues Spiel" from the pause menu asks; "Nein" goes back to the pause menu | ✅ | `test_new_game_from_pause_menu_asks` |
| "Neues Spiel" → "Ja" (save deleted, scene reloaded) | ⬜ | The reload frees the scenario runner (a child of `Game`) and starts the dev options again: needs a runner outside the scene |
| Title: new game, starter choice, welcome toast; game input blocked; it starts like the very first game even after a save was loaded for the title (9:00 on day 1, 5 €, empty bags, fresh needs) | ✅ | `test_title_new_game_with_starter` |
| Title: continue with the saved character | ✅ | `test_title_continue` |
| Many toasts at once (regression: froze the game) | ✅ | `test_many_toasts_at_once` |
| HUD: clock, money, toast | ✅ | `test_hud_shows_money_and_clock` |
| HUD need bars (`NeedBar`: gradient fill, gloss) with trend arrows on the bar pointing the way the fill moves | ✅ | `driving::test_driving_tires_and_a_stop_rests` (fatigue bar trending down); screenshots `sit`, `driving/car_rest` |
| Autosave every 60 s | 🔶 | `test_autosave_every_minute` (the timer starts at 55 s instead of waiting a minute) |
| Needs and inventory survive save/load | 🔶 | `test_needs_and_bag_survive_loading` (`load_game` + `load_state` as at start-up; a restart can't run in a scenario) |
| Android download button (web only) | ⬜ | Web only; screenshot preset `title` |

## 10. Needs, time, weather, seasons — `world.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Hunger rises, joy decays over time | ✅ | `test_hunger_and_fatigue_rise_over_time` |
| Very hungry → slower (the player; NPCs keep their pace: `workdays.gd`) | ✅ | `test_very_hungry_is_slower` |
| Hint toasts: hungry, tired, sad | ✅ | `test_hint_when_hungry`, `test_hint_when_tired_and_sad` |
| People go home at night | ✅ | `test_people_go_home_at_night` |
| At home (off the map) everybody is fed, rested and cheerful at once; the bridge troll too while he is away by day | ✅ | `test_rested_at_home_at_once` |
| Midnight (also a skipped night): animals still in the park are rested, the controlled character is not | ✅ | `test_animals_rested_at_midnight` |
| Stands close at night | ✅ | `test_stands_close_at_night` |
| Rain: people look for shelter | ✅ | `test_rain_sends_people_to_shelter` |
| Frozen pond in winter, ducks stand on the ice | ✅ | `test_frozen_pond_in_winter` |
| Street lamps at night | ✅ | `test_lamps_light_up_at_night` |
| Sad smileys above sad characters | ⬜ | joy 10, wait 12 s, check a "sad" emote on the rig |
| Storm: lightning, thunder (`Sound`), louder wind | ✅ | `test_storm_lightning_and_thunder` |
| Night animals: owl, hedgehog, fox appear; squirrels go to their dreys | ✅ | `test_night_animals` |
| Seasonal decorations | ✅ | `graphics.gd::test_seasonal_decorations` |
| Bridge ends rest on the ground over the whole width, no step from path to bridge; walk over the Holzsteg | ✅ | `test_bridge_ends_on_ground` (visual: `web_test.sh bridge bridge_wood bridge_duck`) |
| Smooth path edges: cells under the path strips drawn as grass, yards keep gravel | ✅ | `test_smooth_path_edges` (visual: `web_test.sh path_edges`) |
| Main paths lie over side paths, side paths over trails (park, Nordwald, Ritterburg, Kirmes): a trail ends under the paving instead of cutting through it (`TerrainBuilder.path_lifts`) | ✅ | `burg.gd::test_main_paths_over_trails` (all areas; fails with the old order) (visual: `web_test.sh path_cross path_cross_burg path_cross_fair`) |
| Surface patterns: pavers on main paths, gravel, forest earth, curb joints, planks, cobbles and masonry on bridges, stone rings on plazas, paved sidewalks, asphalt; bark and leaves of a tree on one surface, far trees much lighter; pattern follows the path | ✅ | `test_surface_patterns` (visual: `web_test.sh path_edges path_gravel path_trail bridge_wood bridge_duck plaza sidewalk trees_close`) |
| Weather changes over time | ⬜ | Short `weather_minutes_left`, check `weather_changed` |

## 10a. Nordwald — `nordwald.gd`

The forest north of the park (plan and phases: `doc/nordwald.md`).

| Feature | Status | Test / how to test |
|---|---|---|
| Walk from the park through the Waldtor to the lumber camp | ✅ | `test_walk_through_waldtor_to_lumber_camp` (tap-to-walk pathfinding) |
| Paths to the forest pond and the quarry | ✅ | `test_walk_to_quarry_and_pond` |
| The dwarves' mountain and the outer fence block walking | ✅ | `test_mountain_and_fence_block` (walks north with the keys) |
| Map opens on the view the player is in; tap on the forest map walks there; switch to the city park | ✅ | `test_forest_gate_open_and_map_view` |
| Visitors and park animals stay out of the Nordwald | ✅ | Park trees for park animals: `test_visitors_stay_in_park`; nobody walks into the forest: the simulation (`visitor_in_forest`) |
| Park benches in the Nordwald: beside the forest roads, at the forest pond, in the berry glade, at the orchard; the player sits down (not counted for Bankdrücker), forest people rest on them | ✅ | `test_forest_benches` (visual: `web_test.sh forest_bench_glade forest_bench_pond forest_bench_road`) |
| Buildings: lumber camp, sawmill, Waldschänke, Zwergenkontor, mine with rails and carts, Stellwerk, quarry walls | ⬜ | Visual: `scripts/web_test.sh forest_overview forest_camp forest_inn forest_sawmill forest_dwarves forest_night` |

## 10b. Bag and storage chest — `bag.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Bag opens with I and with the HUD button "Rucksack", closes with I; slots shown | ✅ | `test_open_with_key_and_button` |
| Nothing selected: the character's traits (Gehtempo, Renntempo, how fast hunger, fatigue and mood change as ×factors, swimming, needs right now, a running Lauftrank); a tapped item hides them | ✅ | `test_character_traits`; screenshot `bag_traits` |
| Tap a tile → details; "Essen" eats from the bag | ✅ | `test_eat_from_bag` |
| Eating twice in a row counts both (the first is finished at once) | ✅ | `test_eat_two_in_a_row` |
| "Wegwerfen" | ✅ | `test_throw_away` |
| 12 slots, stacks per item; a full bag refuses what the player takes and says so; dwarf bag gives 18 | ✅ | `test_bag_full` |
| Overfull bag (results always go in): the player can't walk or tap-walk, toast says why, HUD and bag show "übervoll"; throwing away frees them | ✅ | `test_overfull_bag_holds_the_player`; screenshot `bag_overfull` |
| Herb pouch: it and herbs and berries take no bag slots, a full bag still takes them (any amount), own green slots below the bag (pouch first, always one free), tapping a pouch tile shows it | ✅ | `test_herb_pouch`; screenshot `bag_pouch` |
| Storage chest at the lumber camp: one tap moves one slot (one stack, e.g. 20 logs or 1 rod) in or out | ✅ | `test_storage_chest` (walks up, Action, taps tiles) |
| The bag is the player's: it goes with every switch, the new character's things are added, the old one keeps nothing | ✅ | `test_bag_goes_along` |
| Switching into an overfull bag: the question warns, then overfull | ✅ | `test_switch_into_an_overfull_bag` |
| Saves of version 2 (a bag per character): the last played character's bag becomes the player's | ✅ | unit `test_save.gd::test_migrate_version_2` |
| Bag and chest are saved | ✅ | `test_bag_saved` |
| Item icons and layout on all screens | ✅ | `layout::test_bag_and_chest`; screenshots `bag`, `bag_touch`, `hud_items` |
| Item registry matches food effects; slot arithmetic | ✅ | unit `test_items.gd` |

## 10c. Gathering — `gathering.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Fell a forest tree: needs an axe (prompt says so), chop animation with the axe, logs and twigs, stump left | ✅ | `test_fell_tree_with_axe` |
| Better tools are faster (dwarf axe vs stone axe) and give more | ✅ | `test_better_axe_is_faster` |
| Walking away stops the work | ✅ | `test_walking_away_stops_work` |
| Felled trees grow back after two days | ✅ | `test_tree_regrows` |
| Mine quarry boulders with a pickaxe; ore and gems by luck and tier | ✅ | `test_mine_rock_and_luck` |
| By hand: twigs, field stones, berries, ceps, apples | ✅ | `test_gather_by_hand` |
| Fishing: cast, too early loses it, a bite, reel in | ✅ | `test_fishing` |
| Secret cherry trees in the city park: no hint without an axe, cherry wood | ✅ | `test_secret_cherry_tree` |
| Full bag and too tired stop work | ✅ | `test_full_bag_and_tired` |
| A haul bigger than the room left goes in: overfull | ✅ | `test_haul_into_an_overfull_bag` |
| Felled/picked state is saved | ✅ | `test_gather_state_saved` |
| Spots look right (berries, apples, boulders) | ⬜ | Visual: `scripts/web_test.sh gather_glade gather_orchard gather_quarry` |

## 10d. Crafting — `crafting.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Workbench: recipes with have/need, disabled while something is missing, makes the stone axe | ✅ | `test_workbench_stone_axe` |
| Campfire: grilled trout, mushroom pan | ✅ | `test_campfire_cooking` |
| The whole loop: twigs and stones by hand → stone axe → fell a tree → board | ✅ | `test_first_axe_loop` |
| No room for the result → nothing is used up | ✅ | `test_no_room_for_result` |
| Screens on all screen sizes | ✅ | `layout::test_workbench_and_campfire`, `layout::test_gathering_prompt`; screenshot `craft` |

## 10e. People of the Nordwald, traders, dwarf jobs — `forest_people.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Sawmill buys wood ("Alles verkaufen" and single items) at the item value | ✅ | `test_sawmill_buys_wood` |
| Lumber camp sells the stone axe into the bag | ✅ | `test_buy_axe_at_lumber_camp` |
| Farm shop buys food and goods, the dwarves buy stone, ore and gems | ✅ | `test_farm_shop_and_dwarf_office` |
| Offering the dwarves a stone gnome | ✅ | `test_gnome_insult` |
| Waldschänke: hot meal, room for the night (sleeps to sunrise) | ✅ | `test_inn_meal_and_room` |
| Campfire logs: rest faster and cheer up | ✅ | `test_campfire_rest` |
| Grimbart's job (logs and stones → iron pickaxe), notebook entry, then the master test | ✅ | `test_dwarf_quest_props_gives_iron_pickaxe` |
| Brakka (recipe), Nori (dwarf axe), Thrain (dwarf bag after the switchman game) | ✅ | `test_dwarf_quests_rewards` (Thrain's score set directly; the game itself in `mg_forest`) |
| Gold ring at dwarves with a job | ✅ | `test_quest_ring_on_dwarves` |
| Forest people come by the forest gates, the Waldtor or out of the mine, work and stay in the forest | ✅ | The simulation (`visitor_in_forest`, `vendor_away` for the sawmill, dwarf office, inn …); forest stands open on time after a night: `shops::test_stands_open_after_a_night` |
| Forest people and dwarves look right | ⬜ | Visual: `scripts/web_test.sh people_forest people_dwarves forest_farmshop` |

## 10f. Oststadt: town, loader, map — `city.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Walking up to the Osttor loads the town (loading screen), the gate leads into it (all loaded; split: `areas.gd`) | ✅ | `test_town_loads_at_the_east_gate` |
| Houses are low (≤ 10 m), only the towers (church, town hall, fire station) are higher | ✅ | `test_houses_are_low` |
| Twice as wide: the Kastanienallee (two lanes each way, median with trees, lights at its crossings), three streets east of it, Rathausplatz, Feuerwache, Supermarkt, Sportplatz, Rosengarten; on foot from the Marktplatz to the Rathaus on sidewalks | ✅ | `test_kastanienallee_and_the_east` |
| Closed street grid: every road, crossing and driveway reachable by car | ✅ | `test_streets_form_a_closed_grid` |
| Walkers use sidewalks and crosswalks | ✅ | `test_walkers_use_sidewalks` |
| Fence between park/Nordwald and town, open at the Osttor and the forest gate east | ✅ | `test_fence_between_park_and_town` |
| Park and forest people stay out of town | ✅ | `test_park_people_stay_out_of_town` |
| Map: Oststadt Nord/Süd views (520 × 180 m each) with street names | ✅ | `test_map_shows_the_town` |
| Camera never inside a house while driving | ✅ | `test_camera_stays_out_of_houses` |
| Not empty: back gardens, Apfelwiese and Spielplatz (lawn, cobbled paths, benches), street furniture, bus stops with benches, benches along the streets (≥ 60 in town), shops on the Hauptstraße, Parkallee and Nordstraße; lanes and house doors stay free | ✅ | `test_parks_gardens_and_street_furniture` |
| Apples on the Apfelwiese can be picked | ✅ | `test_pick_apples_on_the_apfelwiese` |
| Cars: one car-shader surface (paint, glass, chrome, rubber) plus lights, under 2500 triangles; beyond 45 m a far version (ordinary cars: under 60 % of them) | ✅ | `test_cars_look_right` |
| The town looks right (streets, crosswalks, houses, gardens, parks, lots, cars) | ⬜ | Visual: `scripts/web_test.sh park_east city_overview city_street city_crossing city_market city_petrol city_karting city_scrapyard city_houses city_night city_yards city_orchard city_playground city_shops city_cars city_special_cars city_cars_side city_lots city_lots_cars city_overview_south city_allee city_allee_crossing city_overview_east city_townhall city_east_lots city_rosegarden`; draw calls: `perf_city`, `perf_city_south`, `perf_city_allee` |

## 10g. Driving — `driving.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Get into a parked car ("Einsteigen"), speed in the HUD, get out beside it | ✅ | `test_get_into_a_parked_car` |
| Any standing car can be taken, a moving or locked one not | 🔶 | `test_any_standing_car_but_not_a_moving_one` (speed set directly) |
| Gas, brake, stop | ✅ | `test_drive_forward_and_stop` |
| Steering right; letting go straightens the wheels at once | ✅ | `test_steering_right` |
| Turning circle: cars turn from lane to lane at 30 km/h (≤ 5.5 m), trucks ≤ 9 m | ✅ | unit `test_logic.gd::test_turning_circle` |
| Driving tires and makes hungry; held still 3 s the car is a seat: fatigue recovers, HUD "Pause", gas ends it | ✅ | `test_driving_tires_and_a_stop_rests` |
| The car stops in time before somebody in the way | ✅ | `test_brakes_for_a_pedestrian` (pedestrian kept from jumping aside) |
| People jump aside, the car never touches them | ✅ | `test_pedestrians_jump_aside` |
| Curbs stop the car softly, backing off works | ✅ | `test_curb_stops_softly` |
| The park is car-free | ✅ | `test_cars_stay_out_of_the_park` |
| Bumping into a parked car: soft stop, no overlap, it stays put | ✅ | `test_bump_into_a_car_softly` |
| Arcade: at an acute angle into the curb the car slides along and turns parallel, keeps its speed | ✅ | `test_glancing_the_curb_slides_along` |
| Nose against an obstacle: steering away with gas pivots out, no reversing | ✅ | `test_free_from_the_curb_without_reversing` |
| Brushing a parked car's side: goes on past it, no overlap | ✅ | `test_glancing_a_parked_car` |
| Walkers can't walk into cars | ✅ | `test_walkers_cannot_walk_into_cars` |
| Getting out only when standing | ✅ | `test_get_out_only_when_standing` |
| Horn (Special) | ✅ | `test_horn` |
| Switching characters from the car leaves it parked | ✅ | `test_switch_leaves_the_car` |
| Touch: Gas pedal held with a finger, brake/get out/horn buttons | ✅ | `test_touch_pedals` |
| Driving view looks right | ⬜ | Visual: `scripts/web_test.sh drive_car drive_touch map_city` |

## 10h. Drive-ins — `drive_ins.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Drive-in burger: order at the post, pay and eat at the window | 🔶 | `test_order_and_pick_up` (car moved from post to window directly) |
| Reaching the order post by driving | ✅ | `test_reach_the_order_post_by_driving` |
| In the car: Aktion (E) orders, also a car's length off the post, and waits while rolling; Ansprechen (T) / touch "Aussteigen" gets out; on touch a button named after the spot ("Bestellen") left of the pedals; layout on all screens | ✅ | `test_order_from_the_car_and_get_out_apart` |
| Family order (memory game): all right → tip; wrong → over | ✅ | `test_family_order_memory_game`, `test_family_order_wrong_answer` |
| No order on foot, closed at night | ✅ | `test_no_order_on_foot`, `test_drive_in_closed_at_night` |
| Drive-in cinema: ticket in the evening, park facing the screen, the film from the driver's seat (every reel once), joy rises, the car is back afterwards | 🔶 | `test_film_in_the_evening` (car placed in the bay directly); screenshots `cinema_*` |
| Popcorn during the film (a tub on the dashboard, no second one while there is some); honking is answered with horn and headlights | ✅ | `test_popcorn_during_the_film` |
| The silent film: music in every reel, titles fit into their frame, noises within their reel | ✅ | unit `test_minigames::test_the_silent_film` |
| No film by day; must face the screen | ✅ | `test_no_film_by_day`, `test_must_face_the_screen` |
| Drive-ins look right (poster by day, film on the screen at night) | ⬜ | Visual: `scripts/web_test.sh city_drivein city_cinema`, film `cinema@t22.5` |

## 10i. Traffic — `traffic.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| AI cars drive the lanes for two minutes: all get somewhere, no overlap, never off the road, nobody touched | ✅ | `test_traffic_flows` |
| No car drives into a crossing at red; cars wait at red lights | ✅ | `test_cars_wait_at_red` |
| AI traffic waits behind the player's car | 🔶 | `test_traffic_waits_for_the_player` (AI car placed behind on the lane) |
| AI cars stop for the player on foot (nobody is run over) | ✅ | `test_traffic_stops_for_the_player_on_foot` |
| Take a standing AI car; a new one replaces it | 🔶 | `test_take_a_standing_ai_car` (the AI car is held still) |
| Kastanienallee: two lanes each way; inner lane straight on or left, outer straight on or right, a turn in ends in the nearest lane; two cars side by side drive through a crossing without touching | ✅ | `test_allee_lanes` |
| Driving over a red light: honking, Petra comments, counted | ✅ | `city_people::test_petra_sees_a_red_light` |
| Traffic lights look right | ⬜ | `test_lights_look_right` (layout); visual: `scripts/web_test.sh city_crossing city_night` |

## 10j. People of the Oststadt and traders — `city_people.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Thirteen residents, 16 passers-by and 6 children live in town and never go to the park; residents with a workplace live within 150 m of it | ✅ | `test_residents_exist_and_live_in_town`; staying in town over the day: the simulation (`visitor_in_forest` checks every area) |
| They come out of their front doors and go home at night | ✅ | `test_residents_go_home_at_night` |
| Petrol station shop (Toni), drive-in counter on foot (Bodo) | ✅ | `test_petrol_shop`, `test_drive_in_counter_on_foot` |
| Imbiss on the Rathausplatz: Currywurst at Conny's, Döner at Deniz's; the supermarket's till (Kerstin) sells snacks and apples into the bag | ✅ | `test_imbiss_and_supermarket` (screenshot `imbiss`) |
| Eleven snack machines all over town, open at night, one within 160 m of every block; one reached on foot and used | ✅ | `test_snack_machines_all_over_town` (screenshot `snack_machine_town`) |
| A hungry person in the east eats nearby (within 120 m), not at the drive-in | ✅ | `test_hungry_in_the_east_eat_nearby` |
| Scrapyard sells horns; the best horn sounds when honking | ✅ | `test_buy_a_horn_and_honk` |
| Kino-Karla sells the cinema tickets | ✅ | `drive_ins::test_film_in_the_evening` |
| Residents look right | ⬜ | `test_residents_look_right` (layout); visual: `scripts/web_test.sh people_city people_city2` |

## 10k. Performance — `performance.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| People far from the camera take a step a few times a second and still arrive where they walk; only the player's character moves in every physics frame | ✅ | `test_far_actors_update_less_often` |
| Whoever walks close by glides from step to step: a little in every frame, no jumps, and arrives | ✅ | `test_walkers_glide` |
| Parked cars are melted into one mesh per square; one that is moved takes its own meshes again and is gone from the row | ✅ | `test_parked_cars_are_melted`; getting into one: `driving::test_get_into_a_parked_car` |
| The town's traffic rests while the player is in the park and drives on in town | ✅ | `test_traffic_rests_in_the_park` |
| Bucket grids for cars and people find the same as a full search; a car put somewhere is found there at once | ✅ | `test_grids_find_the_same_as_a_full_search` |
| Path searches keep to a budget per physics tick (`Navigator.busy`): when it is spent, people decide in a later tick, and that is the very next one (nobody waits forever beside somebody who searches in every turn) | ✅ | `test_path_budget_per_tick` |
| Scenery melted into large meshes loses, moves and turns nothing; patterns keep their place, lighter versions their shape; no mesh over 65 536 corners | ✅ | unit `tests/unit/test_melting.gd` |
| The web page draws straight onto the canvas and leaves out shader variants the game never uses | 🔶 | unit `test_melting::test_web_exports_draw_straight_onto_the_canvas` (the script is there); that it works: every browser preset |
| The voices come after the start on the web (`voices.pck`) | 🔶 | `scripts/web_test.sh title` prints `BANKFREI voices in …`; the lines themselves: `voices.gd` |
| Rain: people notice it one by one (0–12 s), not all in the same quarter second | ✅ | `test_rain_reaction_spread` |
| Frame time on a real phone (Pixel 7) after visiting the town | ⬜ | Settings → "Leistung anzeigen", walk Park → Oststadt → Park, read the overlay |

## 10ka. Graphics — `graphics.gd` (doc/graphics.md)

How it looks is checked with pictures (`scripts/gallery.py`, `scripts/web_test.sh`); the colours of
the year, the plant meshes and the textures' import settings are unit tests (`tests/unit/test_graphics.gd`), so
are the people's bodies: every look and everybody of the cast builds, fists reach their goal, umbrellas
and ice cream are held upright (`tests/unit/test_people.gd`).

| Feature | Status | Test / how to test |
|---|---|---|
| Decorations of the season only: egg trees, sunflowers, pumpkins and leaf piles, lit firs, icicles and snowmen; made when their season comes, in steps while the one before runs out | ✅ | `test_seasonal_decorations`, `test_next_season_is_prepared` |
| What falls and flies by season, hour and weather: petals, leaves, snow, rain with splashes, butterflies, fireflies; ice on the pond | ✅ | `test_what_falls_and_flies` |
| Balloons on fine days, kites over the meadow in autumn | ✅ | `test_balloons_and_kites` |
| Lamps and fires light the ground at night and have halos, also an area's lamps once it is loaded; the world is drawn again after loading | ✅ | `test_lamps_light_the_ground` |
| Grass grows on lawns, not on ways and squares; gnomes stand in short grass | ✅ | `test_grass_only_where_it_may_grow` |
| Trees near the camera in full, the others in light versions; none in full on "Niedrig"; a felled tree is gone in both | ✅ | `test_trees_near_and_far`, `test_felled_tree_is_gone_near_and_far` |
| Quality levels switch shadows, glow, mirrors, rain | ✅ | `test_quality_levels` |
| "Automatisch" steps down when it is too slow and up when there is room, not back to what was too much, and leaves the picture alone where less does not help | 🔶 | `test_automatic_quality` (the frame rate is given: headless runs have none) |
| No holes in the ground between the areas, none in the sea | ✅ | `test_backdrops_reach_the_neighbours`, `test_sea_has_no_gaps` |

## 10l. Areas: park and Oststadt — `areas.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Split ("Bereiche: Getrennt"): the Osttor asks; no keeps the player in the park (asked again after stepping away), yes loads the town, the park sleeps (hidden, solid, people dormant and not updated), a backdrop shows the park; back through the gate the park wakes and the town sleeps (traffic stopped, east backdrop back) | ✅ | `test_split_gate_asks_then_swaps_the_areas` |
| A woken area starts fresh: people are where the time of day puts them | ✅ | `test_woken_park_follows_the_clock` |
| The gate question names what stays behind (dog walk); yes ends the walk, the dog sleeps with the park | ✅ | `test_split_gate_names_what_stays_behind` |
| All loaded too: walking through the Osttor ends the dog walk, the dog stays in the park (toast) | ✅ | `test_dog_walk_ends_at_the_border` |
| Own dogs on the leash stay in the park | ✅ | `test_own_dogs_stay_in_the_park` |
| A park game (Pfandjagd) ends in town | ✅ | `test_park_game_ends_in_town` |
| Cars stop before the fence; a hint at the gate | ✅ | `test_cars_stay_in_town` |
| A character left in the other area goes home | ✅ | `test_character_left_in_town_goes_home` |
| Settings row "Bereiche" (Auto / Getrennt / Alles) with an explaining line swaps at once, settings stay open; layout on all screens | ✅ | `test_setting_bereiche` |
| Map before the areas are loaded (baked image): Westpark, Oststadt and "Gesamtkarte" buttons; the whole map with the areas' names; a tap on it opens that area's map; a tap into a sleeping or unloaded area walks to its nearest gate ("Unterwegs zum …") | ✅ | `test_whole_map_and_sleeping_areas` (visual: `scripts/web_test.sh map_whole`) |
| The baked map (`assets/map/world.png`) matches the Oststadt and the Westpark as drawn once loaded | ✅ | `test_baked_map_is_up_to_date` (fix: `scripts/bake_map.sh`) |
| The park's backdrop from town and the gate dialog look right | ⬜ | Visual: `scripts/web_test.sh split_town_west all_town_west split_gate` |
| Smooth on a real phone (Pixel 7) with "Getrennt" | ⬜ | Settings → "Leistung anzeigen", walk Park → Oststadt → Park, read the overlay |

## 10m. Westpark with the Kirmes — `fair.gd`

Plan and phases: [kirmes.md](kirmes.md).

| Feature | Status | Test / how to test |
|---|---|---|
| Not built at the start (solid, the park sees a backdrop with the Ferris wheel); with everything loaded it is built on the way to the Westtor and you walk through without a question; both areas stay awake; the Ferris wheel turns | ✅ | `test_walk_into_the_fair` |
| Every ride, booth, food stand and oasis can be reached on foot from the Westtor; the wheel's frame, the fence away from the gate and the land west of the Nordwald are solid | ✅ | `test_everything_reachable` |
| Rides move: carousel, coaster (or it waits in the station), gondolas stay upright, the wheel is over 20 m high | ✅ | `test_rides_move` |
| Split ("Bereiche: Getrennt"): the Westtor asks "zur Kirmes"; yes loads it and the park sleeps (backdrop for the park); back through the gate the park wakes and the Westpark sleeps (hidden, solid, backdrop back) | ✅ | `test_split_westtor_asks` |
| The dog walk ends at the Westtor (the dog stays in the park) | ✅ | `test_dog_walk_ends_at_the_westtor` |
| Park visitors never go there; the Westpark is its own area | ✅ | `test_park_people_stay_out` |
| The map opens on the "Westpark" view there | ✅ | `test_map_view` |
| Five oases with their benches | ✅ | `test_oases` |
| Benches and booths stand beside the paths, not on them (no bench at a junction, room in front of every bench); no path runs through the swing boat, the prize counter or the high striker; the ghost train's gravestones and pumpkin are solid and off the paths | ✅ | `test_furniture_off_the_paths` |
| Painted, not flat: booths are wooden stalls (board walls, canvas awning whose edge flutters, lacquer, gold frames, chasing bulbs, a topper above the sign); rides have lacquer and chasing bulbs | ✅ | `test_fair_finishes` |
| Phase 2: in the afternoon the twelve showmen stand at their booths and rides, the magician on his stage | ✅ | `fair_people.gd::test_showmen_at_their_posts` |
| Phase 2: the four food stands (candy floss, almonds, bratwurst, crêpes, lemonade) sell their menus; the three sweets give "Zuckerschock 2.0" | ✅ | `fair_people.gd::test_food_stands` |
| Phase 2: an oasis rests twice as fast as a park bench; all five oases give "Oasen-Entdecker" | ✅ | `fair_people.gd::test_oases_rest_faster` |
| Phase 2: joy rises at the Kirmes by itself, fades in the park | ✅ | `fair_people.gd::test_joy_rises_at_the_fair` |
| Phase 2: the Kirmes's visitors and children stay in the Westpark (20+ out in the afternoon), park people stay out | ✅ | `fair_people.gd::test_fair_people_stay_in_the_westpark` |
| Phase 2: a hungry Kirmes visitor eats at a Kirmes stand | ✅ | `fair_people.gd::test_visitors_eat_at_the_stands` |
| Phase 2: the organ waltz plays near the rides, softly at an oasis, not in the park | ✅ | `fair_people.gd::test_music_near_the_rides` |
| Phase 3: Riesenrad: up to the top (rider over 18 m high) seen from the gondola, dragging looks about, stop with the view over the park, down; paid, stamped, back on the ground, joy up | ✅ | `fair_rides.gd::test_ferris_wheel_view` |
| Phase 3: Karussell and Kettenkarussell: the rider goes round, the chain swing spins up | ✅ | `fair_rides.gd::test_carousel_and_chain_swing` |
| Phase 3: Schiffschaukel swings high, then the boat swings on its own again | ✅ | `fair_rides.gd::test_swing_boat` |
| Phase 3: Geisterbahn: the car rolls inside past five frights; looked at with open eyes they count, holding shuts the eyes; the inside exists only during the ride | ✅ | `fair_rides.gd::test_ghost_train` |
| Phase 3: Achterbahn: up the lift hill, once round on a smooth track (no kinks), the bar follows the train, back in the station; afterwards the player stands upright at the station, the camera follows again and they can walk away | ✅ | `fair_rides.gd::test_roller_coaster` |
| Phase 3: Autoscooter: the scooter is a `Car` driven like in the Oststadt (same controls, driving and camera) in the rink; no getting out during the round; a bump from the side counts; afterwards out of the scooter, best score kept | ✅ | `fair_rides.gd::test_bumper_cars` |
| Phase 3: rides closed before 10:00; the stamp card in the notebook; every ride three times: Karussell-Profi | ✅ | `fair_rides.gd::test_closed_card_and_profi` |
| Phase 4: Dosenwerfen: three balls at a pyramid of real tins; a hit at the bottom middle brings it all down (Dosenkönig, 6 + 5 tickets); past them all brings nothing | ✅ | `fair_booths.gd::test_can_throw`, `test_can_king_and_miss` |
| Phase 4: Entenangeln: the hook dips where its shadow is, a duck whose ring passes there hangs on it; five tries, tickets by the ducks' numbers; beside a duck nothing | ✅ | `fair_booths.gd::test_duck_fishing`, `test_duck_fishing_misses` |
| Phase 4: Ringwurf: held until the outline lies round a neck, the ring lands on the bottle (three tickets, five in the back row); beside it, it clinks off | ✅ | `fair_booths.gd::test_ring_toss`, `test_ring_toss_misses` |
| Phase 4: the host steps out of the booth for the game (not between camera and targets) and back to the counter afterwards | ✅ | `fair_booths.gd::test_host_steps_aside` |
| Phase 4: Ballon-Darts: the strings of balloons draw past, thrown at where a balloon will be the dart pops it | ✅ | `fair_booths.gd::test_balloon_darts` |
| Phase 4: Hau den Maulwurf: six holes in two rows (keys 1–6 like the number pad), close camera, 30 s, counted for Maulwurf-Jäger | ✅ | `fair_booths.gd::test_whack_a_mole` |
| Phase 4: Glücksrad: pick a colour (keys 1–4), six tickets for your colour, 25 on gold | ✅ | `fair_booths.gd::test_wheel_of_fortune` |
| Phase 4: Hau den Lukas: let go when the mallet is right up: the bell (12 tickets); too early or held too long: less | ✅ | `fair_booths.gd::test_high_striker` |
| Phase 4: Los-Lothar's lottery tickets (0,50 €); the prize counter trades tickets for a gem, the Bauchladen (+6 bag slots, Hauptgewinn); not enough tickets | ✅ | `fair_booths.gd::test_lots_and_prizes` |
| Phase 4: tickets in the HUD and in the save | ✅ | `fair_booths.gd::test_tickets_saved_and_shown` |
| Phase 5: Schlangenfraß: the title with the high-score table, the first swipe starts and steers; it eats a cherry and grows, two quick turns both count, a turn a moment late still saves it; into the hedge it is over; stamped, best score in the table | ✅ | `fair_arcade.gd::test_snake` |
| Phase 5: Astro-Abwehr: dragging moves the cannon, holding fires; meteors that land cost lives | ✅ | `fair_arcade.gd::test_astro` |
| Phase 5: Ziegelbrecher: the paddle follows the finger, a tap plays the ball, it breaks a brick; three balls lost, game over | ✅ | `fair_arcade.gd::test_bricks` |
| Phase 5: the machine's screen fits on every screen; first place on all three: Highscore-König | ✅ | `fair_arcade.gd::test_highscore_king_and_layout` |
| Phase 6: Madame Esmeralda reads one hint a day (1 €) about a secret not found yet; the second time she is tired | ✅ | `fair_stories.gd::test_fortune_teller` |
| Phase 6: Zambini's four tricks (binary cards, 1089, always four, guess the number); the first time each gives tickets; all four: Zauberlehrling | ✅ | `fair_stories.gd::test_magician_tricks` |
| Phase 6: Der verschwundene Assistent: Zambini's story → Esmeralda's clue → Hoppel in the ghost train → Gustav → the carrot trail → Hoppel at the rose arbour → back to Zambini (30 tickets, achievement) | ✅ | `fair_stories.gd::test_lost_assistant` |
| Phase 6: Gisbert the fair ghost floats at the ghost train from 22:00 to 3:00; his pocket watch at the top of the Ferris wheel; Geisterstunde | ✅ | `fair_stories.gd::test_ghost_and_his_watch` |
| Phase 6: Lia's teddy: the quest, Esmeralda's hint, pick it up, give it back (Teddy-Retter) | ✅ | `fair_stories.gd::test_lost_teddy` |
| Phase 6: the golden duck, a new place every day | ✅ | `fair_stories.gd::test_golden_duck` |
| Phase 6: the golden gondola to the top | ✅ | `fair_stories.gd::test_golden_gondola` |
| Phase 6: ten times on the bench under the rose arbour: a flock of birds | ✅ | `fair_stories.gd::test_rose_arbour_birds` |
| Phase 6: Los-Lothar's third conversation has a secret | ✅ | `fair_stories.gd::test_lothar_third_line` |
| Phase 6: the retro code at a machine (W W S S A D A D) shows a bonus picture; the arcade's back room opens for the Highscore-König | ✅ | `fair_stories.gd::test_retro_code_and_back_room` |
| Phase 6: Der müde Budenbesitzer: Manni naps (15–18 h, once a day), eight customers in a line, each with a wish in a bubble: bag, cinnamon, hand over (keys 1–3, E); an empty hand serves nobody, changing one's mind works | ✅ | `fair_stories.gd::test_almond_shift` |
| Phase 6: Hunger-Lieferung: hot dog and fries to go from the city park for Muskel-Max, paid more while still warm | ✅ | `fair_stories.gd::test_hunger_delivery` |
| Looks of Gisbert at night | ⬜ | Visual: `scripts/web_test.sh fair_ghost` |
| Looks of the machines | ⬜ | Visual: `scripts/web_test.sh arcade_snake arcade_astro arcade_bricks arcade_touch fair_arcade_hall` |
| Looks of the booth games | ⬜ | Visual: `scripts/web_test.sh booth_cans booth_ducks booth_rings booth_darts booth_moles booth_wheel booth_striker` |
| Looks of the rides from on board | ⬜ | Visual: `scripts/web_test.sh scenario:fair_rides` → `build/screenshots/fair_rides/` |
| Looks of the people | ⬜ | Visual: `scripts/web_test.sh people_fair1 people_fair2 fair_crowd` |
| Looks: overview, booth street, Ferris wheel, rides, south, east, night, the backdrop from the park | ⬜ | Visual: `scripts/web_test.sh fair_from_park fair_overview fair_booths fair_wheel fair_rides fair_south fair_east fair_night fair_west` |
| Looks up close: the stalls by day and night, the food stands, the prize counter, carousel, chain swing, swing boats, coaster station, ghost train, bumper hall, arcade, magic stage, fortune tent, the rides at night | ⬜ | Visual: `scripts/web_test.sh fair_stalls fair_stalls_night fair_food fair_prizes fair_carousel fair_chain fair_swing fair_coaster fair_halls fair_bumper fair_arcade_day fair_stage fair_tent fair_rides_night` |

## 10n. Playground in the city park — `playground.gd` (doc/playground.md)

| Feature | Status | Test / how to test |
|---|---|---|
| Bigger (fountain path to the hedge at the fence), the ring path paved through it, lawn with sand under the equipment, a way from north to south, every device reachable, seats of every kind | ✅ | `test_bigger_playground_with_the_path_through` |
| Swings, nest swing, seesaw, carousel, spring animal: prompt, ride along (the seat moves the rider), "Absteigen", upright again | ✅ | `test_ride_the_seats`; screenshots `scenario:playground:test_ride_the_seats` |
| Slide, climbing net, trampoline, balance beam: up and down again, achievement Spielplatz-Profi | ✅ | `test_slide_climb_jump_and_balance`; screenshots `scenario:playground:test_slide_climb_jump_and_balance` |
| Robin, Finja and Mika play there and use several kinds of equipment; they stay at the playground | ✅ | `test_kids_play_on_the_devices` |
| The gang's wishes: apple, unicorn, toy car, each with a hint where to find it; quest rings; then the hint about the sandbox treasure; Spielplatzbande | ✅ | `test_the_gangs_wishes` |
| Unicorn at the prize counter (12 tickets); Kindermenü at the drive-in gives a toy car | ✅ | `test_unicorn_and_toy_car_can_be_had` |
| Schaukel-Duell: legs out on the way forward, in on the way back gets to the cloud before Finja; held out all the time gains nothing | ✅ | `test_swing_duel`, `test_swing_duel_without_rhythm` |
| Trampolin mit Robin: pushing off while the mat is down goes higher, held in the air it turns a somersault, beat Robin; upside down onto the mat: no points | ✅ | `test_trampoline_game`, `test_trampoline_flop` |
| Schatzsuche mit Mika: a ring where one would dig, "Heiß" next to a find, the rusty key once; Mika stays and watches | ✅ | `test_sand_dig_finds_the_key` |
| Bruno's chest: Bruno knows the key, the chest opens with it (15 €, the crown), the crown back to Bruno, König Bruno | ✅ | `test_brunos_chest` |
| Looks: overview, entrance, every device up close | ⬜ | Visual: `scripts/web_test.sh pg_top pg_overview pg_entrance pg_swings pg_nest pg_seesaw_carousel pg_sandbox pg_tower pg_net_springs pg_trampoline_beam`; draw calls: `perf_playground` |

## 10o. Voices — `voices.gd` (doc/voices.md)

| Feature | Status | Test / how to test |
|---|---|---|
| Kiosk-Kemal speaks his call when the kiosk menu opens (the clip of the line shown); closing the dialog stops the voice | ✅ | `test_kemal_speaks_at_the_kiosk` |
| Slider "Stimmen" at 0: no voice | ✅ | `screens.gd::test_settings_sliders` (mouse on the slider), `test_voice_slider_mutes` (no clip plays) |
| Speech bubbles are spoken at the speaker (3D); a line without a clip stays silent | 🔶 | `test_speech_bubble_plays_at_the_speaker` (calls `Actor.say` directly) |
| Anonymous people (visitors, passers-by, Kirmes and castle visitors, children) speak with one of eight crowd voices; a named person cheers, reacts to a horn and serves with one fixed line each, waves back with a greeting | 🔶 | `test_crowd_and_common_lines_are_spoken` (calls `Actor.say` directly); a 4-minute park run with `VOICE_SAY_LOG=1` lists the silent bubbles |
| A bubble beyond hearing (`Voice.HEAR`, 40 m from the camera) is neither shown nor spoken | ✅ | `test_no_bubble_out_of_hearing` |
| Bruno speaks his greeting, then the challenge and the riddle one after the other | ✅ | `test_bruno_speaks_the_riddle` |
| A minigame's result dialog speaks the host's quoted words (Peggy after the photos) | 🔶 | `test_minigame_host_speaks_the_result` (opens the result dialog directly, as `Minigame.end` does) |
| "Plaudern": the person answers with their own small talk (four lines each for every named person in all areas), spoken where voiced | ✅ | `test_chat_is_their_own_small_talk` |
| Robin (a child, library cartoon voice) speaks the greeting, then the wish and the hint | ✅ | `test_robin_speaks_the_wish` |
| The Möwenbucht's people speak (every greeting has a clip, Uwe's greeting is spoken) | ✅ | `test_coast_people_speak` |
| Speakers outside the Cast: the ghosts by their title, an anonymous person in a quest with their crowd voice (Kind Lia) | 🔶 | `test_speakers_outside_the_cast` (opens the dialogs directly) |
| Jumping aside from a car and waking up are voiced for named people; every crowd voice has the generic greetings | 🔶 | `test_dodge_and_wake_lines_are_voiced` (checks the clips) |
| The drive-in: Bodo on the intercom, the family calls out its orders with their voices | ✅ | `drive_ins.gd::test_family_order_memory_game` |
| The garbage round's depot speaks on the radio | ✅ | `mg_city2.gd::test_garbage_round` |
| voices.json, clips and the game's lines match (every line of a voiced speaker has a clip, every voiced line still in src/) | 🔶 | unit `test_voices.gd` |
| How the voices sound | ⬜ | Listen: `build/voices/*.wav` from `scripts/voices.py say`, or in the browser |

## 10p. Working days — `workdays.gd`

| Feature | Status | Test / how to test |
|---|---|---|
| Every vendor, host and performer with a post (and Boris at the chess table) can walk to it from their gate or front door | ✅ | `test_every_post_is_reachable` |
| Hosts and performers come like the vendors: early by their way, by the gate nearest the post, and go straight to work; they stay all working day (packed lunch at the post) | ✅ | `test_hosts_are_at_their_posts_on_time` (Jacques, Pierre, Harry, Ricarda) |
| Arriving in the lead time before work goes straight to the post (the lead measured anew at the gate ended it: no routine, a script error) | ✅ | `test_arriving_early_goes_straight_to_work` |
| NPCs keep their pace when starving or tired; the player still slows down | ✅ | `test_npcs_keep_their_pace_when_hungry_or_tired` |
| NPCs walk briskly on long ways (own pace up to 40 m before the goal, 1.4× from 120 m) | 🔶 | `test_long_walks_are_brisk` (compares `current_speed()`) |
| Share of the working hours at the post, per person | ⬜ | Measured with a throw-away probe over a game day (see `doc/testing-notes.md`, "Where people spend their day") |

## 10q. Ritterburg — `burg.gd` (doc/burg.md)

| Feature | Status | Test / how to test |
|---|---|---|
| The hill (square 7 m, top 9 m), no steps at the gates; every place reachable from the Burgpforte; walls, rock and border fences solid, the gates open | ✅ | `test_ground_ways_and_walls` |
| Not split: walking up to the Burgpforte builds the castle in time, through it and out by the Waldweg into the Nordwald without a question | ✅ | `test_gates_load_it_on_the_way` |
| Split: the Burgpforte asks, yes swaps Westpark and castle (only castle people awake); the Waldweg asks too and leads into the Nordwald, the castle sleeps behind its backdrop | ✅ | `test_split_gates_ask` |
| The castle's people are at their posts in their working hours | ✅ | `test_people_at_their_posts` |
| Benches along the ways inside and outside the walls (every ~16 m, trails ~26 m), all reachable from the Burgpforte; sitting works (not counted for Bankdrücker) | ✅ | `test_benches_along_the_ways` |
| Storage chest at the campfire: the same contents as the lumber camp's (one chest, GameState.storage), reachable, opens next to the bag | ✅ | `test_storage_chest_at_the_campfire`; screenshot `burg_chest` |
| Secret passage: from the door at the top out at the dwarves' mine (fade), the mine's door opens once found and leads back | ✅ | `test_secret_passage` |
| Map: the castle's view with its places; a tap on the whole map opens it | ✅ | `test_map` |
| Ravens and falcons (player) fly a short way with the special action (falcon further and higher); horses are not playable and stay in the paddock | ✅ | `test_ravens_falcons_and_horses` |
| Looks: overview, gate, lists, market, square, top, night, from the Westpark and the Nordwald, people and animals | ⬜ | Visual: `scripts/web_test.sh burg_overview burg_gate burg_lists burg_market burg_benches burg_square burg_top burg_night burg_from_fair burg_from_forest people_burg1 people_burg2 people_burg3 people_burg4 map_burg` |

## 10r. Herbs, potions, smithy, market — `burg_herbs.gd` (doc/burg.md, phase 2)

| Feature | Status | Test / how to test |
|---|---|---|
| Herbs grow in every area (chamomile and elder in the city park, woodruff and wild garlic in the Nordwald, lavender at the Kirmes, St John's wort, rose hips and elder at the castle), reachable | ✅ | `test_herbs_grow_in_every_area` |
| Picking a herb: "Kamille pflücken", two pieces, the spot regrows; four with the Kräutertrank; counted for Kräuterkundig | ✅ | `test_picking_herbs` |
| Brewing: Walburga at work offers "Einen Trank brauen lassen", nothing without herbs, the Lauftrank for the herbs and 1 €; Quirin brews the Abbautrank and pays 8 € for a potion | ✅ | `test_brewing_at_the_witch` |
| Lauftrank: drunk from the bag ("Trinken"), 50 % faster, running doesn't tire, the HUD shows it, saved, ends after 8 game hours | ✅ | `test_speed_potion` |
| Abbautrank: mining twice as fast | ✅ | `test_mining_potion` |
| Smithy: Brunhild forges a horseshoe from ore for 0,50 € | ✅ | `test_smithy` |
| Market: stew in bread at the tavern, smoked fish at Fiete's (who buys trout) | ✅ | `test_market_food` |
| Achievements Kräuterkundig, Braumeister | ✅ | `test_achievements` |
| Looks: herbs, bushes with berries, bag icons, the witch's stall | ⬜ | Visual: `scripts/web_test.sh herbs_park herbs_burg herbs_hedges bag_herbs burg_witch` |

## 10s. The Ritterburg's games — `burg_games.gd` (doc/burg.md, phase 3)

| Feature | Status | Test / how to test |
|---|---|---|
| Tjost (Jolanda, 2 €): three runs on Blitz against Kunibert; the lance held on the middle of his shield scores 3; a win counts; the riders are themselves again, Blitz back in the paddock after | ✅ | `test_joust` |
| Ringstechen (Till, 1 €): lifting the lance to each ring's height spears all five, they stay on the lance; Ringmeister | ✅ | `test_ring_tilting` |
| Ringstechen misses: the lance left hanging misses every ring, Till says why, the hint comes back | ✅ | `test_ring_tilting_misses` |
| Bogenschießen (Adelheid, 1 €): holding draws and steadies, dragging aims, the wind is allowed for: bullseyes, Ins Schwarze; a tap wastes no arrow; held too long the arm shakes | ✅ | `test_archery` |
| Tauziehen (Kunibert): pulling with the drum wins, beside the beat one slips and loses | ✅ | `test_tug_of_war`, `test_tug_beside_the_beat` |
| Wette (Gernot): 2 € on Till, three times back if he wins the fight | ✅ | `test_sword_fight_bet` |
| Würfelspiel (Fritz, 1 €): keep, roll again, the sums decide the pay | ✅ | `test_dice` |
| Kristallkugel (Morwen, 1 €): repeated rows grow, a wrong colour ends it, the best row is kept | ✅ | `test_crystal_ball` |
| Aussichtsturm (Ottilie, 0,50 €): up, past the sights with their names, dragging looks about; Turmblick | ✅ | `test_tower` |
| The joust show on the hour (11–18): Kunibert and Adelheid ride three runs, no Tjost, Tauziehen or Bogenschießen for the player meanwhile ("… reitet gerade"), horses back after | ✅ | `test_joust_show` |
| Looks of every game | ⬜ | Visual: `scripts/gallery.py film burg_rings` (any id); browser: `scripts/web_test.sh scenario:burg_games:test_dice` |

## 10t. The Ritterburg's stories and quests — `burg_stories.gd` (doc/burg.md, phase 4)

| Feature | Status | Test / how to test |
|---|---|---|
| Der Sternenstab: Morwen (after the crystal ball) gives his staff, Zambini gets nervous, Esmeralda tells Morwen is her brother, the splinter in Zambini's hat (only once Hoppel is back), Brunhild mends the staff, Morwen's letter, Zambini reconciled (20 €, Zwei Zauberer), Esmeralda's new hint | ✅ | `test_star_staff` |
| Zwei Gespenster: Hedwig at night on the castle's top, her letter to Gisbert and his answer, the ghost lantern from the smithy, the two meet on top of the Ferris wheel (Geisterstunde zu zweit) | ✅ | `test_two_ghosts` |
| Single quests: horseshoe for Jolanda, ore for Brunhild, trout for the tavern, honey for Hannes, herbs for Walburga, Kasper from the Kirmes for Liesel | ✅ | `test_single_quests` |
| Kräuterkunde gives Walburga's herb pouch (she names it when asking); a save that finished it without the pouch gets it by asking again; not offered while it is in the bag | ✅ | `test_herb_pouch_from_walburga` |
| Lumpen-Ludwig's riddles (one a day, Rätselfreund) and the exhibition's six boards (Burggeschichte) | ✅ | `test_riddles_and_boards` |
| Esmeralda hints at the castle's secrets; Durch den Berg | ✅ | `test_esmeralda_knows_the_castle` |
| Looks: Hedwig at night, the boards | ⬜ | Visual: `scripts/web_test.sh burg_hedwig burg_boards` |

## 10u. Möwenbucht — `coast.gd` (doc/moewenbucht.md)

| Feature | Status | Test / how to test |
|---|---|---|
| The bay: no step at the Südtor, dunes, the beach falling into the sea, the sea deep further out; every place reachable from the Südtor (stands, bandstand, playground, volleyball, lifeguard tower, pier head, jetty, harbour, cutter, lighthouse on the mole); the pier head and the jetty are decks to walk on; sea, rocks and the fence solid, the gate open, railings along the pier | ✅ | `test_ground_beach_and_sea`; screenshot `coast_forecourt` |
| Not split: walking down to the Südtor builds the coast in time; through and back without a question | ✅ | `test_gate_loads_it_on_the_way` |
| Split: the Südtor asks, yes swaps park and coast (only coast people awake, the stand-in hidden); back through the Südtor (after a few steps away) the park wakes, the coast sleeps behind its stand-in | ✅ | `test_split_gate_asks` |
| Over the boardwalk and the pier out to its head, standing on the deck | ✅ | `test_walk_the_pier`; screenshot `coast_pier_head` |
| Pedal boat: "Einsteigen: Tretboot" at the jetty, the driver seen, pedalling out into the basin, gliding on, steering; no "Aussteigen" on open water (a hint instead), out onto the jetty's planks; counted as a boat, not a car | ✅ | `test_pedal_boat`; screenshot `coast_pedal_boat` |
| Boats stay on the water: they stop before the beach, the buoys, the pier and a groyne; a rowing boat's oars move | ✅ | `test_boats_stay_on_the_water`; screenshot `coast_rowboat` |
| Boats dry inside: the floorboards above the water even at the bob's lowest, the driver above them; bow and stern closed | ✅ | `test_boats_dry_inside`; visual `scripts/web_test.sh coast_boats coast_pedalo_close coast_rowboat pond` |
| Gulls at the coast, playable: a short flight with the special action | ✅ | `test_gulls` |
| Visitors come in summer clothes, stroll the beach and sit in the Strandkörbe, stay at the coast | ✅ | `test_visitors_on_the_beach` |
| Map: opened at the coast it shows the Möwenbucht with its places (sea blue, beach sandy); a tap on the bay in the whole map opens it | ✅ | `test_map`; screenshot `map_coast` |
| Enough benches: at least 45 at the coast (4+ on the pier, 3+ on the mole), every one reachable from the Südtor; sitting on a pier bench | ✅ | `test_benches`; screenshot `coast_pier_bench`; visual `scripts/web_test.sh coast_pier_benches` |
| Draw calls at the coast (all areas and split) | ✅ | `scripts/web_test.sh perf_coast_all perf_coast_split` |
| Looks: overview, beach, promenade, pier, harbour, boats, the rocks in the west, night with the lighthouse's beam, the bay seen from the park, the map | ⬜ | Visual: `scripts/web_test.sh coast_overview coast_beach coast_promenade coast_pier coast_harbour coast_boats coast_west coast_night coast_from_park map_coast` |

## 10v. Möwenbucht: fishing, beach, stands — `coast_beach.gd` (doc/moewenbucht.md, phase 2)

| Feature | Status | Test / how to test |
|---|---|---|
| The coast's vendors and hosts are at their posts in their working hours | ✅ | `test_people_at_their_posts`; screenshot `coast_stands` |
| Fishing on the pier: "Angeln", the float lies on the water, too early costs the try, a bite pulls the float under (the prompt does not call it out), "Aktion" catches from the pier's table (no trout), counted | ✅ | `test_fishing_on_the_pier`; screenshot `coast_fishing_pier` |
| The surf rod brings bites sooner | ✅ | `test_surf_rod_bites_sooner` |
| Fishing from a rowing boat lying still: needs a rod, "Angeln" while sitting, a fish of the deep bay, still in the boat | ✅ | `test_fishing_from_a_rowboat`; screenshot `coast_fishing_boat` |
| Shells along the water's edge: "Muscheln sammeln", two shells, the spot regrows; amber now and then | ✅ | `test_shells_and_amber` |
| The stands sell food at their prices (Fischbrötchen, Spaghettieis, Kokos-Shake) | ✅ | `test_stands_sell_food`; screenshot `coast_beach_bar` |
| Who buys what: Gesche buys every fish (lobster 15 €) and sells the surf rod, Sönke buys amber and shells, the kiosk sells rods, Uwe and Räucher-Fiete buy sea fish | ✅ | `test_who_buys_what` |
| Campfire with chest on the beach: driftwood gives twigs, the sea-fish recipes cooked at the fire (Heringsspieß, gegrillte Makrele), the shared storage chest opens next to the bag | ✅ | `test_campfire_and_chest`; screenshot `coast_campfire`; visual `scripts/web_test.sh coast_campfire_view` |
| Looks: the beach bar, the stands with their vendors, the new items in the bag | ⬜ | Visual: `scripts/web_test.sh coast_bar coast_stands bag_coast` |
| Stands in the Kirmes booths' detail (StallParts): each coast stand with its roof symbol, goods and pavement sign; the boat rental; the same parts on the park's kiosk and donut stand, the Oststadt's booths, the castle's stalls and the Nordwald's farm shop | ⬜ | Visual: `scripts/web_test.sh coast_stand_fish coast_stand_ice coast_stand_kiosk coast_stand_souvenirs coast_rental park_kiosk park_donut city_popcorn burg_stalls forest_farm_shop` |

## 10w. Möwenbucht: games — `coast_games.gd` (doc/moewenbucht.md, phase 3)

| Feature | Status | Test / how to test |
|---|---|---|
| Tretbootrennen: started at the boat rental, in a pedal boat, only stick and pedals on the screen, countdown (pedalling meanwhile does nothing); steered towards the light pillar round buoys 1, 2, 3 (the next one blinks) and through the finish; the other boats race too; the result names the place; an achievement unlocked meanwhile shows only after the race | ✅ | `test_boat_race` (steers with real input towards the pillar) |
| A buoy out of turn counts nothing; the arrow at the bottom points back to the next buoy with its distance | ✅ | `test_boat_race_buoys_in_turn`; screenshot `coast_race_buoys` |
| Steine flitschen: held, one ring close by, then more and further out; let go, it skips as often as there were rings; at once: "Plopp!"; a mere tap throws nothing; three stones, the best counts | ✅ | `test_stone_skipping`; screenshot `coast_skipping_rings` |
| Leuchtturm with Hinnerk: up on the gallery (outside the lantern), once round, counted | ✅ | `test_lighthouse`; screenshot `coast_lighthouse_view` |
| Münzfernrohr: a narrow round view, dragging turns it, five sights are found and named, "Fertig" brings the view back | ✅ | `test_telescope`; screenshot `coast_telescope` |
| Sandburg bauen: the bucket comes down where it is and the storey stays there; over the edge it takes the top along, far beside it nothing breaks; the tide reaches the castle and ends it | ✅ | `test_sandcastle`; screenshot `coast_sandcastle_tower` |
| Beachvolleyball: the player runs to the landing ring; played at the arms the ball goes back cleanly; too early costs a moment, not the point; not at all is Piet's; played to five | ✅ | `test_volleyball`; screenshot `coast_volleyball_point` |
| Möwenalarm: a tap on a gull near its roll scares it off, far away the towel only waves; an unguarded gull carries the roll away; the rolls left count; Uwe's goods are back afterwards | ✅ | `test_gull_alarm`; screenshot `coast_gulls_near` |
| Angelwettbewerb: needs a rod; on the pier head the catches (no boots) and Gesche's counted, she fishes beside the player, the time runs out | ✅ | `test_fishing_contest`; screenshot `coast_contest` |
| Looks of every game | ⬜ | Visual: `scripts/gallery.py film coast_gulls` (any id); browser: `scripts/web_test.sh scenario:coast_games:<test>` |

## 10x. Möwenbucht: quests and stories — `coast_stories.gd` (doc/moewenbucht.md, phase 4)

| Feature | Status | Test / how to test |
|---|---|---|
| Single quests: herring for Uwe, berries for Giulia, amber for Sönke, shells for Klaus (taken, delivered, paid, in the notebook under the Möwenbucht) | ✅ | `test_single_quests` |
| Svenja's sunglasses glitter in the dunes once asked, picked up, brought back | ✅ | `test_svenjas_sunglasses` |
| Ole's drifted pedal boat lies at the beach by the rocks: boarded from the sand, taken to the jetty, Ole told | ✅ | `test_drifted_boat`; screenshot `coast_drifted_boat` |
| The seals' photo: "Robben fotografieren" only in a boat close to the sandbank, the photo to Hinnerk, Robbenfotograf | ✅ | `test_seal_photo`; screenshot `coast_seal_photo` |
| Flaschenpost across the coast and the castle: the bottle on the beach (the letter read out), Opa Fietje, Räucher-Fiete at the castle, his smoked fish back to Fietje; achievement | ✅ | `test_message_in_a_bottle` |
| Leuchtfeuer: after the lighthouse's view the cracked lens; dark at night; the castle's smithy makes a new lens (step recipe); the beam turns again; achievement | ✅ | `test_beacon` |
| Looks: the sandbank with the seals, the bottle on the beach | ⬜ | Visual: `scripts/web_test.sh coast_sandbank coast_bottle` |

## 11. NPC life (observable)

Mostly covered by the half-day simulation in `scripts/test.sh` (statistics + invariants, see below).

| Feature | Status | Test / how to test |
|---|---|---|
| NPCs buy food at open stands and eat | ⬜ | Hungry NPC near an open stand, check `HumanBrain.current.kind == "eat"` and its hunger falls |
| NPCs feed ducks, ducks swim to the bread | ⬜ | Gertrud at the pier, check `world.foods` and ducks' state "food" |
| Ducks follow a player carrying ≥ 3 bread | ⬜ | Buy bread, stand at the shore, check a duck's state "beg" |
| Goose hisses at humans within 3 m | ⬜ | Stand next to Gustav, check `last_said == "Zisch!"` |
| Mice flee from a running human | ⬜ | Run past a mouse, check its state "flee"/"hide" |
| Dogs on the leash follow their owner | ✅ | `quests::test_dog_walk` (the player's dog follows) |
| Talk: "Plaudern", "Streicheln", "Anschauen", "Brot zuwerfen" | ⬜ | Talk to a human / dog / pigeon / duck, choose the option, check joy and NPC animation |
| NPC greetings and sad/hungry lines | ⬜ | Set NPC joy 10, talk, check `dialog_text()` |

## 12. Simulation and invariants — `scripts/test.sh`

Half a day at 6× speed with a fixed seed (`seed=1`): same seed, same result. It prints
statistics (`TEST STATS`, `TEST STUCK`) and fails on any invariant violation
(`TEST INVARIANT`, checked every 2 game seconds in `DevOptions._invariants_loop`). Life that
needs game hours to show (people stay in their area, vendors at work) belongs here; scenario
tests keep the precise moments (a stand opens on time, Egon goes in at his own door):

| Invariant | Status |
|---|---|
| Money never negative | ✅ |
| Positions finite (no NaN) | ✅ |
| Hunger, fatigue, joy within 0–100 | ✅ |
| Nobody outside the park (+20 m) unless at home | ✅ |
| Park people stay in the park, forest people in the Nordwald (`World.allowed`) | ✅ |
| No human in the water (bridges, pier and stones are fine) | ✅ |
| Seat and occupant agree; no seat shared | ✅ |
| Vendors at their stands during working hours (closed at most `VENDOR_AWAY_HOURS` = 0.75 h) | ✅ `vendor_away` |
| A leashed dog is in exactly one leash list | ✅ `leash_mismatch` |

## 13. Visual checks (browser screenshots, no input)

`scripts/web_test.sh <preset>` (presets in `tests/web/shots.cjs`) only takes screenshots; it does
not click or type. Use it for layout, placement and looks: title, overview, pond, food stands,
night, winter, paths, plazas, trees and bridges (`path_edges`, `path_cross`, `path_cross_burg`, `path_cross_fair`, `path_gravel`, `path_trail`, `plaza`, `sidewalk`, `trees_close`, `bridge`, `bridge_wood`, `bridge_duck`), touch layout (`sit_touch`), minigame views, map (`map`, `map_whole`, `map_forest`, `map_fair`, `map_city`), notebook, character line-ups.

## 14. UI layout on desktop, phone and tablet — `layout.gd`

Every test puts the game into a state (HUD, prompt, dialog, quest, screen, minigame) and calls
`shot(label, targets)`, which runs `check_layout` on three window sizes (desktop 1280×720,
phone 844×390, tablet 1024×768), each with keyboard and touch controls:

- every panel, button, label and bar lies fully on screen (scroll areas clip their rows),
- no two of them overlap (a dark full-screen shade hides everything below it),
- the targets (the player's head, the NPC in the dialog, minigame objects) are on screen and not
  under any UI box,
- speech bubbles of characters in the picture are not under a UI box (toasts excepted, they
  fade after 4 s).

`scripts/web_test.sh scenario:layout` runs the same file in a phone-sized browser (844×390 CSS
px, touch, pixel ratio 2) and saves a screenshot at every `shot()` to
`build/screenshots/layout/<label>.png`; look at them with the Read tool (~20 min, software
rendering).

| Feature | Status | Test / how to test |
|---|---|---|
| HUD while walking (panels, menu buttons, joystick, round buttons) | ✅ | `test_hud_walking` |
| Prompt and inventory line; the gnome stays visible | ✅ | `test_hud_with_prompt_and_inventory` |
| Toasts and achievement popup: right column, left of the touch buttons, never off screen | ✅ | `test_toasts_and_achievement` |
| Quest dialogs (Mia, Pierre, Lena, troll riddle): player and NPC visible above the dialog | ✅ | `test_quest_dialog_mia`, `test_quest_mime_and_lena`, `test_quest_troll_riddle_at_night` |
| Dog walk running: toast, notebook with the quest | ✅ | `test_quest_dog_walk_running` |
| Shop menu | ✅ | `test_shop_menu` |
| On a bench (touch: Spezial) | ✅ | `test_on_bench` |
| Map, notebook, pause, settings, switch menu | ✅ | `test_screens_map_tasks_pause_switch` |
| Title and starter choice | ✅ | `test_title_and_starter` |
| All eight minigames: panel, buttons, game objects visible | ✅ | `test_mg_*` |
| Achievement during a minigame sits below the minigame panel | ✅ | `test_achievement_during_minigame` |
| While a game has the camera, passers-by have no speech bubbles (they would stand before the lens) | ✅ | `test_no_chatter_before_the_lens` |
| Portrait phone (web) | ⬜ | Not supported by the layout (Android is landscape only); add a portrait screen to `SCREENS` if needed |

## Bugs found by the scenario tests

Fixed together with the tests (Oct 2026):

- 6th toast within ~4 s froze the game and ate all memory (`UI.toast` loop with `queue_free`).
- M / J / Esc opened and immediately closed map, notebook and pause menu.
- Clicking a place on the map: the mouse release walked to the 3D point behind the map.
- Empty deposit machine took the focus from "Pfandjagd starten".
- Mia put the player's dog for the dog walk back on her own leash; dogs could hang on two leashes;
  switching characters never cancelled the walk.
- Stands stayed open all night (vendors never stopped working).
- Second photo game with Peggy could never end (shots not reset).
- A quit and restarted minigame could be ended by the previous game's delayed result.
- Tapping an unreachable point caused a script error (`actor.emote_text`).

Found by the layout tests (`layout.gd`, Oct 2026):

- Touch mode: toasts covered the round buttons (Aktion, Spezial, Rennen) and the zoom buttons.
- Four or five two-line toasts reached below the screen and over an open dialog.
- An achievement during a minigame covered the minigame's panel (score, info).
- Pfandjagd: "Beenden" lay on the clock, the game panel on the character panel.
- The action prompt stayed visible under dialogs; it showed "[E]" after switching to touch.
- Touch buttons stayed on screen (and over the switch menu) while a dialog or screen was open.
- Short answers (troll riddle) were stacked: the dialog covered the player.
- Minigame hosts' speech bubbles (Hütchen-Harry) sat under the minigame panel; with the camera
  taken over, host lines now appear in the panel (`Minigame.host_say`).
- The running quest was the last row in the notebook, below all minigames (off screen on phones).
- A vendor who was strolling at the start of the working hours opened the stand only afterwards.

Found by `shops::test_stands_open_after_a_night` (Oct 2026):

- Stands opened up to 2.5 game hours late: vendors arrived at a random gate when the work began
  (walking is ~66 m per game hour). They now come early by their way from the gate near the stand.
- After a skipped night, Kemal was still "walking home" from 23:00 at 06:00.
- With the snack machines open at night, a hungry vendor walked 130 m to a machine right before work.
- Minigame hosts picked a new activity during their game (e.g. Hütchen-Harry performed and talked
  in a speech bubble under the game panel); hosts now stay put while their game runs.

Found by the simulation's `vendor_away` invariant (Oct 2026):

- At the start of a game (and when an area woke up) vendors stood anywhere in their area, also
  during their working hours: at a new game at 9:00 the donut stand, the kiosk, the forest
  stands and the town's shops opened up to an hour late, the 10:00 stands (hot dogs, ice cream,
  drive-in) at 11:00. `Game.place_by_schedule` now puts a vendor who works within two hours at
  the stand.
