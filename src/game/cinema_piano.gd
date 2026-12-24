class_name CinemaPiano
extends RefCounted
## The piano to the silent film (CinemaFilm): a rag for the chase, tiptoeing in the park, a tremolo under the cards and
## something slow for the morning. Notes are semitones above middle C, bars have eight sixteenths.

const PACE := {"title": 0.128, "park": 0.155, "chase": 0.108, "race": 0.092, "end": 0.2}      # seconds a sixteenth
const LOUD := -15.0
## Sixteen bars: [bass, fifth, chord], {sixteenth: melody}.
const RAG := [
	[[-24, -29, [-8, -5]], {0: 16, 1: 19, 3: 16, 4: 12, 6: 14, 7: 15}],
	[[-24, -29, [-8, -5]], {0: 16, 2: 19, 3: 24, 5: 19, 6: 16}],
	[[-17, -22, [-7, -1]], {0: 14, 1: 17, 3: 14, 4: 11, 6: 12, 7: 13}],
	[[-17, -22, [-7, -1]], {0: 14, 2: 17, 3: 23, 5: 17, 6: 14}],
	[[-17, -22, [-7, -1]], {0: 23, 1: 21, 3: 19, 4: 17, 6: 14}],
	[[-17, -22, [-7, -1]], {0: 11, 1: 14, 3: 17, 4: 19, 6: 21}],
	[[-24, -29, [-8, -5]], {0: 19, 1: 16, 3: 12, 4: 16, 6: 19}],
	[[-24, -29, [-8, -5]], {0: 24, 2: 19, 4: 18, 5: 19, 6: 20, 7: 21}],
	[[-24, -29, [-8, -2]], {0: 22, 1: 19, 3: 16, 4: 22, 6: 19}],
	[[-24, -29, [-8, -2]], {0: 24, 1: 22, 3: 19, 4: 16, 6: 19}],
	[[-19, -24, [-3, 0]], {0: 21, 1: 17, 3: 12, 4: 21, 6: 17}],
	[[-18, -24, [-3, 0]], {0: 21, 1: 18, 3: 15, 4: 21, 6: 18}],
	[[-17, -24, [-8, 0]], {0: 19, 1: 16, 3: 24, 4: 19, 6: 16}],
	[[-15, -20, [-8, 1]], {0: 19, 1: 16, 3: 13, 4: 21, 6: 19}],
	[[-22, -17, [-6, 0]], {0: 18, 1: 14, 3: 21, 4: 17, 5: 14, 6: 11}],
	[[-24, -17, [-8, -5]], {0: 12, 1: 16, 2: 19, 4: 24}],
]
## On tiptoe: four bars.
const SNEAK := [{0: -15, 2: -8, 4: -12, 6: -8}, {0: -15, 2: -8, 4: 9, 5: 8, 6: 9}, {0: -14, 2: -8, 4: -10, 6: -8}, {0: -17, 2: -13, 4: 8, 5: 7, 6: 8}]
const MORNING := [{0: [-12, 19], 2: 4, 3: 7, 4: 16, 6: 7}, {0: [-19, 21], 2: 5, 3: 9, 4: 17, 6: 9}, {0: [-17, 19], 2: 5, 3: 11, 4: 14, 6: 11},
	{0: [-12, 24], 2: 7, 3: 12, 4: 19, 6: 16}]
## The end of the race: caught.
const CAUGHT := {0: [-8, 12], 3: 11, 6: 10, 9: [-15, 9]}

var _last := ""


## Plays what stands in the score at the film's second `t`; call it every frame.
func play(t: float) -> void:
	for n: float in notes_at(t):
		Sound.note("piano", n, LOUD - (4.0 if n < 4.0 else 0.0))


## The notes that begin at `t`: none if this sixteenth has been played already.
func notes_at(t: float) -> Array:
	var r := CinemaFilm.reel_at(t)
	var reel: String = r[0]
	var u: float = r[1]
	var pace: float = PACE.get(reel, 0.07)
	var step := int(u / pace)
	var key := "%s %d" % [reel, step]
	if key == _last:
		return []
	_last = key
	return score(reel, step, u, r[2])


static func score(reel: String, step: int, u: float, secs: float) -> Array:
	var s := step % 8
	match reel:
		"title", "chase", "race":
			if reel == "race" and u > 9.7:
				var k := int((u - 9.7) / 0.092)
				return _list(CAUGHT.get(int(k / 3.0), [])) if k % 3 == 0 else []
			var bar: Array = RAG[int(step / 8.0) % RAG.size()]
			var out := _list(bar[1].get(s, []))
			match s:
				0: out.append(bar[0][0])
				4: out.append(bar[0][1])
				2, 6: out.append_array(bar[0][2])
			return out
		"park":
			if u > 5.65 and u < 7.0:      # up goes the bench
				return [roundf(lerpf(-3.0, 21.0, (u - 5.65) / 1.35))]
			return _list(SNEAK[int(step / 8.0) % SNEAK.size()].get(s, []))
		"end":
			if u > 8.0:
				return []
			return _list(MORNING[int(step / 8.0) % MORNING.size()].get(s, []))
		_:      # the cards: a tremolo
			if u > secs - 0.35:
				return []
			return [-17.0, 7.0] if step == 0 else [[7.0, 13.0], [10.0, 16.0]][step % 2]


static func _list(v: Variant) -> Array:
	return (v as Array).duplicate() if v is Array else [v]
