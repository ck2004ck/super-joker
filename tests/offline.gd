extends "lan_ui.gd"

func run():
	var h=game()
	var c=game()
	h.cfg.delay=0
	h.enter_lobby()
	c.enter_lobby()
	for id in Catalog.OPEN:
		var r=h.net
		var n=Catalog.MAX[id]
		r.create("甲","","LAN","同桌",1000,10,30,n,id)
		c.net.lan_port=r.server.get_local_port()
		c.net.join("乙","","LAN","127.0.0.1")
		assert(await wait_until(func():return c.net.active))
		c.net.command("ready")
		assert(await wait_until(func():return r.g.seats[1].ready))
		for k in n-2:r.command("addbot")
		r.command("start")
		assert(await wait_until(func():return c.current.phase!=0))
		var key=c.net.ticket
		c.net.peers[0].tcp.disconnect_from_host()
		assert(await wait_until(func():return not h.current.seats[1].online and c.net.retry_at>0))
		var seat=h.current.seats[1]
		assert("乙 已离线" in h.msg and h.offline(seat).begins_with("离线"))
		assert((seat.get("grace_ms",0)>0)==(id<10))
		h.en=true
		assert("Offline" in h.action_label(h.current,1))
		h.en=false
		c.net.retry_at=1
		assert(await wait_until(func():return c.net.active and h.current.seats[1].online))
		assert("乙 已重连" in h.msg and c.net.ticket==key and c.current.me==1 and h.current.seats.size()==n)
		r.close_room()
		c.net.close_room()
		h.go("lobby")
		c.go("lobby")
		print("PASS offline + reconnect ",id)
	await other_guest(h,c)
	quit()

func other_guest(h,c):
	var a=game()
	a.enter_lobby()
	var r=h.net
	r.create("甲","","LAN","三人",1000,10,30,3)
	r.discovery.room_token="112233445566"
	for player in [c,a]:
		player.net.lan_port=r.server.get_local_port()
		player.net.join("乙","","LAN","127.0.0.1")
		assert(await wait_until(func():return player.net.active))
		player.net.command("ready")
	assert(await wait_until(func():return r.g.seats.all(func(p):return p.ready)))
	r.command("start")
	assert(await wait_until(func():return a.current.phase==1))
	r.command("call")
	assert(await wait_until(func():return c.current.turn==1))
	var key=c.net.ticket
	c.net.peers[0].tcp.disconnect_from_host()
	assert(await wait_until(func():return not a.current.seats[1].online and c.net.host_lost))
	assert("乙 已离线" in a.msg and a.current.seats[1].grace_ms>0)
	assert(not a.current.seats[1].has("key") and r.g.turn==1)
	c.net.retry_at=0
	c.net.addr="192.168.5.1"
	c.net.rooms["127.0.0.1"]={"token":r.discovery.room_token,"protocol":r.PROTOCOL,"name":"三人","game":0}
	c.net.join("改了名字","","LAN","127.0.0.1",true)
	assert(await wait_until(func():return c.net.active and a.current.seats[1].online))
	assert(c.net.ticket==key and c.current.me==1 and c.current.seats[1].name=="乙")
	assert("乙 已重连" in a.msg and not c.net.host_lost)
	c.net.peers[0].tcp.disconnect_from_host()
	assert(await wait_until(func():return not a.current.seats[1].online))
	r.grace[key]=0
	r.bot_at=0
	r._process(0)
	assert(r.g.turn!=1 and not r.g.seats[1].active and not r.g.seats[1].online)
	for player in [a,h,c]:player.net.close_room()
	print("PASS third player, name/address change, rejoin, expiry, protected fold")
