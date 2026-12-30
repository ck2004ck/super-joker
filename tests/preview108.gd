extends SceneTree
class LocalDiscovery extends "res://discovery.gd":
	func start(_is_host):room_token="abcdefabcdef"
func _initialize():
	run.call_deferred()
func shot(tag):
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/108-"+tag+".png"))
func run():
	var t=load("res://table.tscn").instantiate()
	t.net.discovery=LocalDiscovery.new()
	t.net.rooms=t.net.discovery.rooms
	t.net.lan_port=0
	root.add_child(t)
	t.cfg.motion=false
	t.cfg.delay=0
	t.net.set_process(false)
	t.net.save_prefix="user://preview108-%d-"%Time.get_ticks_usec()
	t.archive.disabled=true
	t.net.lan.path="user://preview-lan-%d.dat"%Time.get_ticks_usec()
	if "--offline" in OS.get_cmdline_user_args():
		await preview_offline(t)
		quit()
		return
	t.go("settings")
	t.sfx.settings(t)
	await shot("sfx")
	t.choose_game(0)
	t.holdem.settings={"freezeout":false,"style":0,"protect":1,"minutes":5,"limit":-1}
	t.solo_size=3
	t.start_solo(false)
	await shot("table")
	var r=t.net
	var g=r.g
	g.pace_runout=false
	g.seats[0].cards=[12,25]
	g.seats[1].cards=[11,24]
	g.deck=[4,9,45,6,33,16,0,36]
	r.command("raise",1000)
	r.apply(1,"call",0)
	r.apply(2,"fold",0)
	await shot("cover")
	r.command("pass_cover")
	r.command("pass_cover")
	t.toggle_ledger()
	await shot("info")
	t.net.discard_progress()
	t.archive.commit(t,false)
	t.leave()
	await process_frame
	quit()

func preview_offline(t):
	var r=t.net
	t.en=false
	t.sfx.muted=true
	t.cfg.scale=2
	t.layout()
	t.enter_lobby()
	r.create("小丑1号","","LAN","好友桌",1000,10,30,4)
	r.g.sit("小丑2号","sample")
	r.keys[30]="sample"
	r.g.seats[1].ready=true
	r.command("addbot")
	r.command("addbot")
	r.command("start")
	r.lost(30)
	await shot("offline")
	r.close_room()
	DirAccess.remove_absolute(r.lan.path)
	t.go("lobby")
	t.choose_game(0)
	t.holdem.set_mode(t,false,0)
	t.solo_size=4
	t.start_solo(false)
	var g=r.g
	g.pace_runout=false
	for i in 4:
		g.seats[i].cards=[12-i,25-i]
		g.seats[i].start_stack=1000-10*i
	g.deck=[4,8,19,6,33,16,0,36]
	r.apply(g.turn,"raise",1000)
	for i in 3:r.apply(g.turn,"call",0)
	assert(g.champion>=0)
	t.expiry=0
	t.recap.reopen(t)
	await shot("podium")
	t.archive.commit(t,false)
	assert(r.discard_progress())
	t.leave()
	await process_frame
