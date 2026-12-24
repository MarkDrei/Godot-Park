class_name BurgTower
extends Lookout
## Up the lookout tower with castellan Ottilie (doc/burg.md): over the whole map from the west past the south to the
## east (behind it is the rock). "Turmblick".

var top := Vector3.ZERO


func _init() -> void:
	title = "Aussichtsturm"
	host_id = "ottilie"
	cost = 50
	stat = "tower_view"
	ending = "Was für ein Blick! Bis zum Riesenrad der Kirmes und über die Dächer der Oststadt."
	from_yaw = -1.45
	to_yaw = 1.95
	length = 24.0


func describe() -> String:
	return "Hinauf auf den Aussichtsturm der Burg, mit Blick über die ganze Karte. 0,50 €."


func goal_done() -> bool:
	return GameState.stat("tower_view") > 0


func can_start(a: Actor) -> bool:
	return a.is_human() and not active and world.burg != null


func talk_option(_player: Actor, _npc: Actor) -> String:
	return "Auf den Aussichtsturm (%s)" % GameState.format_money(cost)


func begin() -> void:
	var p := BurgLayout.place("tower")
	top = Vector3(p.x, world.map.height_at(p.x, p.y) + BurgModels.TOWER_TOP + 2.3, p.y)
	var wheel := FairLayout.place("ferris_wheel")
	signs = [["Turnierplatz", Vector3(BurgLayout.LISTS.x, 6, BurgLayout.LISTS.y)], ["Burgmarkt", Vector3(-265, 5, -178)],
		["Kirmes", Vector3(wheel.x, 27, wheel.y)], ["Möwenbucht", Vector3(98, 24, 228)], ["Stadtpark", Vector3(10, 10, 5)],
		["Oststadt", Vector3(330, 26, -40)], ["Nordwald", Vector3(-10, 16, -175)]]
	host_say("Hundertzwölf Stufen. Aber die Aussicht lohnt sich!", 3.0)
	start_view()


## Outside the battlements, so they don't stand in the view.
func eye_at(a: float) -> Vector3:
	return top + _dir(a, 0.0) * 3.5


## Up along the tower's wall on the side of the yard, which sinks away below (the other side is the rock).
func climb_at(k: float) -> Array:
	var u := smoothstep(0.0, 1.0, k)
	var a := from_yaw + 1.6 * (1.0 - u)
	var ring := Vector3(top.x, lerpf(top.y - BurgModels.TOWER_TOP + 0.6, top.y, u), top.z) + _dir(a, 0.0) * lerpf(9.0, 3.5, u)
	var p := _start.lerp(ring, smoothstep(0.0, 0.35, k))
	return [p, p + _dir(a, lerpf(-0.05, tilt, u)) * 40.0]
