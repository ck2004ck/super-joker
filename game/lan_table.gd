extends RefCounted
const H=preload("res://holdem.gd")
var paused=false
var remaining=0
var votes=[]
var observers={}
var viewing=false
var latency=-1
var sent_at=0
var path="user://lan-holdem-v1.dat"
var target=-1
var deadline=0
var standby=TCPServer.new()
var redirect=""
var redirect_port=0
var resuming=false

func reset():
	paused=false
	resuming=false
	remaining=0
	votes.clear()
	observers.clear()
	latency=-1
	sent_at=0
	target=-1
	deadline=0
	standby.stop()

func decorate(r,v,i):
	v.observer=i<0
	v.spectators=observers.size()
	v.paused=paused
	v.voted=i in votes
	v.votes=votes.size()
	v.migrating=target
	v.resume_host=resuming
	if i<0:v.me=0

func pause(r,on):
	if on==paused:return
	var now=Time.get_ticks_msec()
	if on:remaining=maxi(0,r.until-now)
	else:
		r.until=now+remaining
		r.bot_at=now+800
		r.clock_at=now
		resuming=false
	paused=on
	votes.clear()

func handle(r,i,op,n):
	var g=r.g
	var p=g.seats[i]
	if op=="vote" and g.phase and (resuming or (not g.offers and not g.waiting_rebuy() and not g.break_left)) and target<0:
		if resuming:
			if p.key==r.ticket:pause(r,false)
		else:
			if i in votes:votes.erase(i)
			else:votes.append(i)
			var count=g.seats.filter(func(s):return s.online and not s.bot).size()
			if votes.size()*2>count:pause(r,not paused)
		r.publish(false)
		return true
	if op=="away" and g.phase and not paused and not g.offers:
		p.away=not p.get("away",false)
		p.managed=p.away
		p.missed=0
		if not g.freezeout and g.phase==5:p.ready=not p.away and p.chips>=g.entry()
		r.publish(false)
		return true
	if op=="transfer" and p.key==r.ticket and can_transfer(r,n):
		target=n
		deadline=Time.get_ticks_msec()+20000
		r.publish(false)
		return true
	if target>=0:
		if op=="decline_host" and (i==target or p.key==r.ticket):
			target=-1
			r.publish(false)
		elif op=="accept_host" and i==target and n in range(1,65536):
			transfer(r,n)
		return true
	return paused

func can_transfer(r,i):
	var g=r.g
	if target>=0 or paused or g.phase not in [0,5] or g.waiting_rebuy() or g.break_left:return false
	return i>=0 and i<g.seats.size() and g.seats[i].key in r.keys.values()

func pack(r,public_only):
	var state={}
	for prop in r.g.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:state[str(prop.name)]=r.g.get(prop.name)
	state=state.duplicate(true)
	if public_only:
		state.deck=[]
		state.house_cards=[]
		state.actions_left=[]
		state.contracts=[]
		var visible=r.g.view(-1)
		for i in state.seats.size():
			state.seats[i].cards=visible.seats[i].cards
		if r.g.style>=H.FLOP:state.house_cards=visible.house_cards
	for p in state.seats:
		if not p.bot and not p.key.begins_with("reserved:"):p.key="reserved:"+p.key.sha256_text()
	return {"state":state,"room_id":r.discovery.room_token,"protocol":r.PROTOCOL,"owner":target if public_only else r.index(r.ticket),"speed":r.speed,"skill":r.skill,"bot":r.bot_id,"rev":r.rev,"left":remaining if paused else maxi(0,r.until-Time.get_ticks_msec())}

func checkpoint(r,explicit=false):
	if not r.host or r.mode!="LAN" or r.game_id or not r.g.hand:return false
	if not explicit and DisplayServer.get_name()=="headless" and path=="user://lan-holdem-v1.dat":return true
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return false
	f.store_var(pack(r,false))
	f.flush()
	var ok=f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(path+".tmp",path)==OK

func delete_save(r,digest):
	if r.active or r.joining or digest.is_empty() or FileAccess.get_sha256(path)!=digest:return false
	return r.trash_file(path,digest)

func restore(r,password):
	if r.active or r.joining:return false
	var f=FileAccess.open(path,FileAccess.READ)
	if not f:return false
	var data=f.get_var(false)
	f.close()
	if not valid(r,data):return false
	r.close_room()
	if r.server.listen(r.lan_port)!=OK:return false
	r.passcode=password
	r.ticket=Crypto.new().generate_random_bytes(16).hex_encode()
	adopt(r,data)
	return true

func valid(r,data):
	if not data is Dictionary or data.get("protocol")!=r.PROTOCOL or not data.get("state") is Dictionary:return false
	var s=data.state
	return s.get("seats") is Array and s.seats.size() in range(1,23) and data.get("owner",-1) in range(s.seats.size()) and s.get("phase") in range(6)

func adopt(r,data):
	r.setup(0)
	for prop in r.g.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and data.state.has(str(prop.name)):r.g.set(prop.name,data.state[str(prop.name)])
	var p=r.g.seats[data.owner]
	p.key=r.ticket
	for s in r.g.seats:s.online=s.bot or s.key==r.ticket
	r.nick=p.name
	r.skill=data.skill
	r.speed=data.speed
	r.bot_id=data.bot
	r.rev=data.rev+1
	r.mode="LAN"
	r.active=true
	r.host=true
	r.can_retry=false
	viewing=false
	resuming=r.g.phase!=0
	paused=resuming
	remaining=maxi(15000,data.left)
	r.until=Time.get_ticks_msec()+remaining
	r.discovery.start(true)
	var original=data.get("room_id","")
	if original is String and original.length()==12 and original.is_valid_hex_number(false):r.discovery.room_token=original
	r.publish(false)

func volunteer(r):
	if r.host or r.snap.get("migrating",-1)!=r.snap.me or viewing:return
	standby.stop()
	if standby.listen(r.lan_port)!=OK:
		r.error.emit("接任端口忙，请稍后再试")
		r.command("decline_host")
		return
	r.command("accept_host",standby.get_local_port())

func transfer(r,port):
	var id=r.keys.find_key(r.g.seats[target].key)
	if id==null or not r.peers.has(id):return
	var ip=r.peers[id].tcp.get_connected_host()
	if not ip.is_valid_ip_address():return
	var data=pack(r,true)
	var msg=Marshalls.raw_to_base64(var_to_bytes(data))
	if msg.length()>60000:
		target=-1
		r.error.emit("房间信息过大，请在回房后再转让")
		r.publish(false)
		return
	r.send_to(id,{"adopt":msg})
	for other in r.keys:
		if other!=id:r.send_to(other,{"redirect":ip,"port":port})
	# The former host connects to the accepting peer's actual TCP address.
	r.addr=ip
	r.lan_port=port
	r.join(r.nick,r.passcode,"LAN",ip,true)

func receive(r,d):
	if d.has("adopt"):
		if not standby.is_listening() or not r.active or r.snap.get("migrating",-1)!=r.snap.me or not d.adopt is String:return true
		var data=bytes_to_var(Marshalls.base64_to_raw(d.adopt))
		if not valid(r,data) or data.owner!=r.snap.me or data.state.phase not in [0,5] or data.state.session!=r.snap.session:return true
		var listener=standby
		standby=TCPServer.new()
		r.close_room()
		r.server=listener
		adopt(r,data)
		return true
	if d.has("redirect"):
		if not r.active or r.snap.get("migrating",-1)<0 or not d.redirect is String or not d.redirect.is_valid_ip_address():return true
		redirect=d.redirect
		redirect_port=int(d.get("port",0))
		r.fail("房主已变更 · 确认地址后重连 "+redirect)
		return true
	return false

func menu(t):
	var v=t.current
	var r=t.net
	var rows=[]
	var p=v.seats[int(v.me)]
	if v.phase:
		var label=t.tr2("投票继续","Vote resume") if v.paused else t.tr2("投票暂停","Vote pause")
		if v.resume_host:label=t.tr2("房主恢复对局","Host resume")
		elif v.voted:label=t.tr2("撤回投票","Withdraw vote")
		rows.append([label+" · %d"%v.votes,send.bind(t,"vote"),t.JADE,(not r.host if v.resume_host else v.migrating>=0 or v.waiting_rebuy or v.break_left>0)])
		rows.append([t.tr2("回到座位","Return") if p.get("away",false) else t.tr2("暂时离座","Sit out"),send.bind(t,"away"),t.PANE,v.paused or v.migrating>=0])
		rows.append([t.tr2("牌桌偏好","Preferences"),t.felt.options.bind(t),t.SKY])
		if r.host:rows.append([t.tr2("保存整桌","Save table"),save.bind(t),t.JADE])
	if v.migrating==v.me:
		rows.append([t.tr2("接受房主","Accept host"),accept.bind(t),t.JADE])
		rows.append([t.tr2("拒绝","Decline"),send.bind(t,"decline_host"),t.RED])
	elif r.host:
		if v.migrating>=0:rows.append([t.tr2("撤销转让","Cancel transfer"),send.bind(t,"decline_host"),t.RED])
		else:rows.append([t.tr2("转让房主","Transfer host"),choose_host.bind(t,0),t.SKY,not v.phase in [0,5] or v.paused or v.waiting_rebuy or v.break_left>0])
	var status=t.tr2("房主","Host") if r.host else "%d ms"%latency
	t.dialog.present_grid(t,t.tr2("联机管理","LAN controls")+" · "+status,t.tr2("观战 %d / 8 · 过半数即可暂停或继续 · 离座自动过牌或弃牌","Watching %d / 8 · Majority pauses or resumes · Away checks or folds")%v.spectators,rows,2,t.dialog.dismiss)

func save(t):
	t.dialog.dismiss()
	t.notify(t.tr2("已保存整桌至房主设备","Table saved on host device") if checkpoint(t.net,true) else t.tr2("保存失败","Save failed"))

func accept(t):
	t.dialog.dismiss()
	volunteer(t.net)

func send(t,op,n=0):
	t.dialog.dismiss()
	t.cmd(op,n)

func choose_host(t,offset):
	var choices=range(t.current.seats.size()).filter(func(i):return can_transfer(t.net,i))
	var rows=[]
	for i in choices.slice(offset,offset+6):
		rows.append([t.current.seats[i].name,send.bind(t,"transfer",i),t.SKY])
	if choices.size()>6:
		rows.append([t.tr2("上一页","Prev"),choose_host.bind(t,offset-6),t.PANE,offset<=0])
		rows.append([t.tr2("下一页","Next"),choose_host.bind(t,offset+6),t.PANE,offset+6>=choices.size()])
	t.dialog.present_grid(t,t.tr2("转让房主","Transfer host"),t.tr2("仅限在线玩家 · 对方 20 秒内确认后接任 · 其他客人请确认新地址重连","Online players only · Accept within 20s · Other guests confirm new address and reconnect"),rows,2,menu.bind(t))
