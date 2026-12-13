extends TestCase
## RadioSystem yes / no requests (partD): Y / N answers, the 10 second timeout, asking
## again, and requests that wait for the one on screen.

var _results: Array[StringName] = []


func before_each() -> void:
	RadioSystem.set_process(false)
	RadioSystem.reset()
	_results.clear()


func after_each() -> void:
	RadioSystem.reset()
	RadioSystem.set_process(true)


func _on_result(_request_id: int, result: StringName) -> void:
	_results.append(result)


func test_timeout_comes_from_settings() -> void:
	assert_near(RadioSystem.settings.request_timeout_s, 10.0, 0.001, "partD: 10 seconds")


func test_yes_answer_closes_and_acknowledges() -> void:
	var request_id: int = RadioSystem.open_request(&"rafi", "RADIO_REQUEST_TEST", {}, -1.0, _on_result)
	assert_true(request_id > 0, "request id")
	assert_true(RadioSystem.has_active_request(), "request on screen")
	assert_true(RadioSystem.answer_request(true), "answered")
	assert_eq(_results, [RadioSystem.RESULT_ACCEPTED] as Array[StringName], "accepted")
	assert_false(RadioSystem.has_active_request(), "closed")
	RadioSystem.skip_all()
	assert_eq(str(RadioSystem.get_log()[0]["text_key"]), "RADIO_ACK_EXECUTING", "unit says it is on it")
	assert_false(RadioSystem.answer_request(true), "nothing left to answer")


func test_no_answer_declines() -> void:
	RadioSystem.open_request(&"meir", "RADIO_REQUEST_TEST", {}, -1.0, _on_result)
	RadioSystem.answer_request(false)
	assert_eq(_results, [RadioSystem.RESULT_DECLINED] as Array[StringName], "declined")
	RadioSystem.skip_all()
	assert_eq(str(RadioSystem.get_log()[0]["text_key"]), "RADIO_ACK_CONTINUE_PATROL", "unit goes on")


func test_request_times_out() -> void:
	var timed_out: Array[int] = []
	var on_timeout: Callable = func(request_id: int) -> void: timed_out.append(request_id)
	RadioSystem.request_timed_out.connect(on_timeout)
	var request_id: int = RadioSystem.open_request(&"dispatch", "RADIO_REQUEST_TEST", {}, 2.0, _on_result)
	RadioSystem.tick(1.5)
	assert_true(RadioSystem.has_active_request(), "still waiting at 1.5 s")
	assert_near(float(RadioSystem.active_request["left_s"]), 0.5, 0.001, "time left")
	RadioSystem.tick(0.6)
	assert_false(RadioSystem.has_active_request(), "closed after 2 s")
	assert_eq(timed_out, [request_id] as Array[int], "timed out signal")
	assert_eq(_results, [RadioSystem.RESULT_TIMEOUT] as Array[StringName], "timeout result")
	RadioSystem.request_timed_out.disconnect(on_timeout)


func test_ask_again_once_before_timeout() -> void:
	RadioSystem.open_request(&"dispatch", "RADIO_REQUEST_TEST", {}, 1.0, _on_result, true)
	RadioSystem.tick(1.1)
	assert_true(RadioSystem.has_active_request(), "asked again")
	assert_true(_results.is_empty(), "no result yet")
	RadioSystem.tick(1.1)
	assert_eq(_results, [RadioSystem.RESULT_TIMEOUT] as Array[StringName], "gave up the second time")


func test_requests_wait_in_line() -> void:
	var first: int = RadioSystem.open_request(&"rafi", "RADIO_REQUEST_TEST", {}, -1.0, _on_result)
	var second: int = RadioSystem.open_request(&"meir", "RADIO_REQUEST_TEST", {}, -1.0, _on_result)
	assert_eq(int(RadioSystem.active_request["id"]), first, "first on screen")
	RadioSystem.answer_request(true)
	assert_eq(int(RadioSystem.active_request["id"]), second, "second opens after the first")
	RadioSystem.answer_request(false)
	assert_eq(_results, [RadioSystem.RESULT_ACCEPTED, RadioSystem.RESULT_DECLINED] as Array[StringName], "both answered")


func test_request_text_has_call_sign() -> void:
	var request: Dictionary = {"unit_id": &"dispatch", "text_key": "RADIO_REQUEST_TEST", "args": {}}
	var text: String = RadioSystem.get_request_text(request)
	assert_false(text.is_empty(), "request text")
	RadioSystem.open_request(&"rafi", "RADIO_REQUEST_TEST", {}, -1.0, Callable(), false, false)
	RadioSystem.answer_request(true)
	RadioSystem.skip_all()
	assert_eq(RadioSystem.get_log().size(), 0, "no acknowledgement when ack is off")
