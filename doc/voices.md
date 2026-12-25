# Voices

Owner's wish (2026-10-17): characters speak their lines, made with ElevenLabs. Started with
Kiosk-Kemal and the Stadtpark's adults on the free plan (premade voices); on 2026-10-18 the
owner took the Starter plan (30 000 credits a month), and every named person in all areas got
a voice: the Stadtpark keeps its premade voices, the children, the Nordwald, the Kirmes and
the Oststadt have native German library voices (some with a regional accent: Bavarian and
Austrian in the forest, Berlin at the currywurst stand, Saxon and Swabian at the fair).
Only Pantomime Pierre stays silent.

How to make and remake clips (API, voices, prompts, costs, pitfalls): the skill
`.claude/skills/elevenlabs-voices/SKILL.md`.

## Files

| What | Where |
|---|---|
| Voices (voice id, model, settings, design prompt) and lines | `tools/voices/voices.json` (`tools/` has a `.gdignore`, Godot skips it) |
| What each clip was made from (voice, model, settings, text) | `tools/voices/generated.json` (written by the script) |
| Clips, mp3 44.1 kHz 64 kbit/s mono, ~15–40 KB each | `assets/voice/<speaker>/<key>.mp3`, key = first 12 hex of md5(line without „“) |
| Generator | `scripts/voices.py` (sync, check, generate, design, create, say, credits, voices) |
| The lines a person says outside quests | `VoiceLines.of(id)` (`src/core/voice_lines.gd`), dumped by `tests/voice_lines_dump.gd` for `sync` |
| Playback | `src/autoload/voice.gd` (autoload `Voice`) |
| API key | `~/.config/elevenlabs/api_key` (chmod 600, never in the repo) |

## On the web

The clips are 70 of the game's 76 MB, so the web page does not wait for them: the web export leaves them
out, `tools/pack_voices.gd` packs them into `voices.pck` beside it (`scripts/export.sh web`, `Dockerfile`), and
`Voice` fetches that file while the world is built (console: `BANKFREI voices in … ms`). Until it is there,
`Voice.has_clip` finds nothing and lines are only read. The Android app and the test export
(`WebTests`) contain the clips.

## In the game

- `UI.dialog(title, text)` calls `Voice.dialog`: the speaker is the Cast person whose display
  name is the title (`Voice.speaker_of`); every quoted part „…“ of the text with a clip is played in turn, a text
  without quotes as a whole. Titles that are not Cast people: `Voice.SPEAKERS` (the ghosts
  Gisbert and Hedwig, the drive-in's intercom = Burger-Bodo, the message in a bottle = a boy's
  crowd voice); an anonymous person registers their name with their crowd voice
  (`Voice.register`, from `Actor.setup`), so "Kind Lia" and "Besucherin Klara" speak in dialogs.
- Several speakers in one dialog: `Voice.lines([[speaker, text], …])` queues them (the family on
  the drive-in's back seat, `DriveIn.FAMILY_VOICES`). Narration in brackets has no clip and stays silent. Closing or
  replacing the dialog stops the voice.
- `Actor.say` calls `Voice.say`: the clip plays from an `AudioStreamPlayer3D` on the speaker
  (unit size 10 m, silent beyond `Voice.HEAR` = 40 m), not while a dialog is speaking. Beyond
  40 m from the camera the bubble isn't shown either (it looked like a missing voice).
- Anonymous people speak with a crowd voice (Cast `"voice"`, `Actor.voice()`): `volk_frau_jung`,
  `_mittel`, `_alt`, `volk_mann_…` by sex and age (`VoiceLines.crowd`), `volk_maedchen` and
  `volk_junge` for children. They have all the common lines (`VoiceLines.of` → `_crowd_lines`).
- Common reactions (applause, a horn, a vendor serving: `VoiceLines.pick`): the crowd says any
  of them, a named person always the same one, so each person needs only one clip per set. A
  named person waves back with one of their greetings and answers a chat with their own small
  talk (`VoiceLines.wave_back`, `reply`); role lines (Thorsten's phone, Kalle's litter, Mia's
  dogs, the vendors' thanks and the dog begging) are in `VoiceLines._reactions`.
- `DriveJob.radio` (a driving job's host, wherever they are) calls `Voice.radio`: played like a
  dialog line, queued after the line before it; the text goes into the job's panel
  ("Funk · Taxi-Tanja: „…“"); a job without a host speaks with `DriveJob.radio_voice` (the
  garbage round's depot: `volk_frau_mittel`). These lines are tagged `"where": "radio/minigame"` in voices.json.
  A taxi passenger in the back seat speaks the same way (`DriveJob.passenger_line`) with their
  crowd voice; getting in they name the street („Zur Lindenstraße, bitte!“, `TaxiJob.to_street`),
  the house number is on the map. A radio line waits for a bubble that is speaking.
- A line without a clip is silent, so voicing grows line by line. Volume: Lautstärke × Stimmen
  (setting `voice`, slider "Stimmen" in Einstellungen).
- Shop.interact picks the advert once, so the bubble and the dialog show (and speak) the same
  line; the dialog's voice replaces the bubble's.

## Voiced lines

- Everybody: greetings, work lines, small talk, shop calls, hungry/sad, quest dialogs and the
  hosts' lines in the minigames (voices.json has who has which voice: `premade` or `library`;
  `direction` adds an audio tag for the voice itself, e.g. Bruno's troll voice, Claudette's
  French and Gianni's Italian accent). Not voiced: Pantomime Pierre (a mime), the animals,
  "Zzz …", narration in brackets, machines (the vending machine) and lines with changing numbers.
  Random visitors and customers speak with the crowd voices.
- Crowd voices (2026-10-20): the owner heard speech bubbles without a voice and silent taxi
  passengers. A 4-minute park run showed 112 of 174 bubbles without a clip: common lines
  (applause, chat replies, waving, a horn, the vendors' thanks), Thorsten's phone calls and the
  anonymous people. Eight crowd voices from the library (Ava, Irene, Carlotta as an older woman,
  Ben, Otto, Opa Johann, Emmy and Knurps for the children) and the common lines for every named
  person: 927 clips for 7 870 credits.
- The Ritterburg (2026-10-20): 25 people with native German library voices (Morwen an ancient
  narrator, Fiete North German, Sepp Austrian, Walburga a witch voice, Kasimir a helium
  character voice for the child), 345 clips for 6 474 credits on the Starter plan; Zambini's and
  Esmeralda's new story lines too.
- The Möwenbucht and the gaps (2026-12-09, new month's credits): the coast's eleven people
  (Cast.COAST, native German library voices, see doc/moewenbucht.md) with everyday lines, quests,
  stories and their games' lines; the ghosts Gisbert (an eccentric character voice) and Hedwig
  (a high aristocratic one), both with a `[ghostly …]` direction. A full scenario run with
  `VOICE_LOG=1 VOICE_SAY_LOG=1` found the silent rest: the generic greetings of people without own
  ones (`Conversations.GREET`, also for every crowd voice), anonymous people in quests (Lia's
  teddy, Finn's Kasper: dialogs found no speaker for "Kind Lia"), jumping aside from a car
  (`VoiceLines.DODGE`, a named person always the same one), waking up
  (`PlayerController.WAKE_LINES`, for everybody the player can play), Peggy's photo wish (now
  "Mach ein Foto von mir vor dem Brunnen!", `PhotoGame.ask_line`), Esmeralda's teddy hints,
  Zambini's revealed numbers (1–31, 1–10), Sascha's prize counter (the ticket count moved into
  brackets), the drive-in's intercom and the family's orders, the garbage depot's radio and the
  message in a bottle. About 1 110 clips for ~11 800 credits (coast and ghosts 5 552, the rest 6 254).
- The rebuilt minigames (2026-12-24): 22 new short lines of fourteen hosts ("Zu hoch!", "Lauf, Balu!",
  "Gustav! Pfui, du Gierschlund!"), 9 old ones gone (they called out the moment). 259 credits.
- Kemal got two new greetings, Robin four (Robin's lines are in voices.json without a voice yet).
- Small talk ("Plaudern", chats between people): every named person in all areas has four own
  lines (Cast `smalltalk`, `Cast.smalltalk`; visitors keep the common ones).
- Stage directions ("(verbeugt sich)", "…") and lines with numbers that change (prices, counts)
  are not voiced.

`tests/unit/test_voices.gd` fails when a voiced speaker gets a line outside quests without a
line in voices.json (`sync`), a voiced line is no longer in `src/` (text changed), or a line
has no clip.

## Adding a character

1. Add the voice to `voices.json` (a premade voice id, or a voice made in the ElevenLabs web
   app, see the skill), then `scripts/voices.py sync <id>` takes the lines from `VoiceLines`.
   Quest lines by hand (see the skill: collect them from a scenario run); `say` for mood tags.
2. `scripts/voices.py check`, then `scripts/voices.py generate <speaker>`.
3. Run `scripts/test.sh unit`, add the character to `tests/scenarios/voices.gd`.
