extends TestCase
## Traffic car: both variants, at most 6 draw calls, colour, brake lights.

const TRAFFIC_SCENE_PATH: String = "res://vehicles/traffic_car.tscn"
const MAX_DRAW_CALLS: int = 6


func test_variants_draw_calls_and_brake_lights() -> void:
	var car: TrafficCar = (load(TRAFFIC_SCENE_PATH) as PackedScene).instantiate() as TrafficCar
	add_child(car)
	assert_true(car.get_draw_call_count() > 0 and car.get_draw_call_count() <= MAX_DRAW_CALLS, "sedan draw calls %d" % car.get_draw_call_count())
	car.set_paint_color(Color(0.1, 0.5, 0.1))
	car.set_variant(TrafficCar.Variant.TAXI)
	assert_true(car.get_draw_call_count() <= MAX_DRAW_CALLS, "taxi draw calls %d" % car.get_draw_call_count())
	assert_eq(car.variant, TrafficCar.Variant.TAXI, "taxi variant")
	car.set_brake_lights(true)
	var tail: ShaderMaterial = null
	var mesh: ArrayMesh = car.mesh_instance.mesh as ArrayMesh
	for i: int in mesh.get_surface_count():
		if mesh.surface_get_name(i) == "tail":
			tail = car.mesh_instance.get_surface_override_material(i) as ShaderMaterial
	assert_not_null(tail, "tail lamp material")
	if tail != null:
		var on_value: float = tail.get_shader_parameter(&"brake_on")
		assert_eq(on_value, 1.0, "brake lights on")
		car.set_brake_lights(false)
		var off_value: float = tail.get_shader_parameter(&"brake_on")
		assert_eq(off_value, 0.0, "brake lights off")
	var other: TrafficCar = (load(TRAFFIC_SCENE_PATH) as PackedScene).instantiate() as TrafficCar
	add_child(other)
	other.set_variant(TrafficCar.Variant.TAXI)
	assert_true(other.mesh_instance.mesh == car.mesh_instance.mesh, "meshes shared per variant")
	car.queue_free()
	other.queue_free()
	await get_tree().process_frame
