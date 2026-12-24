class_name Bottle
extends Interactable
## An empty deposit bottle lying around. Humans pick it up (25 ct at the machine).

var _mesh: MeshInstance3D


func _ready() -> void:
	super()
	radius = 1.6
	prompt_text = "Pfandflasche aufheben"
	var mi := MeshInstance3D.new()
	mi.mesh = PropModels.item("bottle")
	mi.rotation = Vector3(PI / 2, randf() * TAU, 0)
	mi.position.y = 0.05
	add_child(mi)
	_mesh = mi


## Put down upright, as people leave them for those who collect them: sticks out of the grass.
func stand() -> void:
	_mesh.rotation = Vector3(0, randf() * TAU, 0)
	_mesh.position.y = 0.21


func interact(actor: Actor) -> void:
	actor.add_item("empty_bottle")
	actor.play_anim("squat", 0.8)
	Sound.play("pickup")
	if not Gameplay.minigames["bottles"].active:      # the hunt counts at the top of the picture
		GameState.toast.emit("Pfandflasche eingesammelt (%d dabei)" % actor.inventory["empty_bottle"], "info")
	var w := actor.world
	w.remove_bottle(self)
	w.bottle_collected.emit()
