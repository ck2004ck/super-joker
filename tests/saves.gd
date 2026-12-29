extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var t=load("res://table.tscn").instantiate()
	root.add_child(t)
	var r=t.net
	r.save_prefix="user://test-save-"+str(Time.get_ticks_usec())+"-"
	for id in range(10):
		t.choose_game(id)
		t.start_solo(false)
		var path=r.path_for(id)
		assert(FileAccess.file_exists(path))
		t.confirm_leave()
		assert(r.solo_paused)
		var before=r.rev
		r.bot_at=0
		r._process(1.0)
		assert(before==r.rev)
		t.solo_exit(false)
		assert(not FileAccess.file_exists(path))
		t.start_solo(false)
		t.confirm_leave()
		t.solo_exit(true)
		var old=FileAccess.get_file_as_bytes(path)
		assert(old.size()>0)
		assert(r.resume_game(id))
		t.cmd("speed",4)
		assert(FileAccess.get_file_as_bytes(path)!=old)
		t.confirm_leave()
		t.solo_exit(false)
		assert(FileAccess.get_file_as_bytes(path)==old)
		t.start_solo(false)
		t.confirm_leave()
		t.solo_exit(false)
		assert(FileAccess.get_file_as_bytes(path)==old)
		assert(r.resume_game(id) and r.speed==1)
		t.leave()
		DirAccess.remove_absolute(path)
	print("PASS all 10 games: pause, discard new, commit, resume, restore original")
	quit()
