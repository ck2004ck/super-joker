extends "lan_ui.gd"

func run():
	var t=game()
	t.cfg.motion=false
	var r=t.net
	r.set_process(false)
	var fx=t.sfx
	t.prefs_path="user://audio-settings-%d.cfg"%Time.get_ticks_usec()
	r.save_prefix="user://audio-save-%d-"%Time.get_ticks_usec()
	t.cfg.volume=3
	t.cfg.sfx_chips=2
	t.apply_cfg()
	t.go("settings")
	await click(t,"音效设置")
	await click(t,"筹码碰撞")
	assert(fx.levels.chips==3 and fx.recent[-1]=="raise")
	await click(t,"试听发牌")
	assert(fx.recent[-1]=="deal")
	t.dialog.dismiss()
	t.load_cfg()
	assert(fx.levels.chips==3)
	t.choose_game(0)
	t.solo_size=3
	t.start_solo(false)
	assert("deal" in fx.recent)
	fx.recent.clear()
	r.publish(false)
	assert(fx.recent.is_empty())
	r.command("raise",35)
	assert(fx.recent==["raise"])
	r.apply(r.g.turn,"call",0)
	assert(fx.recent[-1]=="call")
	r.apply(r.g.turn,"call",0)
	assert("flip" in fx.recent)
	assert("push" in fx.recent)
	for kind in ["kong","pong","hu","threat"]:
		var prev={"game_id":9,"hand":1,"phase":1,"turn":0,"me":1,"auto":false,"melds":[[]],"details":[],"wall":50,"board":[0,0],"last":-1}
		if kind=="threat":prev.game_id=10
		var next=prev.duplicate(true)
		if kind=="threat":
			next.board=[1,0]
			next.last=1
			next.checked=true
		elif kind=="hu":next.details=["胡牌"]
		else:next.melds[0].append([0,4 if kind=="kong" else 3])
		fx.recent.clear()
		fx.transition(prev,next)
		assert(fx.recent.back()==kind)
		fx.recent.clear()
		fx.transition(next,next)
		assert(fx.recent.is_empty())
	t.toggle_sound()
	fx.recent.clear()
	fx.play("call")
	assert(fx.recent.is_empty())
	for key in fx.GROUP:
		var wav=fx.synth(key)
		assert(wav.get_length()>0.05 and wav.get_length()<0.5 and wav.data.count(0)<wav.data.size()*0.85)
		if "--samples" in OS.get_cmdline_user_args():assert(wav.save_to_wav(ProjectSettings.globalize_path("res://../build/sfx-"+key+".wav"))==OK)
	assert(r.discard_progress())
	r.close_room()
	DirAccess.remove_absolute(t.prefs_path)
	print("PASS %d Foley sounds, previews, settings, mute, deduplication, raise/call/flip"%fx.GROUP.size())
	quit()
