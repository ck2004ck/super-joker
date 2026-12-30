extends SceneTree
func _initialize():
	run.call_deferred()

func shot(name):
	if DisplayServer.get_name()=="headless":return
	await create_timer(0.38).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/"+name+".png"))

func run():
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	t.cfg.english=false
	t.cfg.eco=false
	t.cfg.motion=true
	t.cfg.season=0
	t.apply_cfg()
	t.go("main")
	await shot("home")
	for i in 4:
		t.cfg.season=i+1
		await shot(["spring","summer","autumn","winter"][i])
	t.go("settings")
	await shot("settings")
	t.go("main")
	t.ask_quit()
	assert(t.dialog.visible and t.dialog.position==Vector2(640,360))
	await shot("quit102")
	t.back_out()
	assert(not t.dialog.visible and t.menu)
	var u=t.updates
	assert(u.newer("1.10.0","1.9.20"))
	for version in ["1.0.1","1.0.2","1.1.0-beta","-1.2.3","2.4","2.0.0.1","v2.0.0"]:
		assert(not u.newer(version,"1.0.2"))
	assert(u.verified("{}").is_empty())
	for arg in OS.get_cmdline_user_args():
		var raw=FileAccess.get_file_as_string(arg)
		var info=u.verified(raw)
		assert(not info.is_empty() and info.version==u.current)
		var doc=JSON.parse_string(raw)
		doc.payload=Marshalls.utf8_to_base64("tampered")
		assert(u.verified(JSON.stringify(doc)).is_empty())
	u.available={"version":"1.0.3","notes":"主题与联机优化","files":{}}
	for key in u.SUFFIX.values():u.available.files[key]={"name":"SuperJoker-"+u.available.version+"-"+key,"size":94000000,"sha256":"a".repeat(64)}
	for platform in ["Windows","Android","iOS","macOS","Linux"]:
		u.platform=platform
		u.offer()
		assert(t.dialog.visible and "1.0.3" in t.dialog.detail)
		if platform=="Windows":await shot("offer102")
		u.cancel()
	t.net.save_prefix="user://ui-test-"+str(Time.get_ticks_usec())+"-"
	t.choose_game(1)
	t.start_solo(false)
	t.confirm_leave()
	await shot("exit-choice")
	t.solo_exit(false)
	assert(not t.dialog.visible)
	t.go("main")
	t.cfg.eco=true
	t.apply_cfg()
	t.ask_quit()
	assert(t.dialog.scale==Vector2.ONE)
	print("PASS themes, modal, versions, manifest checks and platform prompts")
	quit()
