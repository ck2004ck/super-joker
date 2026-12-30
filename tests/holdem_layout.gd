extends "lan_ui.gd"

func shot(t,label):
	if DisplayServer.get_name()=="headless":return
	t.anim=2
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../build/holdem-"+label+".png")

func run():
	var t=load("res://table.tscn").instantiate()
	var prefix="user://layout-%s-"%Time.get_ticks_usec()
	t.prefs_path=prefix+"settings"
	t.net.save_prefix=prefix
	t.archive.path=prefix+"history"
	root.add_child(t)
	t.net.set_process(false)
	t.cfg.motion=false
	t.cfg.delay=0
	t.cfg.wall=0
	t.apply_cfg()
	for n in [3,2,4,9,22,6]:
		t.choose_game(0)
		t.solo_size=n
		if n==6:t.holdem.settings.style=t.H.BOMB
		t.start_solo(false)
		var v=t.current
		assert(v.seats.size()==n and v.phase==(2 if n==6 else 1))
		var actor=int(v.turn)
		assert(t.felt.status(t,v,v.seats[actor],actor)==("你的回合" if actor==v.me else "行动中"))
		if n==2:assert(v.small==v.dealer and v.seats[v.small].bet==5)
		if n==3:v.seats[0].cards=[12,25]
		await shot(t,str(n))
		if n==3:
			assert(t.hand_index(Vector2(592,525))==0 and t.hand_index(Vector2(691,525))==1)
			var rev=t.net.rev
			await click(t,"2.5倍大盲")
			assert(t.amount.text=="25" and t.net.rev==rev)
			await click(t,"全下 ")
			assert(t.dialog.visible and t.net.rev==rev)
			await shot(t,"confirm")
			await click(t,"取消")
			t.select_raise(t.panel.get_children().filter(func(b):return b is HSlider)[0],1000)
			await click(t,"确认加注")
			assert(t.dialog.visible and t.net.rev==rev)
			await click(t,"取消")
			t.amount.text="1000"
			await click(t,"确认加注")
			assert(t.dialog.visible and t.net.rev==rev)
			await click(t,"取消")
			await click(t,"菜单")
			await shot(t,"menu")
			await click(t,"规则")
			assert(t.guide.visible and t.net.solo_paused)
			t.guide.close_panel()
			await click(t,"菜单")
			await click(t,"静音")
			assert(t.muted and not t.net.solo_paused)
			await click(t,"菜单")
			await click(t,"战绩")
			assert(t.log_open and t.holdem.standings)
			await click(t,"收起记录")
			t.net.command("call")
			t.net.apply(1,"call",0)
			t.net.apply(2,"call",0)
			await shot(t,"flop")
		if n==2:
			t.net.command("call")
			t.net.apply(1,"raise",1000)
			await click(t,"跟注 ")
			assert(t.dialog.visible and t.current.seats[0].chips==990)
			await click(t,"取消")
		t.net.discard_progress()
		t.leave()
	print("PASS holdem seat layout, button flow, all-in guard and menu")
	quit()
