extends "lan_ui.gd"

var pulses=[]

func rearm(fx):
	fx.last_pick=-1000
	fx.recent.clear()
	pulses.clear()

func pointer(t,p,kind):
	var ev
	if kind=="move":
		ev=InputEventMouseMotion.new()
		ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	else:
		ev=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=kind=="down"
	ev.position=t.to_global(p)
	t.get_viewport().push_input(ev,true)

func run():
	var t=game()
	var fx=t.sfx
	for platform in ["Windows","Linux","macOS","Web","iOS","Android"]:
		assert(fx.touch.supported(platform)==(platform in ["Android","iOS"]))
	t.go("settings")
	fx.settings(t)
	assert(not t.dialog.holder.get_children().any(func(b):return b is Button and b.text.contains("震动")))
	t.dialog.dismiss()
	var r=t.net
	r.set_process(false)
	var prefix="user://feedback-%d"%Time.get_ticks_usec()
	t.prefs_path=prefix+".cfg"
	r.save_prefix=prefix+"-"
	t.journal.prefix=prefix+"-journal"
	t.archive.path=prefix+"-archive.dat"
	t.prefs=ConfigFile.new()
	t.prefs.set_value("options","buzz",false)
	t.prefs.save(t.prefs_path)
	t.load_cfg()
	assert(fx.touch.level==0 and not fx.touch.output.is_valid())
	fx.touch.output=func(ms,amp):pulses.append([ms,amp])
	fx.chip_tick(0.1)
	assert(pulses.is_empty())
	t.prefs.set_value("options","buzz",true)
	t.prefs.save(t.prefs_path)
	t.load_cfg()
	assert(fx.touch.level==2)
	for n in [3,0,1,2]:
		rearm(fx)
		fx.touch.cycle(t)
		t.load_cfg()
		assert(fx.touch.level==n and pulses.size()==int(n>0))
	t.cfg.english=false
	t.cfg.motion=false
	t.cfg.sfx_chips=3
	t.cfg.sfx_cards=3
	t.cfg.sfx_table=3
	t.cfg.volume=3
	t.apply_cfg()
	print("PASS old boolean vibration settings, 4 levels, preview and persistence")
	t.skins.strength=1
	for id in [1,2,3,5]:
		var before={"game_id":id,"hand":2,"phase":1,"combo":["单张"],"lead":1}
		var after=before.duplicate()
		after.lead=2
		t.observe_accent(before,after)
		assert(t.accent_age("beat")==0)
		t.skins.clock+=0.25
		t.observe_accent(after,after)
		assert(is_equal_approx(t.accent_age("beat"),0.25))
		t.observe_accent(after,{"game_id":id,"hand":2,"phase":1,"combo":[]})
		assert(t.accent_age("beat")==1)
	t.skins.strength=0
	t.accent("beat")
	assert(t.accent_age("beat")==1)
	print("PASS beat feedback, duplicate snapshots, cleared trick and disabled effects")
	check_pairing(fx)
	var rail=preload("res://chip_rail.gd").new()
	rail.begin(0.0)
	var hits=[0,0,0,0]
	for i in range(1,401):
		if rail.tick(i/400.0,i*10):hits[int((i-1)/100)]+=1
	assert(hits[0]<hits[1] and hits[1]<hits[2] and hits[2]<hits[3],str(hits))
	assert(not rail.tick(1.0,4500))
	assert(rail.tick(0.9,4800) and not rail.tick(0.5,4810))
	rail.finish(true)
	assert(not rail.tick(0.2,5000))
	print("PASS equal distance chip ticks by quarter: ",hits)
	t.choose_game(0)
	t.solo_size=3
	t.start_solo(false)
	await process_frame
	var bar=t.panel.get_children().filter(func(c):return c is HSlider)[0]
	var p=bar.position+bar.size/2
	rearm(fx)
	bar.value+=1
	assert(fx.recent.is_empty())
	pointer(t,p,"down")
	assert(fx.recent==["slide"] and pulses.size()==1,str([fx.recent,pulses]))
	assert(t.amount.text==str(int(bar.value)))
	pointer(t,p,"up")
	rearm(fx)
	bar.value+=1
	assert(fx.recent.is_empty() and not pulses)
	t.toggle_sound()
	bar=t.panel.get_children().filter(func(c):return c is HSlider)[0]
	t.select_raise(bar,bar.max_value)
	assert(fx.recent.is_empty() and pulses.size()==1)
	t.toggle_sound()
	bar=t.panel.get_children().filter(func(c):return c is HSlider)[0]
	assert(bar.value==bar.max_value)
	print("PASS real HSlider, amount, release, preset & independent mute")
	rearm(fx)
	var rev=r.rev
	for invalid in ["", "49.9", "29x", "1001"]:
		t.amount.text=invalid
		t.amount.text_changed.emit(invalid)
		t.raise_to()
		assert(r.rev==rev and "20" in t.msg and "1000" in t.msg)
	t.amount.text="375"
	t.amount.text_changed.emit("375")
	assert(bar.value==375 and not fx.recent and not pulses)
	r.publish(false)
	bar=t.panel.get_children().filter(func(c):return c is HSlider)[0]
	assert(t.amount.text=="375" and bar.value==375 and not pulses)
	print("PASS integer validation, typed wager and slider survive refresh")
	rearm(fx)
	r.command("raise",35)
	assert(t.raise_draft==null)
	assert(fx.recent==["raise"] and pulses.size()==1)
	rearm(fx)
	r.publish(false)
	r.apply(1,"call",0)
	assert(pulses.is_empty())
	r.apply(2,"call",0)
	assert(pulses.is_empty())
	r.apply(1,"call",0)
	r.apply(2,"call",0)
	assert(pulses.size()==1 and fx.recent.back()=="turn")
	r.discard_progress()
	t.leave()
	t.choose_game(1)
	t.solo_size=4
	t.start_solo(false)
	await process_frame
	var count=t.current.seats[0].cards.size()
	var step=t.spacing(count)
	var left=Vector2(640-(count-1)*step/2,530)
	rearm(fx)
	pointer(t,left,"down")
	assert(t.masks==1 and fx.recent==["select"] and pulses.size()==1)
	rearm(fx)
	pointer(t,left,"move")
	assert(not pulses and not fx.recent)
	pointer(t,left+Vector2(4*step,0),"move")
	assert(t.masks==31 and fx.recent==["select"] and pulses.size()==1)
	pointer(t,left,"up")
	rearm(fx)
	pointer(t,left+Vector2(4*step,0),"down")
	pointer(t,left,"move")
	pointer(t,left,"up")
	assert(t.masks==0 and not t.sliding and pulses.size()==1)
	r.play_bot()
	pointer(t,left,"down")
	pointer(t,left,"up")
	r.play_bot()
	assert(t.masks==1)
	print("PASS tap, same card, fast sweep, reverse deselect, release")
	rearm(fx)
	fx.focused=false
	fx.pick(true,true)
	assert(not pulses and not fx.recent)
	fx.focused=true
	for key in ["auto","observer","paused"]:
		t.current[key]=true
		rearm(fx)
		t.pick_feedback(true)
		assert(not pulses and not fx.recent)
		t.current[key]=false
	r.discard_progress()
	t.leave()
	t.choose_game(9)
	r.region=10
	t.solo_size=4
	t.start_solo(false)
	rearm(fx)
	pointer(t,Vector2(280,540),"down")
	pointer(t,Vector2(280,540),"up")
	assert(t.selected==2 and fx.recent==["lift"] and pulses.size()==1)
	r.publish(false)
	assert(t.selected==2 and pulses.size()==1)
	t.discard_tile()
	assert(t.selected==-1)
	r.discard_progress()
	t.leave()
	print("PASS mahjong selection survives refresh until discarded")
	for game_id in [10,11]:
		t.cfg.motion=true
		t.cfg.eco=false
		t.choose_game(game_id)
		t.chess_ui.settings.shared=true
		t.solo_size=2
		t.start_solo(false)
		rearm(fx)
		var m=r.g.legal_moves[0]
		t.chess_ui.tap(t,t.current,t.chess_ui.center(t.current,m%100),true)
		assert(fx.recent==["lift"] and pulses.size()==1)
		r.publish(false)
		assert(t.chess_ui.chosen==m%100)
		rearm(fx)
		t.chess_ui.tap(t,t.current,t.chess_ui.center(t.current,int(m/100)%100),false)
		assert(t.chess_ui.landing and not fx.recent and not pulses)
		t.anim=0.15
		r.publish(false)
		assert(t.chess_ui.landing and t.anim==0.15)
		t.chess_ui.tick(t)
		assert(not fx.recent)
		t.anim=0.5
		t.chess_ui.tick(t)
		t.chess_ui.tick(t)
		assert(fx.recent.size()==1 and fx.recent[0] in ["move","capture"] and pulses.size()==1)
		rearm(fx)
		r.publish(false)
		t.cmd("undo")
		assert(not fx.recent and not pulses and not t.chess_ui.landing)
		r.discard_progress()
		t.leave()
	print("PASS both chess games: pick up, one landing, duplicate snapshot, undo")
	DirAccess.remove_absolute(t.prefs_path)
	print("PASS background, auto play, observation and pause")
	quit()

func check_pairing(fx):
	var motor=fx.touch.output
	fx.touch.output=Callable()
	rearm(fx)
	fx.chip_tick(0.3)
	fx.pick(false,true)
	assert(fx.recent==["slide","select"] and pulses.is_empty())
	fx.touch.output=motor
	rearm(fx)
	fx.button(fx.feedback_id)
	fx.pick(false,true)
	fx.chip_tick(0.3)
	assert(fx.recent==["click","select","slide"] and pulses.size()==3)
	rearm(fx)
	# A LAN guest's button callback finishes before the host confirms the play.
	var pending=fx.feedback_id
	fx.await_action("play")
	fx.button(pending)
	assert(not fx.recent and not pulses)
	var old={"game_id":1,"hand":1,"phase":1,"turn":1,"me":1,"pot":0,"auto":false,"board":[]}
	var confirmed=old.duplicate(true)
	confirmed.turn=0
	confirmed.board=[3]
	confirmed.seats=[{},{"cards":[4]}]
	fx.transition(old,confirmed)
	fx.transition(confirmed,confirmed)
	assert(fx.recent==["flip"] and pulses==[[19,0.48]])
	rearm(fx)
	fx.paired("click","click")
	fx.paired("allin","allin")
	assert(fx.recent==["click","allin"] and pulses.size()==2 and pulses[1][0]==45)
	print("PASS desktop audio, combined mobile feedback, delayed LAN confirmation and consecutive actions")
