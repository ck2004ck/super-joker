extends SceneTree
const R=preload("res://room.gd")
const D=preload("res://discovery.gd")
func _initialize():
	run.call_deferred()

func run():
	var host=R.new()
	var guest=R.new()
	root.add_child(host)
	root.add_child(guest)
	host.create("房主","","LAN","测试桌",1000,10,30,9)
	var busy=PacketPeerUDP.new()
	assert(busy.bind(D.BEACON,"0.0.0.0")==OK)
	guest.discovery.start(false)
	print("interfaces: ",guest.discovery.addresses, " listener: ",guest.discovery.receiver.get_local_port())
	assert(guest.discovery.receiver.is_bound() and guest.discovery.receiver.get_local_port()!=D.BEACON)
	host.discovery.next_send=Time.get_ticks_msec()+25000
	for n in 100:
		await create_timer(0.025).timeout
		if guest.rooms.size()>0:break
	print("direct responses: ",guest.rooms)
	assert(guest.rooms.size()>0 and host.discovery.last_reply.size()>0)
	var ip=guest.rooms.keys()[0]
	assert(guest.rooms[ip].name=="德州扑克 · 测试桌  1/9")
	assert(guest.rooms[ip].protocol==host.PROTOCOL)
	var d=D.new()
	d.accept_beacon("192.168.0.1","ND1|0123456789ab|0|v9|房间",1)
	assert(d.rooms.values()[0].protocol==9)
	d.accept_beacon("192.168.0.2","ND1|0123456789ab|0|v9|房间",2)
	assert(d.rooms.size()==1)
	d.accept_beacon("192.168.0.2","ND1|0123456789ab|0|v10|房间",4000)
	assert(d.rooms.keys()==["192.168.0.2"] and d.rooms.values()[0].protocol==10)
	host.command("addbot")
	guest.discovery.refresh()
	await create_timer(1.1).timeout
	assert(guest.rooms[ip].name=="德州扑克 · 测试桌  2/9")
	busy.close()
	guest.join("客人","","LAN",ip)
	await create_timer(0.4).timeout
	assert(guest.active and not guest.discovery.running)
	guest.close_room()
	host.close_room()
	guest.discovery.start(false)
	assert(guest.discovery.receiver.get_local_port()==D.BEACON)
	var legacy=PacketPeerUDP.new()
	assert(legacy.bind(0,ip)==OK)
	legacy.set_dest_address(ip,D.BEACON)
	legacy.put_packet("ND1|旧版  2/9".to_utf8_buffer())
	await create_timer(0.25).timeout
	assert(guest.rooms[ip].name=="旧版  2/9")
	guest.discovery.tick(Time.get_ticks_msec()+D.TTL_MS+50)
	assert(guest.rooms.is_empty())
	guest.close_room()
	legacy.close()
	print("PASS active discovery without beacon, changes, TCP join, legacy and expiry")
	quit()
