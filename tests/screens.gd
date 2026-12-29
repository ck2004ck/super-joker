extends SceneTree
func _initialize():
	run.call_deferred()
func shot(tag):
	await create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/"+tag+".png"))
func run():
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	await shot("home")
	t.go("games")
	await shot("games")
	t.go("settings")
	await shot("settings")
	t.choose_game(1)
	t.go("solo")
	await shot("solo")
	t.net.save_prefix="user://screen-test-"
	for id in [1,2,3,4,5,6,7,8,9]:
		t.choose_game(id)
		t.start_solo(false)
		await shot("game"+str(id))
		if id==1:
			t.confirm_leave()
			await shot("exit-choice")
			t.reveal()
		t.leave()
		DirAccess.remove_absolute(t.net.path_for(id))
	t.choose_game(0)
	t.enter_lobby(false)
	t.switch_tab(true)
	await shot("search")
	t.switch_tab(false)
	t.net.create("","","LAN","好友桌",1000,10,30,9)
	t.toggle_code()
	await shot("code")
	t.close_code()
	for i in 8:t.net.command("addbot")
	await shot("robots")
	for p in t.net.g.seats:p.ready=true
	t.net.command("start")
	for k in 9:t.net.g.act(t.net.g.turn,"call")
	while t.net.g.turn!=0:t.net.g.act(t.net.g.turn,"call")
	t.net.publish()
	await shot("play")
	t.leave()
	t.go("main")
	root.size=Vector2i(1520,684)
	await shot("wide")
	quit()
