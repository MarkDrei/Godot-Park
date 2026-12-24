# Möwenbucht: plan for the fifth area

South of the city park (x −130..130, z 90..270, until now a street and city houses) the world
runs into the **sea**: the **Möwenbucht**, a small seaside resort with a promenade, dunes, a
sand beach, a pier, a harbour with a lighthouse and a bay to go out on in a **pedal boat** or a
**rowing boat**. As big as the city park. This document is the plan and the checklist for the
phases. Update it when a phase ships or a decision changes.

## Decisions (from the owner, 2026-10-22)

- **Sea**, not a lake: sand beach, dunes, pier, lighthouse on a mole, waves, the horizon to the
  south. Boats go out in the bay; a line of buoys marks how far.
- Boats: **Tretboot** (pedal boat, a swan) and **Ruderboot** (rowing boat). No motor boat, no
  sail boat.
- Access: **only the Südtor of the city park**. Its own area (`"coast"`), loaded on its own on
  phones ("Bereiche: Getrennt") and added when the player comes near on PCs, like the others.
- Fishing, beach stands, minigames and small attractions as in the other areas; normal money.
- No voices at first (the ElevenLabs credits were used up); voiced on 2026-12-09 (phase 5).
- Ship in phases, each live.

## Map

```
x = -130                                   x = 0                                     x = 130
z = 90  ┌──────── park fence (hedge) ─────── Südtor ──────── park fence ───────────────────────┐
        │ Kurmuschel   Fischbude  Eisdiele  Vorplatz  Kiosk   Souvenirs        Bootsverleih   │
z = 108 │ ═════════════════════ Strandpromenade (paved, benches, lamps) ═══════════════════  │
        │  Piratenschiff-   ░░ dunes ░░ ┃boardwalk┃ ░░ dunes ░░ ┃boardwalk┃ ░░ dunes ░░  Hafen │
        │  Spielplatz       ░░░░░░░░░░░ ┃         ┃ ░░░░░░░░░░░ ┃         ┃ ░░░░░░░  (quay) │
z = 135 │ Felsen   Volleyball  Strandkörbe   ┃ Seebrücke   Strandkörbe  Sandburgen  ┃jetty┃ M │
        │ (rocks)        Rettungsturm        ┃ (pier)      Strandbar               ┃boats┃ o │
z ~170  │ ╲ rocky   ~~~~~ shore (surf) ~~~~~~┃~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~   basin   l │
        │  point      Buhne                  ┃                 Buhne                       e │
        │    ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ ┃ ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ ╲_______╱ │
        │      Sandbank (seals)              ┃                               Leuchtturm      │
z = 245 │ ~~~~~~~~~~~~~~~~~~~~~~~~~~~ Brückenkopf (pavilion, landing) ~~~~~~~~~~~~~~~~~~~~~~ │
z = 262 │ o ─ o ─ o ─ o ─ o ─ o ─ o ─ o  buoys: the boats' limit ─ o ─ o ─ o ─ o ─ o ─ o ─ o  │
z = 270 └──────────────────────────── the open sea to the horizon ──────────────────────────┘
```

| Place | Where (x, z) | Notes |
|---|---|---|
| Südtor (the park's south gate, now the gate to the coast) | (0, 90) | visitors still arrive here |
| Vorplatz (round, r 6 m) | (0, 100) | sign "MÖWENBUCHT", info board, bicycles |
| Strandpromenade (main path, 5 m, east–west) | z ≈ 108, x −124..124 | benches facing the sea, lamps |
| Kurmuschel (music shell) | (−82, 99) | benches in rows (phase 3: concerts) |
| Fischbude / Eisdiele / Kiosk / Souvenirs | (−44, 99) / (−22, 99) / (24, 99) / (48, 99) | stands (phase 2) |
| Dunes with beach grass, sand fences | z 112..135 | up to 2.5 m high |
| Boardwalks over the dunes (wooden decks) | x −60, 0, 50 | |
| Piratenschiff-Spielplatz | (−98, 124) | a wooden pirate ship to climb |
| Beach (sand) | z 135..shore | Strandkörbe in rows (seats) |
| Beachvolleyball court | (−52, 148) | phase 3 |
| Rettungsturm (lifeguard tower) | (−22, 160) | |
| Strandbar | (24, 142) | phase 2 |
| Sandburgenplatz | (58, 152) | phase 3 |
| Seebrücke (pier, 4 m wide, 1.6 m above the water) | x 0, z 138..238 | piles, lamps, benches |
| Brückenkopf (pier head: pavilion, landing steps, telescope) | (0, 244) | |
| Felsen (rocky point, west) | x < −96, z 140..205 | rock, not walkable |
| Buhnen (wooden groynes into the sea) | x −64 and 36 | |
| Hafen (quay, paved) | (96, 140) | Bootsverleih, Fischkutter |
| Bootssteg (jetty with the boats) | from the quay (96, 147) south to (96, 178) | pedal and rowing boats moored |
| Mole (stone breakwater, walkable) | (124, 140) south to (124, 214), west to (100, 228) | |
| Leuchtturm (red and white) | (96, 230) | phase 3: climb it |
| Sandbank with seals | (−58, 226) | reachable by boat |
| Buoys | z 262 and x ±124 | where the boats must turn |

Shore line: a bay, deepest in the middle (z ≈ 176 at x 0, ≈ 166 at the sides). The beach falls
from 1 m at the dunes' foot to the water; the sea floor sinks to 3 m below the surface 30 m out.
The sea plane goes on to the horizon (also in front of the Westpark's and the Oststadt's south
edge, which become a seaside town and a cliff). Waves and a strip of surf along the shore.

## Boats (phase 1)

- Cars of their own kinds (`CarSpecs`: `pedalo` "Tretboot", `rowboat` "Ruderboot", `water`):
  driven like the cars (gas, steer; on touch the pedals and the stick), only on water inside the
  buoys and away from the pier, the mole, the jetty and the sandbank. Slow (pedal boat ~2.5 m/s,
  rowing boat ~3 m/s), they glide on and turn slowly; they bob on the waves; no engine sound,
  splashes.
- They lie at the jetty in the harbour: east of it six side by side with the stern to the planks
  and the bow out into the basin (gas takes them straight out), west of it two along it.
  Getting in from the jetty (or the beach) like a car ("Einsteigen: Tretboot"); getting out only
  where there is land or a deck within reach: on open water there is no "Aussteigen", pressing
  it says "Hier ist kein Land. Fahr an einen Steg oder an den Strand, um auszusteigen."
- The rowing boat shows the oars moving, the pedal boat its paddle wheel.
- Dry inside (2026-10-23): the hull sits 8 cm below its origin's water line, so floorboards
  (`CoastModels.BOAT_SOLE`) lie above the water and the stern and bow are closed boards; the
  seats and the driver's seat height sit above them. The park's pond boats use the same rowing
  boat.
- Phase 1: free to use. Later the Bootsverleih asks a fee (phase 4: Bootsverleiher Ole).

## People (the vendors and hosts since phase 2; quests and stories in phase 4)

All live at the coast (`"coast": true`) and stay there.

| Who | Role | Post |
|---|---|---|
| Bootsverleiher Ole | boat rental, pedal-boat race host | jetty |
| Fischerin Gesche | the fishing cutter, sells fresh fish, buys what you catch | quay |
| Leuchtturmwärter Hinnerk | the lighthouse, sea stories, lighthouse climb | lighthouse |
| Rettungsschwimmerin Svenja | lifeguard tower, swimming flags | tower |
| Souvenir-Sönke | Souvenirs: buys shells and amber | promenade |
| Fischbrötchen-Uwe | Fischbude | promenade |
| Eis-Giulia | Eisdiele | promenade |
| Strandbar-Piet | Strandbar, Beachvolleyball host | beach |
| Kiosk-Inge | Kiosk (beach toys), Flaschenpost hints | promenade |
| Opa Fietje | sandcastle master | Sandburgenplatz |
| Kapellmeister Klaus | sea shanties on the guitar in the Kurmuschel (15–20 h) | Kurmuschel |
| Visitors | bathers, walkers, children with buckets; families on the beach | |
| Animals | gulls (playable like the ravens: hop, short flight), seals on the sandbank, crabs on the beach | |

## Fishing, beach stands, food (phase 2, done)

- **Angeln** with a rod (`fishing_rod`, also at the Strandkiosk; the **Brandungsangel**
  `sea_rod`, tier 2, at Gesche's cutter: bites come sooner) at nine places (`CoastSpots.FISHING`):
  four on the pier head, three on the mole, two on the quay; and from a **rowing boat** lying
  still on the water ("Angeln" while sitting, `BoatFishing`). As in the Nordwald: the float on
  the water (`FishingLine`) twitches now and then; when it goes under, "Aktion" within 1.6 s;
  too early costs the try. The catch flies out of the water. What bites depends on the place
  (`Gathering.CATCH`): pier and mole herring, mackerel, plaice, cod, rarely a lobster, now and
  then an old boot; the harbour more herring and boots; the boat the bay's plaice and cod, the
  best chance of a lobster.
- **Sammeln** on the beach: "Muscheln sammeln" at shell spots along the water's edge (two shells,
  12 % a piece of amber), regrowing after a day.
- **Stands** (vendors in brackets): Fischbude (Uwe: Fischbrötchen, Backfisch, Limonade; buys
  herring and mackerel), Eisdiele (Giulia, Gianni's cousin: Spaghettieis, Softeis, Eis),
  Strandkiosk (Inge: water, lemonade, chocolate, rods), Souvenirs (Sönke: sells Muschelketten,
  buys shells, amber and chains), Strandbar (Piet: Kokos-Shake, lemonade, cola, milkshake;
  stools at the counter), Fischkutter "Möwe" (Gesche at the quay: buys every fish, a lobster for
  15 €; sells the surf rod). Räucher-Fiete at the castle takes sea fish too.
- **Looks of the stands** (2026-10-23, built from `StallParts`, the Kirmes booths' level of
  detail): beach huts of painted boards in the stand's light colour, white corner posts, a gabled
  roof, a counter with framed panels, a scalloped striped awning (fluttering) with lights under
  its edge, the name board with a crest, pennants along the eaves, a pavement sign and a big
  symbol on the ridge (fish, ice cone, beach ball, shell, ship's wheel). Goods by kind: fish on
  ice and rolls, a glass case of ice tubs and cones, sweets, papers, drinks, swim rings and
  buckets, shell chains, little lighthouses, a postcard rack and captain's hats, lifebuoys and
  crossed oars at the boat rental. The beach bar got lights round its roof, pennants, price
  boards, crates, a barrel and a cocktail on the roof.
- The coast's people are in the cast from phase 2 on (`Cast.COAST`), the hosts at their posts.
- **Lagerfeuer mit Kiste** on the beach below the rocks (−80, 158), as in the Nordwald: three
  log seats, "Am Lagerfeuer kochen" (the campfire's recipes) and "Lagerkiste öffnen" (the shared
  storage chest, `GameState.storage`, the same as the Nordwald's). **Treibholz** lies along the
  water's edge ("Treibholz sammeln": 3 twigs, regrows after a day) for the fire. Sea-fish
  recipes: Heringsspieß (2 herring + twig), gegrillte Makrele (mackerel + twig), gebratene Scholle
  (plaice + twig), Fischsuppe (cod + herring + twig, makes 2), Hummer-Festmahl (lobster + 2
  twigs); the cutter buys them too.
- **Benches** (2026-10-22, more of them): beside the stands' paths facing the stands, at the
  dune foot facing the sea, both sides of the pier, the mole's basin side and the quay; every
  one reachable from the Südtor.

## Minigames and attractions (phase 3)

Shipped in two parts (the retro of the castle's games: not eight at once). Part 1 (done):

| Game | Host | How it plays | Pays |
|---|---|---|---|
| Tretbootrennen | Ole (at the boat rental) | in a pedal boat against two others round three big yellow buoys, 1, 2, 3 (the next one blinks and has the light pillar, a pointer shows the way when it is behind the boat; within 6 m counts, a buoy out of turn does not) and back under the banner "ZIEL"; only stick and pedals on the screen | 3 € for the win, 1 € second; 1 € stake |
| Steine flitschen | nobody (beach, x −30) | held, the arm swings from steep to flat and back, and rings on the water show where the stone would touch it: one close by when steep, up to ten far out at 10°, few when too flat. Let go, it skips just that often; the camera flies along. Dragging turns the throw. Three stones, the best counts | – |
| Leuchtturm | Hinnerk | up to the gallery, once round the bay with the names of the places; dragging looks about | 0,50 € |
| Münzfernrohr | – (pier head) | forty seconds through a round brass eyepiece; dragging turns it. Five sights are named and counted when they come into the middle: seals, lighthouse, cutter, rescue tower, volleyball court | 0,20 € |

Part 2 (done):

| Game | Host | How it plays | Pays |
|---|---|---|---|
| Sandburg bauen | Opa Fietje (sandcastles) | behind the castle one swings a bucket to and fro, its shadow runs over the sand. "Stülpen!": it comes down where it is and the storey stays there. The next must stand on the last (within 16 cm); up to 36 cm beside it, it slides off and takes the top along. Right in the middle: a wreath of shells. For a high tower there is a ladder. The tide comes in behind and ends it after 45 s | joy; 8 storeys for the goal |
| Beachvolleyball | Strandbar-Piet | from the side line: a ring in the sand shows where the ball lands, its shadow runs there and so does the player. Played down at the arms (0.7 to 1.45 m) it goes back flat into a corner, where Piet often starts too late; higher or lower it is only just saved. A swing too early costs half a second. First to 5 | 2 € for the win |
| Möwenalarm | Fischbrötchen-Uwe | behind the counter with a tea towel, three rolls in front. Gulls come in over the path; a tap on the gull (or the roll, keys 1–3, arrows) flicks the towel there; from 42 % of its way on the gull flees, before that the towel only waves. An unguarded gull carries the roll off. 45 s, they come faster | 1 € for two rolls, 3 € for all three |
| Angelwettbewerb | Fischerin Gesche | 90 s on the pier head with your own rod, fishing as always; Gesche beside you with a float of her own; leaving the pier head ends it | 3 € for the win; 1 € stake |

The seals' photo goes to phase 4 (with the seals as animals and a quest).

Attractions: a coin telescope on the pier head (zoom view), concerts in the Kurmuschel, a message
in a bottle (secret), napping in a Strandkorb, the lighthouse beam at night.

Every game follows the `minigame-design` skill.

## Stories, quests, achievements (phase 4, done)

- **Flaschenpost** (across the coast and the castle): a message in a bottle lies on the beach by
  the rocks. Forty years ago a boy called Fiete threw it: he wanted to build the biggest
  sandcastle in the world and to smoke fish on a real castle one day. Opa Fietje knows him: his
  nephew, Räucher-Fiete at the Ritterburg ("kommt von der Küste und vermisst sie ein bisschen").
  Fiete reads his own letter and sends his uncle his best smoked fish; he will visit on Sundays.
  15 €, achievement "Flaschenpost".
- **Leuchtfeuer**: after the lighthouse's view Hinnerk tells that the lens has a crack and the
  tower stays dark at night (the beam stays off from then on). Schmiedin Brunhild at the castle
  makes a new lens (the cracked lens, a piece of amber, ore; 2 €; a recipe only at this step).
  Back at Hinnerk the beam turns again. 10 €, achievement "Leuchtfeuer".
- **Single quests**: five herring for Uwe, six forest berries for Giulia's sauce, two pieces of
  amber for Sönke, six shells for Klaus's rattle, Svenja's sunglasses in the dunes (they glitter
  once she asked), Ole's pedal boat that drifted onto the beach by the rocks (boarded from the sand
  and taken to the jetty), a photo of the seals for Hinnerk (from a boat close to the sandbank:
  "Robben fotografieren").
- **Seals** on the sandbank breathe, rock now and then and call ("ö-ö") when someone is near.
- **Achievements** (16): Leinen los!, Kapitän, Petri Heil an der Küste, Hummer!, Bernsteinjäger,
  Tretboot-Champion, Flitzpiepe, Sandburgbaumeister, Volleyball-Ass, Möwenschreck, Angelkönig,
  Leuchtturmblick, Robbenfotograf, Flaschenpost, Leuchtfeuer; hidden: Ein Paar Gummistiefel (two
  old boots fished).

## Phases

Status: phases 1–4 shipped (2026-10-22), the voices (phase 5) on 2026-12-09. The south of the city park (its street and the tall houses)
gave way to the bay; the houses south of the Westpark end at a cliff west of the bay, a little
harbour town lies east of it; the sea is on the horizon from every area.

1. **Walkable area** (done): grid rows for the coast, the area (CoastArea, CoastMap, CoastBuilder,
   Coast, CoastBackdrop), the Südtor as its gate, promenade, dunes, beach with Strandkörbe,
   pier, harbour with jetty and mole, lighthouse (model), rocks, groynes, sandbank, buoys, the sea
   to the horizon with surf, pedal and rowing boats to drive, gulls, visitors, the map.
2. Fishing, gathering, stands and food (done).
3. Minigames and attractions (done, in two parts).
4. People, quests, stories, achievements (done).
5. Voices (done, 2026-12-09, doc/voices.md): the eleven people with native German library voices
   (Uwe a dry North German, Giulia with an Italian accent, Inge an older woman, Hinnerk an old
   raspy sea dog, Opa Fietje a warm grandpa, Klaus deep and hearty, Gesche smoky, Ole calm North
   German, Svenja, Sönke, Piet laid-back): everyday lines, small talk, shop calls, quests, the
   Flaschenpost and Leuchtfeuer stories and the hosts' lines in the games; the message in a
   bottle is read by a boy's voice.
