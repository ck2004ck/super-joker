extends "lan_ui.gd"

func run():
	var t=game()
	t.cfg.motion=false
	t.net.save_prefix="user://stakes-test-"+str(Time.get_ticks_usec())+"-"
	await click(t,"开始游戏")
	await click(t,"单机游戏")
	await click(t,"德州扑克")
	await click(t,"初始筹码")
	await click(t,"小盲 / 大盲")
	await click(t,"小盲 / 大盲")
	await click(t,"新游戏")
	var g=t.net.g
	assert(g.buy==2000 and g.base_bb==50 and g.stakes==50)
	assert(g.seats[g.small].bet==25 and g.seats[g.big].bet==50)
	assert(g.seats.all(func(p):return p.chips+p.total==2000))
	t.confirm_leave()
	t.solo_exit(true)
	t.go("solo")
	await click(t,"初始筹码")
	await click(t,"小盲 / 大盲")
	await click(t,"新游戏")
	assert(t.net.g.buy==5000 and t.net.g.stakes==100)
	t.confirm_leave()
	t.solo_exit(true)
	t.go("solo")
	var slots=t.net.save_list(0)
	assert(slots.size()==2 and t.net.save_details(slots[0]).date.length()==19)
	await click(t,"继续存档")
	await click(t,"#2")
	g=t.net.g
	assert(g.buy==2000 and g.base_bb==50 and g.stakes==50 and g.hand==1)
	assert(g.seats[g.big].chips==1950)
	t.net.close_room()
	for item in slots:DirAccess.remove_absolute(item.path)
	print("PASS solo buy-in, blinds and saved hand independent of new settings")
	quit()
