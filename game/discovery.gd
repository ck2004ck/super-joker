extends RefCounted

# 39282 receives the 0.3 beacons. Hosts answer active queries on a separate port.
const BEACON=39282
const QUERY=39283
const GROUP="239.255.153.81"
const FIND="SJ_FIND/1"
const TTL_MS=9000
var running=false
var serving=false
var rooms={}
var version=0
var receiver=PacketPeerUDP.new()
var paths={}
var next_send=0
var next_check=0
var started=0
var warnings=""
var last_reply={}
var android
var identity=""
var addresses=[]
var bursts=0
var room_token=""
var protocol=0
const Apple=preload("res://apple_bridge.gd")
var ios=OS.get_name()=="iOS"
var session=""
var service=""
var previous_ad=""
var next_poll=0

func bonjour(mode,ad=""):
	if not ios:return
	if mode=="stop":
		if session.is_empty():return
		session=""
		service=""
	elif ad.is_empty():
		session=Crypto.new().generate_random_bytes(8).hex_encode()
		service="starting"
		next_poll=0
	previous_ad=ad
	if not Apple.send("lan",{"mode":mode,"token":room_token,"id":session,"ad":ad}):
		service="error"

func poll_service(now):
	if session.is_empty() or now<next_poll:return
	next_poll=now+650
	var response=Apple.read("lan",session)
	if response.is_empty():return
	service=response.state
	if not serving:
		for row in response.rooms:accept_beacon(row[0],row[1],now)

func status(en):
	match service:
		"published":return "Bonjour · Published" if en else "Bonjour · 房间已发布"
		"error":return "Discovery failed · Check Local Network" if en else "发现服务异常 · 请检查本地网络权限"
		"searching":return "Bonjour · Searching" if en else "Bonjour · 正在搜索"
	return "Allow Local Network if prompted" if en else "如有提示，请允许本地网络访问"

static func local_v4(s):
	if not s.is_valid_ip_address() or s.contains(":"):return false
	var x=s.split(".")
	return x[0]=="10" or (x[0]=="192" and x[1]=="168") or (x[0]=="172" and int(x[1]) in range(16,32)) or s.begins_with("169.254.")

static func interfaces():
	var wifi={}
	for nic in IP.get_local_interfaces():
		var tag=(str(nic.name)+" "+str(nic.friendly)).to_lower()
		if ["zerotier","flclash","vmware","virtualbox","vethernet (default switch)","tailscale","wireguard","loopback","tun0"].any(func(k):return tag.contains(k)):continue
		for ip in nic.addresses:
			if local_v4(ip):wifi[ip]=nic.name
	# Windows may enumerate disconnected adapters with link-local fallback IPs.
	var routed={}
	for ip in wifi:
		if not ip.begins_with("169.254."):routed[ip]=wifi[ip]
	return routed if not routed.is_empty() else wifi

func android_wifi(enable):
	if android and Engine.has_singleton("AndroidRuntime"):
		var activity=Engine.get_singleton("AndroidRuntime").getActivity()
		if activity:android.wifiDiscovery(activity,enable)

func stop():
	bonjour("stop")
	if running:android_wifi(false)
	running=false
	receiver.close()
	for path in paths.values():path.close()
	paths.clear()
	rooms.clear()
	last_reply.clear()
	identity=""
	addresses.clear()
	version+=1

func start(is_host):
	stop()
	room_token=Crypto.new().generate_random_bytes(6).hex_encode() if is_host else ""
	running=true
	serving=is_host
	android_wifi(true)
	refresh()

func refresh():
	started=Time.get_ticks_msec()
	bursts=3
	next_send=0
	next_check=0
	if running:
		bonjour("host" if serving else "browse")
		rebind(true)

func rebind(force=false):
	var nets=interfaces()
	var sig=str(nets)
	if not force and sig==identity and receiver.is_bound() and warnings.is_empty():return
	if identity!="" and sig!=identity:
		rooms.clear()
		version+=1
	identity=sig
	addresses=nets.keys()
	for s in paths.values():s.close()
	paths.clear()
	receiver.close()
	warnings=""
	if receiver.bind(QUERY if serving else BEACON,"0.0.0.0")!=OK:
		warnings="发现端口忙，仍在广播" if serving else "广播端口忙，已切换到主动查询"
		if receiver.bind(0,"0.0.0.0")!=OK:
			warnings="无法监听，请手动输入房主 IP"
			return
	if ios:
		next_check=Time.get_ticks_msec()+5000
		return
	receiver.set_broadcast_enabled(true)
	for ip in nets:
		var path=PacketPeerUDP.new()
		if path.bind(0,ip)!=OK:continue
		path.set_broadcast_enabled(true)
		paths[ip]=path
		receiver.join_multicast_group(GROUP,nets[ip])
	next_send=0
	next_check=Time.get_ticks_msec()+5000

func send(sock,ip,port,bytes):
	return sock.set_dest_address(ip,port)==OK and sock.put_packet(bytes)==OK

func accept_beacon(ip,text,now):
	if not text.begins_with("ND1|") or not local_v4(ip):return
	var parts=text.split("|",true,3)
	var token=""
	var game=-1
	var wire=0
	if parts.size()==4 and parts[1].length()==12 and parts[1].is_valid_hex_number(false) and parts[2].is_valid_int():
		token=parts[1]
		game=int(parts[2])
		var rest=parts[3].split("|",true,1)
		if rest.size()==2 and rest[0].begins_with("v") and rest[0].substr(1).is_valid_int():
			wire=int(rest[0].substr(1))
			text="ND1|"+rest[1]
		else:text="ND1|"+parts[3]
		for other in rooms.keys():
			if other!=ip and rooms[other].get("token","")==token:
				if now-rooms[other].at<3500:return
				rooms.erase(other)
				version+=1
	var title=text.substr(4,44).strip_edges().replace("\n"," ").replace("\r"," ")
	if title.is_empty():return
	if not rooms.has(ip) and rooms.size()>=64:return
	if not rooms.has(ip) or rooms[ip].name!=title or rooms[ip].get("protocol",0)!=wire or rooms[ip].token!=token:version+=1
	rooms[ip]={"name":title,"at":now,"token":token,"game":game,"protocol":wire}

func read(sock,now,ad):
	for n in mini(sock.get_available_packet_count(),48):
		var packet=sock.get_packet()
		if packet.size()>192:continue
		var ip=sock.get_packet_ip()
		var port=sock.get_packet_port()
		if serving:
			if port<1024 or not local_v4(ip) or packet!=FIND.to_ascii_buffer():continue
			var key=ip+":"+str(port)
			if now-last_reply.get(key,-1000)<250 or last_reply.size()>=96:continue
			last_reply[key]=now
			send(receiver,ip,port,ad)
		else:accept_beacon(ip,packet.get_string_from_utf8(),now)

func tick(now,title="",game=-1):
	if not running:return
	if now>=next_check:
		next_check=now+5000
		rebind()
	var text="ND1|"+room_token+"|"+str(game)+"|v"+str(protocol)+"|"+title
	if ios:
		if serving and previous_ad!=text:bonjour("host",text)
		poll_service(now)
	var ad=text.to_utf8_buffer()
	for key in last_reply.keys():
		if now-last_reply[key]>1000:last_reply.erase(key)
	if receiver.is_bound():read(receiver,now,ad)
	for p in paths.values():read(p,now,ad)
	for ip in rooms.keys():
		if now-rooms[ip].at>TTL_MS:
			rooms.erase(ip)
			version+=1
	if ios or not receiver.is_bound() or now<next_send:return
	next_send=now+(480 if bursts>0 else (1600 if serving else 2500))
	bursts=maxi(bursts-1,0)
	var payload=ad if serving else FIND.to_ascii_buffer()
	var port=BEACON if serving else QUERY
	for p in paths.values():
		send(p,"255.255.255.255",port,payload)
		send(p,GROUP,port,payload)
	if paths.is_empty():
		send(receiver,"255.255.255.255",port,payload)
		send(receiver,GROUP,port,payload)

