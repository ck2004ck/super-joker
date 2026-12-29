extends SceneTree
const Room=preload("res://room.gd")
class LocalDiscovery extends "res://discovery.gd":
	func start(_host):pass

func _initialize():
	run.call_deferred()

func wait_for(fn):
	var deadline=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<deadline:
		if fn.call():return true
		await process_frame
	quit(1)
	return false

func run():
	var t=load("res://table.tscn").instantiate()
	var temp="user://profile-%d"%Time.get_ticks_usec()
	t.prefs_path=temp+".cfg"
	t.net.save_prefix=temp+"-"
	t.net.discovery=LocalDiscovery.new()
	t.net.lan_port=0
	root.add_child(t)
	t.go("settings")
	t.fields.profile.text="  阿明  "
	t.go("main")
	t.default_nick=""
	t.load_cfg()
	assert(t.default_nick=="阿明")
	t.choose_game(0)
	t.start_solo(false)
	assert(t.current.seats[0].name=="阿明")
	t.leave()
	t.go("settings")
	t.fields.profile.text="小丑1号"
	t.go("main")
	t.choose_game(0)
	t.resume_solo()
	assert(t.current.seats[0].name=="小丑1号")
	t.leave()
	t.enter_lobby(false)
	assert(t.fields.nick.text=="小丑1号")
	t.launch()
	var h=t.net
	var clients=[]
	for j in 2:
		var c=Room.new()
		c.discovery=LocalDiscovery.new()
		c.lan_port=h.server.get_local_port()
		root.add_child(c)
		c.join("小丑1号","","LAN","127.0.0.1")
		assert(await wait_for(func():return c.active))
		clients.append(c)
	assert(h.snap.seats.map(func(p):return p.name)==["小丑1号","小丑2号","小丑3号"])
	h.command("addbot")
	assert(h.snap.seats[3].name=="小丑4号")
	var guest=clients[0]
	guest.peers[0].tcp.disconnect_from_host()
	assert(await wait_for(func():return not guest.active and not h.snap.seats[1].online))
	assert(await wait_for(func():return guest.active and guest.snap.seats[1].name=="小丑2号"))
	assert(h.g.seats.size()==4)
	assert(h.g.unique_name("小丑1号")=="小丑5号")
	for c in clients:c.close_room()
	t.leave()
	t.go("settings")
	t.fields.profile.text=""
	t.go("main")
	t.load_cfg()
	assert(t.default_nick=="")
	var g=Room.Game.new()
	g.cap=22
	for j in 22:
		g.sit("小丑1号",str(j))
		assert(g.seats[j].name=="小丑%d号"%(j+1))
	g.seats.remove_at(8)
	assert(g.unique_name("小丑1号")=="小丑9号" and g.unique_name("")=="小丑9号")
	g.seats.clear()
	for j in 22:g.sit("abcdefgh" if j%2 else "ABCDEFGH",str(j))
	var names=[]
	for p in g.seats:
		assert(p.name.length()<=8 and p.name.to_lower() not in names)
		names.append(p.name.to_lower())
	DirAccess.remove_absolute(t.prefs_path)
	DirAccess.remove_absolute(h.path_for(0))
	print("PASS shared nickname, reload, save resume, LAN duplicate, reconnect, blank, 22 case-insensitive names")
	quit()
