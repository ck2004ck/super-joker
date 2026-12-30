extends "lan_ui.gd"

func tap_at(t,x,y):
	await mouse(t,t.to_global(Vector2(x,y)))

func run():
	var id="user://skin-test-%s-"%Time.get_ticks_usec()
	var t=load("res://table.tscn").instantiate()
	t.prefs_path=id+"prefs.cfg"
	t.net.save_prefix=id
	t.journal.prefix=id+"journal-"
	root.add_child(t)
	t.net.set_process(false)
	Engine.max_fps=0
	await click(t,"设置")
	await click(t,"皮肤工坊")
	assert(t.page=="skins")
	# Each category cycles independently and wraps in both directions.
	await tap_at(t,362,152)
	assert(t.cfg.poker_skin==4)
	await tap_at(t,590,152)
	assert(t.cfg.poker_skin==0)
	await tap_at(t,1092,152)
	await tap_at(t,590,379)
	await tap_at(t,590,379)
	await tap_at(t,865,379)
	assert([t.cfg.mahjong_skin,t.cfg.xiangqi_skin,t.cfg.chess_skin]==[1,2,4])
	await click(t,"四色牌")
	assert(not t.four_color and t.ink(0)==t.ink(2) and t.ink(1)==t.ink(3))
	await click(t,"闪光")
	assert(t.skins.strength==2)
	t.back_out()
	assert(t.page=="settings")
	var other=load("res://table.tscn").instantiate()
	other.prefs_path=t.prefs_path
	root.add_child(other)
	assert(not other.four_color and other.cfg.sparkle==2)
	for key in t.skins.KEYS:assert(other.cfg[key]==t.cfg[key])
	assert(other.guide.skins==other.skins and other.dialog.skins==other.skins)
	other.queue_free()
	await click(t,"皮肤工坊")
	await click(t,"经典双色")
	for i in t.skins.CN.size():
		await click(t,t.skins.CN[i],580)
		for key in t.skins.KEYS:assert(t.cfg[key]==i)
		for s in 4:
			for k in range(s):assert(t.ink(s)!=t.ink(k))
		check_contrast(t.skins)
	await click(t,"闪光")
	assert(not t.skins.strength)
	await click(t,"闪光")
	t.cfg.eco=true
	t.apply_cfg()
	assert(not t.skins.strength)
	t.cfg.eco=false
	t.cfg.motion=false
	t.apply_cfg()
	assert(not t.skins.strength)
	t.cfg.motion=true
	t.cfg.sparkle=88
	t.cfg.poker_skin="bad"
	t.apply_cfg()
	assert(t.cfg.sparkle==1 and t.cfg.poker_skin==0)
	print("PASS skin picker, mix, full sets, persistence, suit modes, contrast, reduced motion")
	check_dice(t)
	t.net.close_room()
	DirAccess.remove_absolute(t.prefs_path)
	quit()

func contrast(a,b):
	var x=a.get_luminance()
	var y=b.get_luminance()
	return (maxf(x,y)+0.05)/(minf(x,y)+0.05)

func check_contrast(skins):
	for c in skins.poker.suits:
		assert(contrast(skins.poker.paper.srgb_to_linear(),c.srgb_to_linear())>=4.5)
	assert(contrast(skins.xiangqi.red.srgb_to_linear(),skins.xiangqi.paper.srgb_to_linear())>=4.5)
	assert(contrast(skins.xiangqi.black.srgb_to_linear(),skins.xiangqi.disc.srgb_to_linear())>=4.5)
	assert(contrast(skins.chess.white.srgb_to_linear(),skins.chess.dark.srgb_to_linear())>=7)

func check_dice(t):
	var r=t.net
	t.choose_game(9)
	r.region=10
	t.open_game()
	t.start_solo(false)
	var roll=t.dice.pair.duplicate()
	var saved=r.slot_path
	assert(roll.size()==2 and t.dice.moving and t.dice.elapsed==0)
	for j in 4:assert(roll==r.snapshot(j).dice)
	t.sfx.recent.clear()
	t.dice.tick(t,0.2)
	assert(t.sfx.recent.is_empty())
	r.publish(false)
	assert(t.dice.elapsed==0.2)
	t.dice.tick(t,0.18)
	t.dice.tick(t,0.25)
	assert(t.sfx.recent==["dice"])
	t.cmd("discard",r.g.legal(0)[0])
	assert(t.dice.elapsed==t.dice.LENGTH)
	assert(r.store_game())
	t.leave()
	t.resume_solo(saved)
	assert(t.current.dice==roll and t.dice.elapsed==t.dice.LENGTH)
	r.close_room()
	DirAccess.remove_absolute(saved)
	for i in 6:
		var sides=t.dice.SIDES[i]
		assert(sides[0]==i+1)
		for a in sides:
			assert(a in range(1,7) and 7-a not in sides and sides.count(a)==1)
	print("PASS dice faces, snapshot, duplicate prevention, audio, discard and resume")
