class_name CoastLighthouse
extends Lookout
## Up the lighthouse with keeper Hinnerk (doc/moewenbucht.md): the camera climbs to the gallery and goes once round
## the bay (the pier, the beach, the sandbank with the seals, the open sea, the park behind the dunes).
## "Leuchtturmblick".

const GALLERY := 16.4           # the gallery's floor above the mole
const RING := 2.1               # standing on the gallery, this far from the middle

var top := Vector3.ZERO


func _init() -> void:
	title = "Leuchtturm"
	host_id = "hinnerk"
	cost = 50
	stat = "lighthouse_view"
	ending = "Was für ein Blick! Die Seebrücke, die Robben auf der Sandbank und hinter den Dünen der Stadtpark."
	from_yaw = -PI * 0.5
	to_yaw = -PI * 0.5 - TAU
	length = 26.0


func describe() -> String:
	return "Hinauf auf den Leuchtturm der Möwenbucht, einmal rundherum über Bucht und Meer. 0,50 €."


func goal_done() -> bool:
	return GameState.stat("lighthouse_view") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.coast != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Auf den Leuchtturm (%s)" % GameState.format_money(cost)


func begin() -> void:
	var p := CoastLayout.place("lighthouse")
	top = Vector3(p.x, CoastLayout.MOLE_Y + GALLERY + 1.6, p.y)
	signs = [["Seebrücke", Vector3(CoastLayout.PIER_HEAD.x, 6, CoastLayout.PIER_HEAD.y)], ["Robbenbank", Vector3(CoastLayout.SANDBANK.x, 1.5, CoastLayout.SANDBANK.y)],
		["Strand", Vector3(10, 3, 160)], ["Hafen", Vector3(96, 5, 158)], ["Stadtpark", Vector3(0, 18, 40)], ["Kirmes", Vector3(-260, 30, 0)],
		["Offenes Meer", Vector3(60, 1, 620)]]
	host_say("Hundertsechzehn Stufen. Halt dich am Geländer fest!", 3.0)
	start_view()


func eye_at(a: float) -> Vector3:
	return top + _dir(a, 0.0) * RING


## Up over the harbour and the beach, not over the empty sea.
func climb_at(k: float) -> Array:
	var u := smoothstep(0.0, 1.0, k)
	var a := from_yaw - 2.0 * (1.0 - u)
	var ring := Vector3(top.x, lerpf(top.y - GALLERY + 0.6, top.y, u), top.z) + _dir(a, 0.0) * lerpf(9.5, RING, u)
	var p := _start.lerp(ring, smoothstep(0.0, 0.35, k))
	return [p, p + _dir(a, lerpf(-0.05, tilt, u)) * 40.0]
