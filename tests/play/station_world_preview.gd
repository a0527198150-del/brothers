extends Node
## Pictures of the station game inside the real world (not part of the game):
##   xvfb-run godot --path . --rendering-driver opengl3 res://tests/play/station_world_preview.tscn -- --shots=lobby,cells --out=/tmp/shots

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
const NEW_GAME: GDScript = preload("res://ui/menus/new_game.gd")
## shot -> [eye (station local), looks at (station local), hour].
const VIEWS: Dictionary[String, Array] = {
	"lobby": [Vector3(3.6, 2.2, -1.6), Vector3(-2.6, 1.0, -4.6), 11.0], "cells": [Vector3(-7.6, 2.1, -13.4), Vector3(-9.6, 1.1, -21.0), 11.0],
	"corridor_east": [Vector3(2.0, 2.1, -8.9), Vector3(12.0, 1.2, -8.6), 11.0], "corridor_west": [Vector3(-2.0, 2.1, -8.7), Vector3(-12.0, 1.0, -8.9), 11.0],
	"garage": [Vector3(6.5, 2.4, -17.0), Vector3(0.4, 1.1, -12.6), 11.0], "board": [Vector3(-3.9, 2.0, -8.0), Vector3(-5.1, 1.9, -10.0), 11.0],
}

var world: GameWorld = null
var link: StationLink = null
var camera: Camera3D = null
var out: String = "/tmp/shots"
var shots: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=").split(",")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	NEW_GAME.apply_new_game("יוסף חיים", "שגיא")
	for id: StringName in [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4", &"m_1_1", &"m_1_2", &"m_1_3"]:
		MissionManager.completed_missions.append(id)
	TimeWeather.set_clock_paused(true)
	world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.capture_mouse = false
	world.restore_saved_state = false
	world.record_world_state = false
	world.stream_with_threads = false
	add_child(world)
	await get_tree().process_frame
	link = get_tree().get_first_node_in_group(StationLink.GROUP)
	world.station.set_run_down(false)
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(camera)
	camera.current = true
	for shot: String in shots:
		await _take(shot)
	get_tree().quit()


func _frames(count: int) -> void:
	for _n: int in count:
		await get_tree().process_frame


func _look(eye: Vector3, target: Vector3) -> void:
	camera.global_position = eye
	camera.look_at(target)
	camera.current = true


func _take(shot: String) -> void:
	if VIEWS.has(shot):
		var view: Array = VIEWS[shot]
		TimeWeather.set_hour(view[2])
		if shot == "cells" or shot == "lobby":
			for index: int in 6:
				StationOps.booking.add_arrest({"look_seed": 100 + index * 37, "charges": ["theft"]})
			for record: Dictionary in StationOps.booking.records.duplicate():
				if str(record["stage"]) == "scene":
					StationOps.booking.load_in_car(StationData.i(record["id"]))
			for id: int in StationOps.booking.deliver_car().slice(0, 4):
				StationOps.booking.auto_book(id, 8)
		_look(world.station.to_global(view[0]), world.station.to_global(view[1]))
	match shot:
		"toasts":
			_look(world.station.to_global(Vector3(3.0, 2.2, 14.0)), world.station.to_global(Vector3(0.0, 2.5, 0.0)))
			StationOps.notice.emit("NOTICE_ARREST", {"name": "קורט ווקר"})
			StationOps.notice.emit("NOTICE_SEARCHED", {"items": "ארנק, כרטיס אוטובוס, שעון גנוב"})
			StationOps.notice.emit("NOTICE_EVIDENCE", {"name_key": "EV_LEDGER"})
			RankSystem.add_xp(&"debug", 150)
			await _frames(70)
		"chapter":
			_look(world.station.to_global(Vector3(3.0, 2.2, 14.0)), world.station.to_global(Vector3(0.0, 2.5, 0.0)))
			link.toasts.show_card(tr("CHAPTER_NUMBER_1"), tr("CHAPTER_TITLE_1"), tr("CHAPTER_LINE_1"))
			await _frames(70)
		"hotspot", "jimmy", "club":
			TimeWeather.set_hour(22.0 if shot == "jimmy" else 12.0)
			var at: Vector3 = StationOps.city.get_spot_position(&"hs_0_1") if shot == "hotspot" else StreetPoints.JIMMY_CORNERS[0]["at"] if shot == "jimmy" else link.get_location(&"loc_club")
			world.player.global_position = at + Vector3(0.0, 0.4, 9.0)
			world.streamer.update_now()
			await _frames(6)
			if shot == "hotspot":
				link.hot_spots.spawn(&"hs_0_1")
			await _frames(40)
			var who: Node3D = link.hot_spots.active["men"][0] if shot == "hotspot" else link.street.jimmy if shot == "jimmy" else link.street.gavriel
			if who == null:
				print("nobody at ", shot)
				return
			_look(who.global_position + Vector3(2.0, 1.9, 4.2) * (1.4 if shot == "hotspot" else 0.8), who.global_position + Vector3(0.0, 1.1, 0.0))
	await _frames(50)
	get_viewport().get_texture().get_image().save_png("%s/w_%s.png" % [out, shot])
	print("shot ", shot)
