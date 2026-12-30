extends SceneTree

# Run with a Godot editor binary after importing the native project.
var app
var errors := 0

func _initialize():
	run.call_deferred()

func check(passed: bool, description: String):
	if not passed:
		push_error(description)
		errors += 1

func press(key: Key):
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func click(id: String):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = app.hud.controls[id].get_global_rect().get_center()
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func run():
	app = load("res://equus.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	for i in 4:
		click("gait" + str(i))
		click("coat" + str(i))
		check(app.rig.gait == i and app.selected_coat == i, "Selection %d" % i)
		for frame in 240:
			app._process(1.0 / 60.0)
			for bone: Transform3D in app.rig.bones:
				check(bone.is_finite(), "Invalid joint transform")
			for hoof: Vector3 in app.rig.feet:
				check(hoof.y >= 0 and hoof.is_finite(), "Invalid hoof path")
		check(app.rig.weights[i] > 0.999 and app.colors[i] > 0.999, "Transition %d" % i)
	press(KEY_SPACE)
	var time: float = app.rig.time
	app._process(0.05)
	check(not app.playing and app.rig.time == time, "Pause")
	press(KEY_C)
	check(app.playing and app.rig.attention > 0, "Call")
	press(KEY_S)
	check(app.time_scale == 0.5, "Half speed")
	press(KEY_RIGHT)
	check(app.goal.x != app.DEFAULT_VIEW.x, "Orbit")
	var gesture := InputEventMagnifyGesture.new()
	gesture.position = Vector2(520, 300)
	gesture.factor = 1.5
	root.push_input(gesture, true)
	check(is_equal_approx(app.goal.z, 1.5), "Pinch")
	click("reset")
	check(app.goal == app.DEFAULT_VIEW and app.pan_goal == Vector2.ZERO, "Reset")
	click("help")
	check(app.hud.help, "Open help")
	press(KEY_ESCAPE)
	press(KEY_H)
	check(not app.hud.help and not app.hud.visible, "Close help and hide UI")
	print("Equus checks completed with %d errors." % errors)
	quit(1 if errors else 0)
