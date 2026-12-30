extends "lan_ui.gd"

func shot(t,label):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	t.get_viewport().get_texture().get_image().save_png("res://../build/ios-playtest-"+label+".png")

func check_card_hint(t):
	var before=t.expiry
	for id in [1,2,3,5,6]:
		t.clear_ui()
		t.game_id=id
		t.current={"me":0,"turn":0,"phase":1,"combo":["单张",14],"hint":0}
		t.variant_ui(t.current,{})
		t.masks=2
		await click(t,"提示")
		assert(t.fields.card_hint.text==("暂无提示" if id==6 else "要不起"))
		assert(t.expiry==before and t.masks==2)
		if id==1:
			t.masks=0
			await click(t,"出牌")
			assert(t.expiry==before and t.fields.hint_reset.time_left>0)
			await t.fields.hint_reset.timeout
			assert(t.fields.card_hint.text=="提示")
			t.current.hint=4
			await click(t,"提示")
			assert(t.masks==4)
	t.clear_ui()
	t.current={}
	t.masks=0
	t.game_id=0
	t.go("main")
	print("PASS inline card hints, preserved selection, reset and valid suggestion")

func run():
	var temp="user://table-settings-%d-"%Time.get_ticks_usec()
	var t=load("res://table.tscn").instantiate()
	t.prefs_path=temp+"prefs"
	t.personal.path=temp+"copy.jpg"
	t.net.save_prefix=temp
	t.journal.prefix=temp
	root.add_child(t)
	t.cfg.motion=false
	t.net.set_process(false)
	await check_card_hint(t)
	await click(t,"设置")
	await click(t,"更换背景")
	await click(t,"暮港灯火")
	assert(t.cfg.wall==2)
	await click(t,"亮度")
	assert(t.cfg.shade==2)
	await shot(t,"gallery")
	var img=Image.create(300,600,false,Image.FORMAT_RGB8)
	img.fill(Color.DARK_BLUE)
	var src=temp+"source.png"
	assert(img.save_png(src)==OK)
	t.personal.complete(t,"ok",src)
	assert(t.cfg.wall==4 and t.personal.photo and FileAccess.file_exists(t.personal.path))
	var frame=t.personal.crop(Vector2(300,600),Vector2(1200,600))
	assert(frame==Rect2(0,225,300,150))
	t.personal.complete(t,"cancel")
	assert(t.cfg.wall==4)
	var other=load("res://table.tscn").instantiate()
	other.prefs_path=t.prefs_path
	other.personal.path=t.personal.path
	root.add_child(other)
	assert(other.cfg.wall==4 and other.personal.photo)
	other.queue_free()
	await click(t,"移除本机副本")
	await click(t,"移除")
	assert(t.cfg.wall==0 and FileAccess.file_exists(src) and not FileAccess.file_exists(t.personal.path))
	await click(t,"极光雪岭")
	await click(t,"返回")
	await click(t,"保存并返回")
	await shot(t,"title")
	print("PASS landscape gallery, shade, portrait crop, copy, reload and removal")
	for id in Catalog.OPEN:
		t.choose_game(id)
		if id==9:t.open_game()
		t.start_solo(false)
		var rev=t.net.rev
		await click(t,"设置")
		assert(t.net.solo_paused and t.dialog.local_options)
		var before=t.cfg.volume
		await click(t,"总音量")
		assert(t.cfg.volume==(before+1)%5)
		await click(t,"分类音效")
		await click(t,"筹码碰撞")
		await click(t,"返回")
		if id==0:
			await click(t,"四色牌")
			assert(not t.four_color)
			await click(t,"扑克")
			await shot(t,"quick")
		await click(t,"更换背景")
		await click(t,"月照青山")
		await click(t,"返回")
		await click(t,"返回")
		assert(not t.net.solo_paused and not t.dialog.visible and t.net.rev==rev and t.cfg.wall==1)
		if id==0:await shot(t,"table")
		t.net.discard_progress()
		t.leave()
	print("PASS all solo tables, settings, mixer, suit colors and resume")
	t.net.lan_port=0
	t.net.discovery=LocalDiscovery.new()
	t.net.create("a","","LAN","Test",1000,10,30,9)
	await click(t,"设置")
	assert(not t.net.solo_paused)
	t.net.command("addbot")
	assert(t.net.g.seats.size()==2)
	t.net.close_room()
	for file in [src,t.prefs_path]:DirAccess.remove_absolute(file)
	print("PASS online host keeps processing")
	quit()

