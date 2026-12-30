extends Node
const Game=preload("res://holdem.gd")
const Catalog=preload("res://catalog.gd")
var game_id=0
var speed=1
var skill=1
var tracker=false
var auto=false
var solo_paused=false
var original_save=null
var save_protected=false
var save_prefix="user://solo4-"
var lan=preload("res://lan_table.gd").new()
var lan_port=39281
signal chat_received(message)
const CHAT_LENGTH=60
const REACTIONS=6
const CHAT_WAIT=900
var messages=[]
var chat_time={}
signal update
signal error(msg)
var g=Game.new()
var snap={}
var host=false
var active=false
var mode="LAN"
var server=TCPServer.new()
var discovery=preload("res://discovery.gd").new()
var rooms=discovery.rooms
var peers={}
var keys={}
var ticket=""
var passcode=""
var nick=""
var addr=""
var rev=0
var bot_at=0
var bot_id=0
var until=0

var pulse=0
var heard={}
var joining=false
var serial=0
var can_retry=false
var joined_room=""
var host_lost=false
const PROTOCOL=10
const SCORED=[0,2,3,4,5,7,8,9]
const Rules=preload("res://room_rules.gd")
var region=0
var retry_at=0
var attempts=0
var grace={}
var clock_at=0
var synced_at=0

func _ready():
	discovery.protocol=PROTOCOL
	if OS.get_name()=="Android":
		discovery.android=JavaClassWrapper.wrap("net.nightdeal.Link")

func _exit_tree():
	discovery.stop()

func setup(id):
	game_id=id
	if id==0:
		g=Game.new()
		g.show_equity=true
		g.pace_runout=DisplayServer.get_name()!="headless"
	elif id==9:
		g=preload("res://mahjong.gd").new()
		g.region=region
	elif id in [10,11]:g=preload("res://chess.gd").new()
	elif id==6:g=preload("res://tractor.gd").new()
	elif id==7:g=preload("res://thirteen.gd").new()
	elif id in [4,8]:g=preload("res://casino.gd").new()
	else:g=preload("res://shedding.gd").new()
	if id!=0:g.variant=id
	g.cap=Catalog.MAX[id]

func switch_game(id):
	if not host or mode!="LAN" or g.phase!=0 or id not in Catalog.OPEN or id==game_id:return
	apply_rules(Rules.read(self,id))

func apply_rules(d):
	if not host or mode!="LAN" or g.phase!=0:return false
	var old=Rules.read(self,game_id)
	if not Rules.valid(d,g.seats.size(),old):
		error.emit("当前人数与玩法不匹配，请重新选择")
		return false
	if d==old:return true
	var reset=d.id!=game_id or d.buy!=old.buy or d.region!=old.region or (game_id==0 and (d.style!=old.style or d.freezeout!=old.freezeout))
	rebuild_room(d,reset)
	return true

func return_room():
	if not host or mode!="LAN" or g.phase==0:return
	rebuild_room(Rules.read(self,game_id),game_id==0 and g.freezeout)

# Replace only the game state. Keep the listening socket and every seat identity.
func rebuild_room(d,reset):
	var old=g
	var cash=game_id==0 and not g.freezeout
	region=d.region
	setup(d.id)
	g.room=old.room
	g.buy=d.buy
	g.timer=d.timer
	g.stakes=d.bb
	g.cap=d.cap
	if d.id==0:
		g.configure(d)
		if cash and not reset:
			g.reserve=old.reserve
			g.elapsed_ms=old.elapsed_ms
	elif d.id>=10:
		g.clock_mode=d.clock
		g.preferred=d.side
		g.takebacks=d.undo
	for p in old.seats:
		var i=g.sit(p.name,p.key)
		var seat=g.seats[i]
		seat.online=p.online
		if not reset:
			var void_hand=old.phase not in [0,5] and p.has("opening")
			seat.chips=p.opening if void_hand else p.chips
			if p.has("ledger"):seat.ledger=p.ledger.duplicate()
			if cash:
				for key in ["invested","cashed","retired","played","won","cover_balance","insurance","bank"]:
					if p.has(key):seat[key]=p[key]
				if void_hand:seat.played=maxi(0,seat.played-1)
		seat.ready=(p.bot or p.key==ticket) and (d.id!=0 or seat.chips>=g.entry())
	grace.clear()
	publish()

var slot_path=""

func legacy_path(id):
	var suffix="-region%d-r1"%region if id==9 and region else ""
	return save_prefix+str(id)+suffix+".dat"

func path_for(id):
	var legacy=legacy_path(id)
	if slot_path==legacy or slot_path.begins_with(legacy.trim_suffix(".dat")+"-slot-"):return slot_path
	return legacy

var trash=[]

func save_meta(path):
	if FileAccess.file_exists(path+".meta"):
		var f=FileAccess.open(path+".meta",FileAccess.READ)
		if f:
			var data=f.get_var(false)
			if data is Dictionary and data.get("label") is String and data.get("pin") is bool:return data
	return {"label":"","pin":false}

func put_meta(path,label,pin):
	var f=FileAccess.open(path+".meta.tmp",FileAccess.WRITE)
	if not f:return false
	f.store_var({"label":label.strip_edges().left(12),"pin":pin})
	f.flush()
	var ok=f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(path+".meta.tmp",path+".meta")==OK

func edit_slot(id,item,label,pin):
	if active or joining or not save_list(id).has(item):return false
	return put_meta(item.path,label,pin)

func trash_file(path,digest):
	if active or joining or not digest or not FileAccess.file_exists(path):return false
	var f=FileAccess.open(path,FileAccess.READ)
	if not f:return false
	var data=f.get_buffer(f.get_length())
	var complete=data.size()==f.get_length()
	f.close()
	if not complete or digest!=FileAccess.get_sha256(path):return false
	var meta=save_meta(path)
	if DirAccess.remove_absolute(path)!=OK:return false
	if FileAccess.file_exists(path+".meta"):DirAccess.remove_absolute(path+".meta")
	trash.append({"path":path,"data":data,"meta":meta,"expires":Time.get_ticks_msec()+10000})
	return true

func undo_left():
	var now=Time.get_ticks_msec()
	while trash and trash.front().expires<=now:trash.pop_front()
	return 0 if not trash else ceili((trash.back().expires-now)/1000.0)

func undo_delete():
	if active or joining or not undo_left():return false
	var item=trash.back()
	var path=item.path
	if FileAccess.file_exists(path):return false
	var f=FileAccess.open(path+".undo",FileAccess.WRITE)
	if not f:return false
	f.store_buffer(item.data)
	f.flush()
	var ok=f.get_error()==OK and f.get_length()==item.data.size()
	f.close()
	if not ok or FileAccess.file_exists(path) or DirAccess.rename_absolute(path+".undo",path)!=OK:return false
	if item.meta.label or item.meta.pin:put_meta(path,item.meta.label,item.meta.pin)
	trash.pop_back()
	return true

func save_list(id):
	var legacy=legacy_path(id)
	var prefix=legacy.get_file().trim_suffix(".dat")+"-slot-"
	var paths=[]
	for name in DirAccess.get_files_at(legacy.get_base_dir()):
		if name!=legacy.get_file():
			if not name.begins_with(prefix) or not name.ends_with(".dat"):continue
			if not name.trim_prefix(prefix).trim_suffix(".dat").is_valid_int():continue
		var path=legacy.get_base_dir().path_join(name)
		paths.append({"path":path,"time":FileAccess.get_modified_time(path)}.merged(save_meta(path)))
	paths.sort_custom(func(a,b):return a.pin if a.pin!=b.pin else a.time>b.time if a.time!=b.time else a.path.trim_suffix(".dat")>b.path.trim_suffix(".dat"))
	return paths

func delete_slot(id,item,digest):
	if active or joining or digest.is_empty():return false
	if not save_list(id).any(func(f):return f.path==item.path and f.time==item.time):return false
	if not trash_file(item.path,digest):return false
	if slot_path==item.path:slot_path=""
	return true

func new_slot(id):
	var legacy=legacy_path(id)
	if not FileAccess.file_exists(legacy):return legacy
	var stamp=int(Time.get_unix_time_from_system()*1000000)
	var base=legacy.trim_suffix(".dat")+"-slot-"
	while FileAccess.file_exists(base+str(stamp)+".dat"):stamp+=1
	return base+str(stamp)+".dat"

func save_details(item):
	var f=FileAccess.open(item.path,FileAccess.READ)
	if not f:return {}
	var data=f.get_var(false)
	if not data is Array or data.size()!=6 or not data[0] is Dictionary:return {}
	var state=data[0]
	var timestamp=item.time+Time.get_time_zone_from_system().bias*60
	var date=Time.get_datetime_string_from_unix_time(timestamp,true)
	if f.get_position()<f.get_length():
		var saved=f.get_line()
		if saved.length()==19:date=saved
	return {"date":date,"hand":int(state.get("hand",0)),"seats":state.get("seats",[]).size()}

# Keep the entry checkpoint in memory. The on-disk autosave remains crash-safe.
func begin_session():
	var path=path_for(game_id)
	original_save=null
	save_protected=false
	if not FileAccess.file_exists(path):return
	var f=FileAccess.open(path,FileAccess.READ)
	if not f:
		save_protected=true
		return
	var length=f.get_length()
	original_save=f.get_buffer(length)
	save_protected=original_save.size()!=length

func write_checkpoint(data):
	if save_protected:return false
	var path=path_for(game_id)
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file:return false
	file.store_buffer(data)
	file.flush()
	var ok=file.get_error()==OK and file.get_length()==data.size()
	file.close()
	return ok and DirAccess.rename_absolute(path+".tmp",path)==OK

func discard_progress():
	if mode!="SOLO" or not host:return false
	if save_protected:return true # No writes allowed when the prior save could not be read.
	if original_save!=null:return write_checkpoint(original_save)
	var path=path_for(game_id)
	return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path)==OK

func store_game():
	if mode!="SOLO" or not host or g.hand==0:return true
	var data={}
	for prop in g.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:data[prop.name]=g.get(prop.name)
	var payload=var_to_bytes([data,ticket,skill,speed,bot_id,tracker])
	var packet=PackedByteArray()
	packet.resize(4)
	packet.encode_u32(0,payload.size())
	packet.append_array(payload)
	packet.append_array(Time.get_datetime_string_from_system(false,true).to_utf8_buffer())
	return write_checkpoint(packet)

func resume_game(id,path=""):
	if path=="":
		path=path_for(id)
		if not FileAccess.file_exists(path):
			var files=save_list(id)
			if files.is_empty():return false
			path=files[0].path
	elif not save_list(id).any(func(item):return item.path==path):return false
	var file=FileAccess.open(path,FileAccess.READ)
	if not file:return false
	var state=file.get_var(false)
	file.close()
	if not state is Array or state.size()!=6 or not state[0] is Dictionary:return false
	close_room()
	slot_path=path
	setup(id)
	for prop in g.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and state[0].has(prop.name):g.set(prop.name,state[0][prop.name])
	if id==0 and not state[0].has("freezeout"):
		# A legacy game may already contain free top-ups. Don't invent event ranks.
		g.freezeout=false
		for s in g.seats:
			s.merge({"invested":g.buy,"place":0,"out_hand":0,"played":0,"won":0,"retired":false,"cashed":0})
	ticket=state[1]
	skill=state[2]
	speed=state[3]
	bot_id=state[4]
	tracker=state[5]
	if index(ticket)<0:return false
	mode="SOLO"
	begin_session()
	host=true
	active=true
	publish()
	return true

func close_room():
	lan.reset()
	messages.clear()
	chat_time.clear()
	retry_at=0
	attempts=0
	grace.clear()
	solo_paused=false
	original_save=null
	save_protected=false
	auto=false
	speed=1
	tracker=false
	active=false
	host=false
	joining=false
	server.stop()
	for s in peers:peers[s].tcp.disconnect_from_host()
	peers.clear()
	keys.clear()
	heard.clear()
	pulse=0
	snap={}
	g=Game.new()
	rev=0
	until=0
	rooms.clear()
	discovery.stop()

func fail(msg):
	close_room()
	error.emit(msg)

func create(n,p,transport,title,buy,bb,sec,cap,id=0,settings={}):
	close_room()
	can_retry=false
	host_lost=false
	joined_room=""
	lan.viewing=false
	lan.redirect=""
	if transport not in ["SOLO","LAN"]:return
	mode=transport
	setup(id)
	if id==0:g.configure(settings)
	if id in [10,11]:
		g.clock_mode=settings.get("clock",0)
		g.preferred=settings.get("side",0)
		g.shared=mode=="SOLO" and settings.get("shared",false)
		g.takebacks=mode=="SOLO" or settings.get("undo",false)
	if mode=="SOLO":
		slot_path=new_slot(id)
		begin_session()
	nick=n
	passcode=p
	ticket=Crypto.new().generate_random_bytes(16).hex_encode()
	if mode=="LAN":
		if server.listen(lan_port)!=OK:
			fail("房间端口被占用")
			return
		discovery.start(true)
	g.room=title
	g.stakes=bb
	g.buy=buy
	g.timer=sec
	g.cap=clampi(cap,g.min_players() if id==0 else Catalog.MIN[id],Catalog.MAX[id])
	if id==0:g.cap=mini(g.cap,Game.capacity(g.style,g.rules.protect))
	if id!=0 and not Catalog.allowed(id,g.cap):g.cap-=1
	g.sit(n,ticket)
	g.seats[0].ready=true
	host=true
	active=true
	publish()

func join(n,p,transport,dest,retry=false,watch=false):
	var transferring=host and retry and dest==addr and mode=="LAN"
	var room_id=rooms.get(dest,{}).get("token","")
	var same_table=can_retry and joined_room!="" and room_id==joined_room
	if not retry or not attempts:lan.viewing=watch
	close_room()
	if transport!="LAN":return
	if retry and dest==lan.redirect and lan.redirect_port in range(1,65536):
		lan_port=lan.redirect_port
		lan.redirect=""
	elif not retry or (dest!=addr and not same_table) or transport!=mode or ticket.is_empty() or (not can_retry and not transferring):
		host_lost=false
		joined_room=""
		ticket=Crypto.new().generate_random_bytes(16).hex_encode()
	addr=dest
	nick=n
	mode=transport
	passcode=p
	can_retry=true
	joining=true
	until=Time.get_ticks_msec()+14000

	var t=StreamPeerTCP.new()
	if not addr.is_valid_ip_address() or t.connect_to_host(addr,lan_port)!=OK:
		fail("请填写房主的局域网 IP")
		return
	peers[0]={"tcp":t,"buf":"","hello":false,"at":Time.get_ticks_msec()}

# A slow guest must not block the host clock or every other TCP connection.
func flush_peer(a):
	if not a.has("out") or a.out.is_empty():return
	var result=a.tcp.put_partial_data(a.out)
	if result[0]!=OK:
		a.tcp.disconnect_from_host()
	elif result[1]>0:a.out=a.out.slice(result[1])

func send_to(id,d):
	if not peers.has(id):return
	var a=peers[id]
	if not a.has("out"):a.out=PackedByteArray()
	a.out.append_array((JSON.stringify(d)+"\n").to_utf8_buffer())
	flush_peer(a)
	if a.out.size()>2097152:a.tcp.disconnect_from_host()

func hello(id):
	send_to(id,{"watch":lan.viewing,"key":ticket,"nick":nick,"pass":passcode,"protocol":PROTOCOL})

func index(key):
	for i in g.seats.size():
		if g.seats[i].key==key:return i
	return -1

func snapshot(i):
	var v=g.view(i)
	if mode=="LAN" and g.phase==0:v.room_rules=Rules.read(self,game_id)
	v.game_id=game_id
	if game_id==9 and g.phase!=0 and not g.round_uid.is_empty():
		# Cosmetic only: all seats see the same throw without consuming shuffle RNG.
		var roll=g.round_uid.hash()%36
		v.dice=[1+roll%6,1+int(roll/6)]
	if game_id!=0 and g.phase==5:v.round_uid=g.round_uid
	v.region=region if game_id==9 else 0
	v.rules_version=1
	v.speed=speed
	v.skill=skill
	v.tracker=tracker
	v.owner=index(ticket)
	if mode=="LAN":v.room_id=discovery.room_token
	v.auto=i>=0 and g.seats[i].managed
	if mode=="LAN":
		for j in v.seats.size():
			if not v.seats[j].online and game_id<10 and g.phase not in [0,5]:
				v.seats[j].grace_ms=maxi(0,grace.get(g.seats[j].key,0)-Time.get_ticks_msec())
	if game_id==0:lan.decorate(self,v,i)
	return v

func publish(reset=true):
	if g.phase==5:
		# Freeze the round delta before a guest can rebuy for the next hand.
		for seat in g.seats:
			if seat.has("opening") and not seat.has("delta"):
				seat.delta=seat.chips-seat.opening-seat.get("topup",0)+seat.get("cover_balance",0)-seat.get("cover_open",0)
				if game_id in SCORED:
					if not seat.has("ledger"):seat.ledger={"won":0,"lost":0,"count":0}
					seat.ledger.won+=maxi(0,seat.delta)
					seat.ledger.lost+=maxi(0,-seat.delta)
					seat.ledger.count+=1
	synced_at=Time.get_ticks_msec()
	if game_id>=10 or game_id==0:clock_at=synced_at
	if reset:
		lan.votes.clear()
		rev+=1
		var delay=int(randi_range(780,1520)/speed)
		bot_at=Time.get_ticks_msec()+(maxi(delay,520) if game_id==0 else delay)
		if game_id==0 and g.running_out:
			bot_at=synced_at+int((1500 if g.board.size()==4 else 990)/sqrt(speed))
		until=Time.get_ticks_msec()+(15000 if game_id==0 and g.offers else g.timer*1000)
		if g.turn>=0:until=maxi(until,grace.get(g.seats[g.turn].key,0))
	for id in lan.observers.keys():
		if game_id!=0:
			send_to(id,{"deny":"牌桌已切换玩法"})
			lan.observers.erase(id)
		else:
			var spectator=snapshot(-1)
			spectator.rev=rev
			spectator.left=maxi(0,until-Time.get_ticks_msec())
			send_to(id,spectator)
	for id in keys:
		var i=index(keys[id])
		if i>=0:
			var v=snapshot(i)
			v.rev=rev
			v.left=maxi(0,until-Time.get_ticks_msec())
			send_to(id,v)
	snap=snapshot(index(ticket))
	auto=snap.auto
	if host and mode=="LAN" and game_id==0 and g.hand and not lan.checkpoint(self):error.emit("整桌存档写入失败")
	if not store_game():error.emit("自动存档失败，原存档已保留")
	update.emit()

func command(op,n=0):
	if host and game_id>=10 and g.shared and g.phase==1:apply(g.turn,op,n)
	elif host:apply(index(ticket),op,n)
	elif active:send_to(0,{"op":op,"n":str(n) if op=="protect" else n,"rev":rev})

func apply(i,op,n):
	if i<0:return
	var p=g.seats[i]
	if game_id==0 and mode=="LAN" and lan.handle(self,i,op,n):return
	if op=="return_room" or op=="lobby":
		if p.key==ticket and (op=="return_room" or g.phase==5):return_room()
		return
	if game_id==0 and g.offers:
		if Time.get_ticks_msec()>=until:return
		if op in ["protect","pass_cover"] and g.decide(i,op=="protect",n):publish()
		return
	if game_id>=10 and g.phase==1:
		if sync_clock():return
		if op!="manage" and g.act(i,op,n):publish()
		return
	if game_id==0 and op=="bank":
		if mode=="LAN" and g.turn==i and p.get("bank",60)>=15 and Time.get_ticks_msec()<until:
			p.bank=p.get("bank",60)-15
			until+=15000
			publish(false)
		return
	if op=="manage" and g.phase not in [0,5]:
		p.managed=n==1
		if not p.managed:
			p.missed=0
			if game_id==0:p.away=false
		if g.turn==i:bot_at=Time.get_ticks_msec()+750
		publish(false)
		return
	if op in ["speed","tracker","change","skill"]:
		if p.key!=ticket:return
		if op=="speed" and n in [1,2,4]:speed=n
		elif op=="tracker" and g.phase==0:tracker=not tracker
		elif op=="skill" and g.phase==0:skill=clampi(n,0,3)
		elif op=="change":
			switch_game(n)
			return
		else:return
		publish(false)
		return
	if g.phase in [0,5]:
		if game_id==0 and op=="show_cards":
			if g.show_cards(i,n):publish(false)
			return
		if game_id==0 and g.locked():
			if op=="skip_break":
				if g.skip_break(p):publish(false)
				return
			if op in ["rebuy","decline"]:
				if g.resolve_rebuy(p,op=="rebuy"):
					if g.waiting_rebuy() and g.seats.any(func(s):return s.get("pending",false) and s.get("choice")=="addon") and p.get("pending",false):until=Time.get_ticks_msec()+g.timer*1000
					publish(false)
				return
			if g.waiting_rebuy():
				if op=="start":error.emit("等待补码决定")
				return
			if g.champion<0 and op!="start":return
			if g.champion>=0:return
		match op:
			"cash_out":
				if game_id!=0 or not g.cash_out(p):return
			"rebuy","rebuy_bots":
				if game_id!=0:return
				if op=="rebuy":
					if not g.rebuy(p):return
				elif p.key==ticket:
					for s in g.seats:
						if s.bot:g.rebuy(s)
				else:return
			"addbot","local":
				if p.key!=ticket or (op=="local" and (game_id<10 or not g.shared)):return
				bot_id+=1
				var seat=g.sit("","local" if op=="local" else "bot-"+str(bot_id))
				if seat<0:
					error.emit("座位已满")
					return
				g.seats[seat].ready=true
			"removebot":
				if p.key!=ticket:return
				for j in range(g.seats.size()-1,-1,-1):
					if g.seats[j].bot:
						if game_id!=0 and g.phase==5:
							g.phase=0
							g.board=[]
							for s in g.seats:
								s.active=false
								s.cards=[]
							if game_id==1:g.finish=[]
						g.seats.remove_at(j)
						if j<=g.dealer:g.dealer-=1
						g.winners=g.winners.filter(func(k):return k!=j).map(func(k):return k-1 if k>j else k)
						break
			"ready":
				if game_id==0 and (p.chips==0 or p.get("away",false)):return
				if game_id!=9 and p.chips==0:p.chips=g.buy
				p.ready=not p.ready
			"left","right":
				if g.phase!=0:return
				g.move(i,1 if op=="right" else -1)
			"start":
				if p.key!=ticket:return
				if game_id not in [0,9] and p.chips==0:p.chips=g.buy
				p.ready=game_id!=0 or (p.chips>0 and not p.get("away",false))
				for other in g.seats:
					if game_id>=10 and g.shared:other.ready=true
					if other.bot:
						if game_id not in [0,9] and other.chips==0:other.chips=g.buy
						other.ready=game_id!=0 or other.chips>0
				var opening=g.seats.map(func(s):return s.chips if s.ready and s.online else null)
				if game_id==0:
					opening.fill(null)
					for j in g.participants():opening[j]=g.seats[j].chips
				var enough=Catalog.allowed(game_id,g.seats.size()) or (game_id==0 and g.min_players()==1)
				if not enough or not g.start():
					if game_id==0:error.emit("锦标赛需全员准备" if g.freezeout else "对庄筹码不足，请重新买入" if g.style>=Game.FLOP else "现金桌至少需要两名有筹码且已准备的玩家")
					else:error.emit("需要 "+Catalog.count(game_id)+"，请补齐人数并准备")
					publish(false)
					return
				if game_id!=0:g.round_uid=Crypto.new().generate_random_bytes(16).hex_encode()
				for j in g.seats.size():
					var seat=g.seats[j]
					seat.erase("delta")
					seat.erase("opening")
					if opening[j]!=null:seat.opening=opening[j]
				publish()
				return
			"clear":
				if p.key!=ticket:return
				for s in g.seats:
					if not s.online:chat_time.erase(s.key)
				g.seats=g.seats.filter(func(s):return s.online)
				if game_id==1:g.finish=[]
				g.dealer=-1
				g.phase=0
				g.board=[]
				g.winners=[]
				g.best=[]
				g.result=""
				for s in g.seats:
					s.cards=[]
					s.active=false
					s.kind=""
			_:return
		publish(false)
	elif g.act(i,op,n):
		p.missed=0
		p.managed=false
		publish()
	elif i==g.turn:
		if i==index(ticket):error.emit("出牌不符合规则，请尝试提示")
		else:
			for id in keys:
				if keys[id]==p.key:send_to(id,{"notice":"操作不符合规则，请尝试提示"})

static func clean_chat(value):
	if not value is String or value.length()>CHAT_LENGTH:return ""
	var line=value.strip_escapes().strip_edges()
	for code in [0x2028,0x2029,0x202a,0x202b,0x202c,0x202d,0x202e,0x2066,0x2067,0x2068,0x2069]:
		line=line.replace(String.chr(code),"")
	return line.strip_edges()

func send_chat(text,icon=-1):
	if not active or mode!="LAN":return false
	var now=Time.get_ticks_msec()
	if now<chat_time.get(ticket,0):return false
	var content=clean_chat(text)
	if icon not in range(-1,REACTIONS) or (icon<0 and content.is_empty()):return false
	var packet={"chat":content if icon<0 else "","icon":icon}
	if host:relay_chat(ticket,packet)
	else:
		chat_time[ticket]=now+CHAT_WAIT
		send_to(0,packet)
	return true

# Chat never changes the game revision, turn clock or private game snapshots.
func relay_chat(key,packet):
	var now=Time.get_ticks_msec()
	var i=index(key)
	if i<0 or not g.seats[i].online or now<chat_time.get(key,0):return
	var message=read_chat(g.seats[i].name,packet)
	if message.is_empty():return
	chat_time[key]=now+CHAT_WAIT
	for peer in keys:send_to(peer,message)
	record_chat(message)

func read_chat(sender,packet):
	var icon=packet.get("icon",-1)
	if typeof(icon) not in [TYPE_INT,TYPE_FLOAT] or icon<-1 or icon>=REACTIONS or int(icon)!=icon:return {}
	var text=clean_chat(packet.chat)
	if icon<0 and text.is_empty():return {}
	return {"sender":sender,"chat":text if icon<0 else "","icon":int(icon)}

func record_chat(message):
	if message.is_empty():return
	messages.append(message)
	if messages.size()>40:messages.pop_front()
	chat_received.emit(message)

func receive(id,d):
	if not d is Dictionary:return
	if host and not keys.has(id) and not lan.observers.has(id) and d.has("ping"):return
	heard[id]=Time.get_ticks_msec()
	if d.has("ping"):
		if host:send_to(id,{"ping":1})
		elif lan.sent_at:lan.latency=Time.get_ticks_msec()-lan.sent_at
		return
	if host and lan.observers.has(id):return
	if d.has("chat"):
		if active and mode=="LAN":
			if host and keys.has(id):relay_chat(keys[id],d)
			elif not host and id==0 and d.get("sender") is String:record_chat(read_chat(d.sender.left(8),d))
		return
	if not host:
		if lan.receive(self,d):return
		if d.has("notice"):
			error.emit(str(d.notice))
			return
		if d.has("deny"):
			fail(str(d.deny))
			return
		if not d.has_all(["seats","me","rev","left","board","turn","phase","timer","log"]):return
		if int(d.get("game_id",-1)) not in Catalog.OPEN or (int(d.game_id)==0 and not d.has("style")):
			fail("版本不一致，请更新双方游戏")
			return
		# JSON numbers arrive as floats, but Array membership is type-sensitive
		# (phase in [0, 5], seat in winners, card in best).
		if typeof(d.phase) not in [TYPE_INT,TYPE_FLOAT] or d.phase!=int(d.phase):return
		d.phase=int(d.phase)
		var ids=["winners","best"]
		if int(d.game_id)>=10:ids.append_array(["board","moves","replay","clocks"])
		for field in ids:
			if not d.get(field) is Array:return
			d[field]=d[field].map(func(x):return int(x))
		game_id=int(d.game_id)
		region=int(d.get("region",0))
		if region not in range(Catalog.REGIONS.size()) or d.get("rules_version")!=1:
			fail("房规版本不兼容")
			return
		synced_at=Time.get_ticks_msec()
		attempts=0
		host_lost=false
		joined_room=str(d.get("room_id",""))
		speed=int(d.speed)
		skill=int(d.skill)
		tracker=d.tracker
		bot_at=Time.get_ticks_msec()+900
		auto=d.auto
		snap=d
		active=true
		joining=false
		rev=int(d.rev)
		until=Time.get_ticks_msec()+int(d.left)
		update.emit()
		return
	if not keys.has(id):
		if d.get("protocol")!=PROTOCOL:
			send_to(id,{"deny":"版本不一致，请更新双方游戏"})
			return
		var key=str(d.get("key",""))
		var name_tag=str(d.get("nick","")).strip_edges().left(8)
		if key.length()!=32 or not key.is_valid_hex_number(false) or d.get("pass")!=passcode or key==ticket or key in keys.values():
			send_to(id,{"deny":"口令错误或座位已在线"})
			return
		if d.get("watch",false):
			if game_id!=0 or lan.observers.size()>=8:
				send_to(id,{"deny":"观战仅开放德州，最多 8 人"})
				return
			lan.observers[id]=true
			publish(false)
			return
		if game_id==0:
			for s in g.seats:
				if s.key=="reserved:"+key.sha256_text():
					s.key=key
					break
		if game_id==0 and g.locked() and not g.late_open() and index(key)<0:
			send_to(id,{"deny":"比赛已锁定名单，仅允许原座位重连"})
			return
		if game_id!=0 and g.phase not in [0,5] and index(key)<0:
			send_to(id,{"deny":"本局进行中，请结算后加入"})
			return
		var returning=index(key)
		if g.sit(name_tag,key)<0:
			send_to(id,{"deny":"房间已满"})
			return
		keys[id]=key
		if returning>=0 and returning==g.turn and game_id<10 and grace.has(key):
			until=maxi(until,Time.get_ticks_msec()+3000)
		grace.erase(key)
		publish(false)
	elif d.get("rev")==rev and d.get("op")=="protect" and d.get("n") is String and d.n.length()<=17 and d.n.is_valid_int():
		apply(index(keys[id]),"protect",int(d.n))
	elif d.get("rev")==rev and d.get("n") is float and absf(d.n)<17179869184:
		apply(index(keys[id]),str(d.get("op")),int(d.n))

func schedule_retry():
	host_lost=true
	var count=attempts+1
	close_room()
	attempts=count
	retry_at=Time.get_ticks_msec()+count*1000
	error.emit("连接中断 · 自动重连 %d / 3"%count)

func lost(id):
	heard.erase(id)
	peers.erase(id)
	if not host:
		if mode=="LAN" and (active or attempts>0) and attempts<3:schedule_retry()
		else:fail("连接中断，可点重连")
	elif lan.observers.has(id):
		lan.observers.erase(id)
		publish(false)
	elif keys.has(id):
		var i=index(keys[id])
		keys.erase(id)
		lan.votes.erase(i)
		if lan.target==i:lan.target=-1
		if i>=0:
			grace[g.seats[i].key]=Time.get_ticks_msec()+15000
			if i==g.turn and game_id<10:until=maxi(until,grace[g.seats[i].key])
			g.seats[i].online=false
			g.seats[i].ready=false
			publish(false)

func tick_lan(now):
	if host and server.is_connection_available() and peers.size()<32:
		serial+=1
		peers[serial]={"tcp":server.take_connection(),"buf":"","at":now}
	for id in peers.keys():
		if not peers.has(id):continue
		var a=peers[id]
		var t=a.tcp
		t.poll()
		if t.get_status()==StreamPeerTCP.STATUS_CONNECTING:continue
		if t.get_status()!=StreamPeerTCP.STATUS_CONNECTED or (host and not keys.has(id) and not lan.observers.has(id) and now-a.at>15000):
			lost(id)
			continue
		flush_peer(a)
		if not host and not a.hello:
			a.hello=true
			hello(id)
		var count=t.get_available_bytes()
		if count>0:
			var data=t.get_data(mini(count,65536))[1]
			a.buf+=data.hex_encode()
			while peers.has(id):
				var pos=a.buf.find("0a")
				while pos>=0 and pos%2:pos=a.buf.find("0a",pos+1)
				if pos<0:break
				var line=a.buf.left(pos).hex_decode().get_string_from_utf8()
				a.buf=a.buf.substr(pos+2)
				receive(id,JSON.parse_string(line))
			if a.buf.length()>131072:
				t.disconnect_from_host()
				lost(id)

func sync_clock():
	var now=Time.get_ticks_msec()
	var elapsed=now-clock_at
	clock_at=now
	if g.count_time(elapsed):
		publish()
		return true
	return false

func _process(_dt):
	var now=Time.get_ticks_msec()
	if mode=="SOLO" and solo_paused:
		if game_id==0 and g.offers:until+=maxi(0,now-clock_at)
		clock_at=now
		synced_at=now
		if game_id>=10 and host and snap.has("clocks"):snap.clocks=g.clocks.duplicate()
		return
	if retry_at and now>=retry_at:
		var count=attempts
		join(nick,passcode,mode,addr,true,lan.viewing)
		attempts=count
		until=now+4000
		return
	if not active and not joining:
		discovery.tick(now)
		return
	if joining and now>until:
		if attempts>0 and attempts<3:
			schedule_retry()
			return
		if discovery.ios:
			var joined=peers.has(0) and peers[0].hello
			fail("已连接，等待房主响应超时" if joined else "直连超时，请检查本地网络权限和房主 IP")
		else:fail("连接超时，请检查局域网连接")
		return
	if mode=="LAN":
		if host:discovery.tick(now,(Catalog.REGIONS[region] if game_id==9 else Catalog.CN[game_id])+" · "+g.room+"  "+str(g.seats.size())+"/"+str(g.cap)+(" · 口令" if passcode else "")+(" · 游戏中" if g.phase not in [0,5] else ""),game_id)
		tick_lan(now)
	if active and now>=pulse:
		pulse=now+2400
		if not host:
			lan.sent_at=now
			send_to(0,{"ping":1})
		for id in heard.keys():
			if heard.has(id) and now-heard[id]>12500:
				if mode=="LAN" and peers.has(id):peers[id].tcp.disconnect_from_host()
				lost(id)
	if active and not host and mode=="LAN" and game_id==0 and lan.standby.is_listening() and snap.get("migrating",-1)!=snap.me:lan.standby.stop()
	if host and game_id==0 and lan.target>=0 and now>lan.deadline:
		lan.target=-1
		publish(false)
	if host and game_id==0 and lan.paused:
		clock_at=now
		until=now+lan.remaining
		return
	if host and game_id==0 and g.running_out:
		clock_at=now
		if now>=bot_at and g.run_next():publish()
		return
	if host and game_id==0 and g.offers:
		clock_at=now
		var o=g.offers[0]
		var bot=g.seats[o.seat].bot
		if now>=until or (bot and now>=bot_at):
			var accept=bot and now<until and o.mode==2 and o.fee<=1
			if g.decide(o.seat,accept):publish()
		return
	if host and game_id==0 and g.phase==5 and g.waiting_rebuy() and mode=="LAN" and now>=until:
		var expired=g.seats.filter(func(s):return s.get("pending",false))
		for seat in expired:g.resolve_rebuy(seat,false)
		if g.waiting_rebuy():until=now+g.timer*1000
		publish(false)
	if host and game_id==0 and g.break_left and not g.waiting_rebuy():
		g.break_left=maxi(0,g.break_left-now+clock_at)
		clock_at=now
		if not g.break_left:publish(false)
	if host and g.turn>=0:
		if game_id==0:
			g.elapsed_ms+=maxi(0,now-clock_at)
			clock_at=now
		var p=g.seats[g.turn]
		if game_id>=10:
			if sync_clock():return
			if p.bot and now>=bot_at:play_bot()
			return
		if p.bot and now>=bot_at:play_bot()
		elif not p.bot and (p.managed or not p.online) and now>=bot_at and now>=grace.get(p.key,0):protected_move()
		elif mode!="SOLO" and now>=until:command_timeout()

func play_bot():
	var move
	if game_id==0 and g.style>=Game.FLOP:move=[Game.House.options(g,g.turn).pick_random(),0]
	elif game_id==0:move=preload("res://bot.gd").decide(g.view(g.turn),skill)
	else:move=g.auto_move(skill)
	if g.act(g.turn,move[0],move[1]):publish()
	else:protected_move()

# No automatic wager, call, split, or bid on behalf of an absent human.
func protected_move():
	var i=g.turn
	var p=g.seats[i]
	var move=["fold",0]
	match game_id:
		0:
			if g.style>=Game.FLOP:move=["check" if "check" in Game.House.options(g,i) else "fold",0]
			else:move=["call" if p.bet==g.target and g.style!=Game.SHOVE else "fold",0]
		6,7,9:move=g.auto_move(1)
		8:move=["stand",0]
		4:move=["fold",0]
		_:
			if g.phase==2:move=["bid",0]
			else:
				var bits=g.suggest(i,1)
				move=["play",bits] if bits else ["pass",0]
	if g.act(i,move[0],move[1]):publish()

func command_timeout():
	if not host or mode=="SOLO" or g.turn<0:return
	var p=g.seats[g.turn]
	p.missed+=1
	if p.missed>=2:p.managed=true
	g.note_player(p,"连续超时，自动托管" if p.managed else "超时，系统代打一次","Timeout · Auto play" if p.managed else "Timeout · Auto move")
	protected_move()
