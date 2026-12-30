class_name AmmoBox
extends Interactable
## A box of ammunition (partE §1.3: "the partner brings one to a raid"). E = two loads for every firearm he carries.
## Missions put one at the starting point of a raid; in a long fight a partner puts his own down (CombatDirector).
##   AmmoBox.place(parent, position)         # two helpings
##   AmmoBox.place(parent, position, 4)

const HELPINGS: int = 2

var helpings: int = HELPINGS


## Puts a box on the floor under [param at].
static func place(parent: Node, at: Vector3, uses: int = HELPINGS, yaw: float = 0.0) -> AmmoBox:
	var box: AmmoBox = AmmoBox.new()
	box.name = "AmmoBox"
	box.helpings = uses
	parent.add_child(box)
	box.global_position = at
	box.rotation.y = yaw
	return box


func _ready() -> void:
	super()
	kind = KIND_USE
	range_m = 1.7
	hold_seconds = 0.0
	prompt_key = "COMBAT_PROMPT_TAKE_AMMO"
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = GearModelBuilder.get_mesh(&"ammo_box")
	mesh.visibility_range_end = 45.0
	add_child(mesh)
	interaction_completed.connect(_on_taken)


func _on_taken(actor: Node) -> void:
	var loadout: PlayerLoadout = actor.get("loadout") as PlayerLoadout if actor != null else null
	if loadout == null:
		return
	if not loadout.take_ammo_box():
		loadout.notify("COMBAT_NOTE_AMMO_FULL")
		return
	CombatAudio.play_ui(self, &"reload_pistol")
	helpings -= 1
	if helpings <= 0:
		enabled = false
		queue_free()
