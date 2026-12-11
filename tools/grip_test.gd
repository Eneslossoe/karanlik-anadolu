extends SceneTree
## Dev tool: renders the character holding items, front and side views.
## Usage: --script tools/grip_test.gd -- OUTDIR item1,item2
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var items: Array = Array(args[1].split(",")) if args.size() > 1 else ["knife"]
	var vp := root
	vp.size = Vector2i(900, 700)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.5, 0.6, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	for clip in ["armed_idle", "walk"]:
		for item in items:
			var cm := CharacterModel.new()
			cm.outfit = "hunter"
			root.add_child(cm)
			await process_frame
			cm.hold(item)
			cm._play(clip) if clip != "action" else cm.play_oneshot("action")
			cm.anim.advance(0.25 if clip == "action" else 0.4)
			for side in [["front", Vector3(0, 1.1, -3.2)], ["side", Vector3(3.2, 1.1, 0)]]:
				cam.position = side[1]
				cam.look_at(Vector3(0, 1.0, 0))
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, clip, item, side[0]])
			cm.queue_free()
			await process_frame
	quit()
