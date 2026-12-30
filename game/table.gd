extends "res://art.gd"
const Room=preload("res://room.gd")
const Poker=preload("res://poker.gd")
const H=preload("res://holdem.gd")
const DEVELOPER_PROFILE="https://github.com/ck2004ck"
var net=Room.new()
var panel=Control.new()
var overlay=Node2D.new()
const Seasons=preload("res://seasons.gd")
const SkinMenu=preload("res://skin_menu.gd")
var chat=preload("res://table_chat.gd").new()
var room_options=preload("res://room_options.gd").new()
var room_rev=-1
var dialog=preload("res://dialog.gd").new()
var recap=preload("res://round_end.gd").new()
var updates=preload("res://updates.gd").new()
var menu=true
var joining_tab=false
var watch_only=false
var code_index=-1
var qr=[]
var addresses=[]
var fresh_deal=false
var folding=[]
var chairs=[]
var fields={}
var nick=""
var default_nick=""
var prefs_path="user://settings.cfg"
var password=""
var title="好友桌"
var address=""
var msg=""
var expiry=0
var log_open=false
var muted=false
var sliding=false
var devices=[]
var shown=-1
var current={}
var last_hand=0
var old_count=0
var anim=0.0
var amount
var archive=preload("res://history.gd").new()
var journal=preload("res://journal.gd").new()
var felt=preload("res://felt.gd").new()
var sfx=preload("res://sfx.gd").new()
var personal=preload("res://table_settings.gd").new()
var selected=-1
var options=[0,0,0,0]
var VALUES=[Room.Rules.BUY,Room.Rules.STAKES,Room.Rules.TIME,range(22,0,-1)]
var chess_ui=preload("res://chess_ui.gd").new()
var dice=preload("res://dice.gd").new()
var holdem=preload("res://holdem_ui.gd").new()
var guide=preload("res://guide.gd").new()
var region_filter=0
var region_text=""
var region_offset=0
var room_page=0
var tiles_only=false
var turn_flash=0
var accent_row=""
var accent_index=-1
var accent_at=0.0
var ledger_open=false
var raise_draft=null

func _ready():
	get_tree().auto_accept_quit=false
	get_tree().quit_on_go_back=false
	init_style()
	install_background()
	add_child(net)
	add_child(sfx)
	panel.theme=ui
	add_child(panel)
	add_child(recap)
	recap.setup(self)
	add_child(chat)
	chat.setup(self)
	add_child(dialog)
	dialog.setup(self)
	add_child(guide)
	guide.setup(self)
	add_child(overlay)
	add_child(updates)
	overlay.draw.connect(front)
	net.update.connect(refresh)
	net.error.connect(notify)
	get_viewport().size_changed.connect(layout)
	load_cfg()
	if cfg.resolution and not OS.has_feature("mobile") and DisplayServer.get_name()!="headless":
		if cfg.resolution==3:get_window().mode=Window.MODE_FULLSCREEN
		else:get_window().size=SIZES[cfg.resolution]
	go("main")
	updates.setup(self)

func wake():
	if OS.has_feature("mobile"):DisplayServer.screen_set_keep_on(cfg.awake and not menu)

func click_sound():
	sfx.button.call_deferred(sfx.feedback_id)

var connection_notice=false
func notify(text):
	connection_notice=false
	msg=text
	expiry=Time.get_ticks_msec()+3600
	if not net.active and (page=="lobby" or net.mode=="LAN" and net.can_retry):
		if net.lan.redirect:address=net.lan.redirect
		guide.close_panel()
		dialog.dismiss()
		save()
		home()

func clear_ui():
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	fields={}

func place(obj,x,y,w,h):
	panel.add_child(obj)
	obj.position=Vector2(x,y)
	obj.size=Vector2(w,h)
	return obj

func btn(text,x,y,w,h,fn,col=PANE,size=20):
	var b=Button.new()
	b.text=translate_ui(text)
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",size)
	for st in ["normal","pressed","hover","focus"]:
		b.add_theme_stylebox_override(st,style(col.lightened(0.09) if st=="hover" else col,1 if st=="pressed" else 5))
		b.add_theme_color_override("font_"+("" if st=="normal" else st+"_")+"color",NIGHT if col in [GOLD,CREAM] else Color.WHITE)
	b.button_down.connect(func():
		if cfg.motion and not cfg.eco:
			b.pivot_offset=b.size/2
			b.scale=Vector2(0.965,0.965))
	b.button_up.connect(func():b.scale=Vector2.ONE)
	b.pressed.connect(click_sound)
	b.pressed.connect(fn)
	return place(b,x,y,w,h)

func field(key,text,hint,x,y,w,limit=16):
	var e=LineEdit.new()
	e.max_length=limit
	e.text=text
	e.placeholder_text=translate_ui(hint)
	e.add_theme_stylebox_override("normal",style(NIGHT,0))
	e.add_theme_stylebox_override("focus",style(NIGHT,3))
	e.add_theme_color_override("font_color",CREAM)
	e.add_theme_color_override("font_placeholder_color",DIM)
	fields[key]=place(e,x,y,w,51)
	return e

func save():
	if fields.has("profile"):
		var value=fields.profile.text.strip_edges().left(8)
		if value!=default_nick:
			prefs.set_value("profile","nickname",value)
			if prefs.save(prefs_path)!=OK:
				prefs.set_value("profile","nickname",default_nick)
				notify(tr2("昵称保存失败","Could not save nickname"))
			else:
				default_nick=value
				nick=value
	if fields.has("nick"):
		nick=fields.nick.text.strip_edges()
		password=fields.pass.text
		if fields.has("title"):title=fields.title.text.strip_edges()
		if fields.has("addr"):address=fields.addr.text.strip_edges()

func switch_tab(join_tab):
	save()
	joining_tab=join_tab
	home()

func change(i):
	if page!="solo":save()
	options[i]=(options[i]+1)%VALUES[i].size()
	if page=="solo":
		go("solo")
		return
	if i==3:
		while not Catalog.allowed(game_id,VALUES[3][options[i]]):options[i]=(options[i]+1)%VALUES[i].size()
	home()

func toggle_viewer():
	save()
	watch_only=not watch_only
	home()

func delete_lan(digest,date):
	var remove=func():
		dialog.dismiss()
		save()
		var deleted=net.lan.delete_save(net,digest)
		home()
		if not deleted:notify(tr2("存档已变化或无法删除","Save changed or unavailable"))
	dialog.present(self,tr2("删除整桌存档？","Delete table save?"),date+"\n"+tr2("仅删除本机整桌恢复档 · 10 秒内可撤销。","Removes only this host checkpoint, not solo saves or history."),[[tr2("取消","Cancel"),restore_lan,PANE],[tr2("确认删除","Confirm delete"),remove,RED]],restore_lan)

func restore_lan():
	save()
	var digest=FileAccess.get_sha256(net.lan.path)
	var date=Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(net.lan.path)+Time.get_time_zone_from_system().bias*60,true)
	var restore=func():
		dialog.dismiss()
		if not net.lan.restore(net,password):notify(tr2("无法恢复整桌，请检查端口和存档","Cannot restore table; check port and save"))
	dialog.present(self,tr2("恢复上次德州牌桌？","Restore last poker table?"),date+"\n"+tr2("沿用原座位 · 使用当前输入的房间口令\n等待其他玩家重连后，房主在联机管理中继续","Keeps seats · Uses the password entered here\nWait for other players, then resume in LAN controls"),[[tr2("删除存档","Delete save"),delete_lan.bind(digest,date),RED],[tr2("取消","Cancel"),dialog.dismiss,PANE],[tr2("恢复整桌","Restore"),restore,JADE]],dialog.dismiss)

func launch():
	save()

	var mode="LAN"
	if joining_tab:
		if address.is_empty():
			notify("请填写房主 IP")
			return
		if incompatible(address):
			notify(tr2("联机版本不兼容，请双方更新游戏","Incompatible versions. Update both games."))
			return
		net.join(nick,password,mode,address,true,watch_only and game_id==0)
		if net.joining:home()
	else:
		net.create(nick,password,mode,title if title else "好友桌",VALUES[0][options[0]],VALUES[1][options[1]],VALUES[2][options[2]],VALUES[3][options[3]],game_id,holdem.settings if game_id==0 else chess_ui.settings)

var scanning=false

func scan_room():
	if scanning:return
	save()
	scanning=true
	net.discovery.android.scanRoom(Engine.get_singleton("AndroidRuntime").getActivity(),en)

func scan_result(result):
	if result=="pending":return
	scanning=false
	if not menu or page!="lobby" or not joining_tab or net.joining or result=="cancel":return
	if result=="denied":
		notify(tr2("授权相机后再点扫码，或直接输入 IP","Allow camera, then tap Scan again or enter IP"))
		return
	var ip=result.trim_prefix("qr:")
	if not result.begins_with("qr:") or ip.length()>15 or not net.discovery.local_v4(ip) or ip.split(".").size()!=4:
		notify(tr2("未识别到局域网地址，请重扫或手动输入 IP","No LAN address. Rescan or enter IP."))
		return
	for part in ip.split("."):
		if str(int(part))!=part:
			notify(tr2("地址码格式错误","Invalid address code"))
			return
	pick(ip)
	var join_scanned=func():
		dialog.dismiss()
		launch()
	dialog.present(self,tr2("加入这张牌桌？","Join this table?"),ip+"\n"+tr2("请与房主核对地址","Check the address with the host"),[[tr2("取消","Cancel"),dialog.dismiss,PANE],[tr2("确认加入","Join"),join_scanned,JADE]],dialog.dismiss)

func paste_ip():
	var ip=DisplayServer.clipboard_get().strip_edges()
	if ip.is_valid_ip_address():pick(ip)
	else:notify("请先复制房主 IP")

func pick(dest):
	save()
	address=dest
	if fields.has("addr"):fields.addr.text=address
	else:home()

func rescan():
	net.discovery.refresh()
	relist()

func network_info():
	var d=net.discovery
	var local=" / ".join(d.interfaces().keys().slice(0,2))
	if local.is_empty():local=tr2("未取得 Wi-Fi 地址","No Wi-Fi address")
	var retry=func():
		dialog.dismiss()
		if d.running:d.refresh()
		else:d.bonjour("browse")
	var body=local+"\n"+d.status(en)+"\n"+tr2("两台测试版可自动发现，旧版请手填房主 IP。","Use two test builds for discovery or join older hosts by IP.")
	dialog.present(self,tr2("本地网络","Local Network"),body,[[tr2("系统设置","App settings"),OS.shell_open.bind("app-settings:"),PANE],[tr2("重新检测","Retry"),retry,JADE]],dialog.dismiss)

func home():
	chat.dismiss()
	chat.toast_until=0
	room_options.close(self)
	modal_leave=false
	exit_app=false
	recap.close()
	page="lobby"
	if not net.joining:
		if joining_tab:net.discovery.start(false)
		else:
			net.discovery.stop()
			net.discovery.bonjour("browse")
	code_index=-1
	menu=true
	wake()
	log_open=false
	last_hand=0
	old_count=0
	current={}
	clear_ui()
	btn("返回",23,18,134,49,leave if net.joining or net.retry_at else back_out)
	if net.joining or net.retry_at:
		btn("取消连接",790,407,240,56,leave,GOLD)
		return
	history_button()
	btn("创建牌桌",600,72,282,56,switch_tab.bind(false),PANE if joining_tab else RED)
	btn("加入牌桌",894,72,282,56,switch_tab.bind(true),RED if joining_tab else PANE)
	if net.discovery.ios:btn(tr2("本地网络","Local Network"),173,590,218,49,network_info,JADE,18)
	field("nick",nick,"自动编号" if joining_tab else "小丑1号",600,177,282,8)
	field("pass",password,"可留空",894,177,282,12).secret=true
	if joining_tab:
		if game_id==0:btn(tr2("观战加入","Spectate") if watch_only else tr2("玩家加入","Play"),914,247,262,45,toggle_viewer,JADE if watch_only else PANE,17)
		var camera=OS.get_name()=="Android" and net.discovery.android and Engine.has_singleton("AndroidRuntime")
		field("addr",address,"房主 IP，例如 192.168.1.8",600,346,328 if camera else 448,45)
		if camera:btn(tr2("扫码","Scan"),940,346,108,51,scan_room,JADE)
		btn("粘贴",1060,346,116,51,paste_ip)
		btn("重新搜索",1032,444,144,54,rescan,JADE)
		relist()
	else:
		field("title",title,"房间名称",600,346,576,12)
		if game_id==0:holdem.settings_buttons(self,true)
		for i in 4:
			if game_id>=10:
				if i==0:chess_ui.settings_buttons(self,600,451,true)
				break
			if i==3 and not Catalog.allowed(game_id,VALUES[i][options[i]]):options[i]=VALUES[i].find(Catalog.MAX[game_id])
			var val=VALUES[i][options[i]]
			if game_id in [1,2,3,5,6,7,9] and i==1:
				btn(tr2("固定规则","Fixed"),600+i*146,451,138,51,func():pass).disabled=true
				continue
			btn([str(val),str(val) if game_id else holdem.stake_value(holdem.settings.style,val),str(val)+" 秒",str(val)+" 人"][i],600+i*146,451,138,51,change.bind(i),PANE,19)
	btn("加入牌桌" if joining_tab else "创建并入座",600,554,576,66,launch,RED if joining_tab else SKY,25)
	if game_id==0 and not joining_tab and FileAccess.file_exists(net.lan.path):btn(tr2("恢复整桌","Restore table"),920,239,247,43,restore_lan,PANE,17)
	if net.undo_left():undo_button=btn("",590,625,376,49,restore_deleted,GOLD,17)
	if net.can_retry:btn("重连上局",1022,635,154,41,retry,JADE,17)

func retry():
	net.join(net.nick,net.passcode,net.mode,net.lan.redirect if net.lan.redirect else net.addr,true,net.lan.viewing)
	if net.joining:home()

func incompatible(ip):
	return int(net.rooms.get(ip,{}).get("protocol",0)) not in [0,net.PROTOCOL]

func relist():
	for c in panel.get_children():
		if c.has_meta("listing"):
			panel.remove_child(c)
			c.queue_free()
	devices=[]
	shown=net.discovery.version
	for ip in net.rooms:
		if tiles_only and net.rooms[ip].game!=9:continue
		var prefix=tr2("版本不兼容 · ","Incompatible · ") if incompatible(ip) else tr2("重连 · ","Reconnect · ") if net.can_retry and net.joined_room and net.joined_room==net.rooms[ip].get("token","") else ""
		devices.append([ip,prefix+net.rooms[ip].name])
	if devices.is_empty():return
	room_page=clampi(room_page,0,devices.size()-1)
	var d=devices[room_page]
	var tile=btn(d[1]+"\n"+d[0],600,444,416,64,pick_room.bind(d[0]),JADE if address==d[0] else PANE,15)
	tile.disabled=incompatible(d[0])
	tile.clip_text=true
	tile.set_meta("listing",true)
	if devices.size()>1:
		btn(tr2("下一桌 ","Next ")+str(room_page+1)+"/"+str(devices.size()),600,514,416,30,next_room,PANE,15).set_meta("listing",true)

func pick_room(ip):
	pick(ip)
	relist()

func next_room():
	room_page=(room_page+1)%devices.size()
	relist()

func history_button():
	btn(tr2("历史战绩","History"),173,655,218,47,archive.open.bind(self) if game_id==0 else journal.open.bind(self),NIGHT,18)

func leave():
	journal.commit(self,true)
	archive.commit(self,true)
	holdem.reset()
	guide.close_panel()
	net.close_room()
	net.can_retry=false
	go("solo" if net.mode=="SOLO" else "lobby")

func toggle_log():
	holdem.standings=false
	log_open=not log_open
	table_ui()

func connection_changes(v):
	if current.is_empty() or current.get("room")!=v.room or net.mode!="LAN":return
	var changes=[]
	for p in v.seats:
		if p.bot:continue
		for prev in current.seats:
			if prev.name==p.name and not prev.bot and prev.online!=p.online:
				changes.append(p.name+(tr2(" 已重连"," reconnected") if p.online else tr2(" 已离线"," disconnected")))
	if changes:
		notify(" · ".join(changes))
		connection_notice=true
		expiry=Time.get_ticks_msec()+2200

func offline(p):
	var left=int(p.get("grace_ms",0))-Time.get_ticks_msec()+net.synced_at
	return tr2("离线","Offline")+(" %ds"%ceili(left/1000.0) if left>0 else "")

func action_label(v,i):
	var p=v.seats[i]
	if not p.online:return p.name+" · "+offline(p)
	return tr2("轮到你","Your turn") if v.me==i and not v.get("observer",false) else p.name+tr2(" 行动中"," to act")

func same_input(v):
	# A room update (speed, reconnect, time bank) need not be a new move.
	# Keep selections only while they still refer to the same private hand.
	if v.phase in [0,5] or current.is_empty() or covered:return false
	for key in ["game_id","hand","phase","me","room","auto","observer","paused"]:
		if current.get(key)!=v.get(key):return false
	if v.auto or v.get("observer",false) or v.get("paused",false):return false
	if v.game_id>=10:
		return current.turn==v.turn and current.last==v.last and current.board==v.board
	var me=int(v.me)
	if current.seats[me].cards!=v.seats[me].cards:return false
	if v.game_id in [1,2,3,5,6] and current.turn!=me:return true
	if current.turn!=v.turn:return false
	if v.game_id==0:
		for key in ["target","min","ceiling","raise","session"]:
			if current.get(key)!=v.get(key):return false
	return true

func refresh():
	var v=net.snap
	if v.is_empty():return
	if dialog.local_options and (v.phase==5 or v.game_id!=game_id or (v.get("offer",{}) and v.offer.seat==v.me)):
		personal.close(self)
	connection_changes(v)
	if not v.get("observer",false) and current.is_empty() and not net.host and net.nick and v.seats[int(v.me)].name!=net.nick:
		notify(tr2("昵称重复，本桌已分配：","Name in use. Assigned: ")+v.seats[int(v.me)].name)
	if net.mode=="LAN":
		var changed=v.phase==0 and (current.get("phase",-1)!=0 or room_rev!=net.rev)
		if changed or (v.phase!=0 and current.get("phase",-1)==0):
			chat.dismiss()
			room_options.close(self)
			guide.close_panel()
			holdem.reset()
			modal_leave=false
			exit_app=false
			log_open=false
			covered=false
			code_index=-1
			if changed and not current.is_empty():
				notify(tr2("已回到房间 · ","Room · ")+title_of(int(v.game_id))+tr2(" · 请重新准备"," · Ready up again"))
		elif v.phase==0 and room_options.seats!=v.seats.size() and (room_options.picking or not room_options.draft.is_empty()):
			room_options.close(self)
			notify(tr2("房间人数变化，请重新选择","Seat count changed. Please choose again."))
		room_rev=net.rev
	if v.phase==5 and current.get("phase",-1)!=5:chat.dismiss()
	if v.phase in [0,5] or v.turn!=current.get("turn",-1):ledger_open=false
	if v.game_id==0 and not current.is_empty() and current.game_id==0 and current.seats[int(current.me)].get("pending",false) and not v.seats[int(v.me)].get("pending",false):
		recap.close()
		if not modal_leave:dialog.dismiss()
	if v.phase!=5:recap.close()
	elif current.get("phase",-1)!=5 or v.hand!=last_hand:
		recap.requested=v.seats[int(v.me)].has("opening") or not v.seats.any(func(s):return s.has("opening"))
		if v.game_id==0:
			holdem.deal_at=Time.get_ticks_msec()+cfg.delay*1000
			var local=v.seats[int(v.me)]
			recap.requested=not v.observer and not holdem.watching and local.chips==0 and local.get("opening",0)>0 and not local.retired
	if v.game_id==0 and v.phase==0:holdem.reset()
	if v.game_id!=game_id:guide.close_panel()
	var keep_input=same_input(v)
	game_id=int(v.game_id)
	observe_accent(current,v)
	var keep_board=game_id>=10 and keep_input
	if not keep_board:chess_ui.reset(current,v)
	dice.observe(self,current,v)
	if game_id==0:holdem.follow(current,v)
	if v.turn==v.me and v.turn!=current.get("turn",-1):turn_flash=Time.get_ticks_msec()+1400
	if not keep_input:
		masks=0
		front_mask=0
		selected=-1
		sliding=false
		hover_index=-1
		last_drag=-1
		raise_draft=null
	if v.turn!=current.get("turn",-1) or v.hand!=last_hand or v.phase!=current.get("phase",0):
		show_history=false
		choosing=false
	var fresh=last_hand!=v.hand
	fresh_deal=fresh and v.phase==1
	folding.clear()
	if not fresh and not current.is_empty() and v.phase!=0:
		for i in mini(current.seats.size(),v.seats.size()):
			if current.seats[i].active and not v.seats[i].active and i<chairs.size():folding.append(chairs[i])
	if v.phase!=0:code_index=-1
	addresses=net.discovery.addresses if not net.discovery.addresses.is_empty() else get_addresses()
	old_count=0 if fresh else current.get("board",[]).size()
	if game_id==0 and not v.observer:
		felt.observe(self,current,v)
		if v.phase==5 and not v.freezeout and (fresh or current.get("phase")!=5) and v.seats.any(func(s):return s.online and not s.bot and not s.retired and s.get("opening",0)>0 and s.chips<v.entry):
			holdem.deal_at=maxi(holdem.deal_at,Time.get_ticks_msec()+15000)
	last_hand=v.hand
	if not current.is_empty() and v.auto and not current.auto:notify(tr2("托管中 · 点击上方「接管」恢复操作","Auto play · Tap Take back to resume"))
	if dialog.shield and (not v.get("offer",{}) or v.offer.seat!=v.me or v.get("paused",false) or current.get("offer")!=v.offer or current.get("phase")!=v.phase):dialog.dismiss()
	if game_id==0:archive.observe(self,v)
	else:journal.observe(self,v)
	if not covered and not current.is_empty() and not (game_id==0 and holdem.watching):
		if game_id<10:sfx.transition(current,v)
		elif not keep_board:chess_ui.feedback(self,current,v)
	current=v
	if not keep_board:anim=0.0
	menu=false
	wake()
	table_ui()
	if guide.visible:guide.refresh()

func cmd(op,n=0):
	if not net.host or op=="move":sfx.await_action(op)
	net.command(op,n)

func table_ui():
	clear_ui()
	var v=current
	var me=v.seats[int(v.me)]
	if recap.requested and v.phase==5 and not (covered or log_open or modal_leave):
		recap.show_round(self,v)
		return
	if recap.visible:recap.dismiss()
	var compact_bar=game_id==0 and v.phase!=0 and not (covered or v.get("observer",false) or v.get("paused",false) or v.get("migrating",-1)>=0)
	if compact_bar:holdem.toolbar(self,v,me)
	else:
		btn("退出",1170,16,90,46,confirm_leave,PANE,18)
		btn(tr2("设置","Setup"),987,16,73,46,personal.open.bind(self),SKY,16)
	if v.get("observer",false):
		btn(tr2("观战中","Watching"),22,16,114,46,func():pass,JADE,17).disabled=true
		btn(tr2("规则","Rules"),545,16,100,46,guide.open_panel,JADE,18)
		return
	if game_id==0 and net.mode=="LAN" and (not v.offer or v.paused) and not modal_leave:
		var label=tr2("联机","LAN") if net.host else ("%dms"%net.lan.latency if net.lan.latency>=0 else "LAN")
		if v.migrating==v.me:label=tr2("接任","Accept")
		if v.paused:label=tr2("继续","Resume")
		var lan_x=610 if compact_bar else 450 if v.phase not in [0,5] else 651 if v.phase else 511
		btn(label,lan_x,16,88 if v.phase else 155,46,net.lan.menu.bind(self),GOLD if v.paused or v.migrating==v.me else PANE if compact_bar else SKY,16)
		if v.paused or v.migrating>=0:return
	if not compact_bar:
		if v.phase!=0 or net.mode!="LAN":btn("记录",1068,16,90,46,toggle_log,PANE,18)
		if net.mode=="LAN" and not covered:btn(tr2("聊天","Chat"),1068 if v.phase==0 else 345,16,90,46,chat.open,JADE,18)
		btn("静音" if not muted else "开声",922,16,59,46,toggle_sound,PANE,13 if en else 16).set_meta("sound",true)
		if game_id<10:btn(("" if en else ["","标准","快速","","极速"][net.speed])+"×"+str(net.speed),844,16,72,46,toggle_speed,PANE,14).disabled=not net.host
	if modal_leave:return
	if not compact_bar and not covered and code_index<0:btn(tr2("规则","Rules"),545 if v.phase!=0 else 237,16,100,46,guide.open_panel,JADE,18)
	if covered:
		btn("显示手牌",484,633,312,56,reveal,SKY)
		return
	if code_index>=0:
		btn("×",805,216,52,47,close_code,RED,29)
		btn("下一项",492,635,270,54,toggle_code,JADE)
		return
	if v.phase==0 and net.mode=="LAN":
		btn(tr2("玩法参数","Settings"),350,16,144,46,room_options.edit.bind(self,game_id),SKY,17)
		if net.host and net.discovery.ios:btn(tr2("本地网络","Local Network"),966,86,210,47,network_info,JADE,17)
	if v.phase==0 and net.host:
		btn(tr2("难度 ","AI ")+tr2(LEVELS,["Easy","Normal","Hard","Expert"])[net.skill],688,16,146,46,cmd.bind("skill",(net.skill+1)%4),PANE,17)
		if net.mode!="SOLO":btn("切换玩法",350,634,125,58,room_options.choose.bind(self),SKY,17)
		if game_id in [1,2,3,5]:btn(tr2("记牌器 ","Count ")+tr2("开" if net.tracker else "关","On" if net.tracker else "Off"),535,16,142,46,cmd.bind("tracker"),JADE,17)
	elif not compact_bar and v.phase not in [0,5] and game_id<10 and (game_id!=0 or me.active):
		btn(tr2("接管","Back") if net.auto else "托管",750,16,86,46,toggle_auto,JADE if net.auto else PANE,17)
	if v.phase and game_id in Room.SCORED:
		var tally=me.get("ledger",{})
		var net_total=int(tally.get("won",0)-tally.get("lost",0))
		btn(tr2("本局收支","Session")+"\n%+d"%net_total,22,12,112,52,toggle_ledger,GOLD if ledger_open else JADE,16)
	if log_open:
		log_panel(v)
		return
	if v.phase==5:
		btn(tr2("领奖台","Podium") if game_id==0 and v.champion>=0 else tr2("结算","Result"),450,16,88,46,recap.reopen.bind(self),JADE,17)
	if game_id==0 and v.phase:
		if v.running_out:return
		if v.offer:
			if v.offer.seat==v.me and not dialog.visible and not v.paused:dialog.offer(self)
			return
		if v.phase==5:
			if v.can_show:btn(tr2("亮牌","Show"),345 if net.mode=="SOLO" else 862,80,100,43,holdem.show_hand.bind(self),JADE,18)
			holdem.controls(self,v,me)
			return
	if game_id>=10 and v.phase!=0:
		chess_ui.controls(self,v)
		if v.phase==1:return
	if v.phase in [0,5]:
		if net.host:
			if v.phase==5 and net.mode!="SOLO":btn(tr2("回到房间","Return to room"),26,634,164,58,cmd.bind("lobby"),SKY)
			if game_id<10 or v.phase==0:
				btn("添加人机" if v.seats.size()<v.cap else "座位已满",620,634,150,58,cmd.bind("addbot"),JADE).disabled=v.seats.size()>=v.cap
				if v.seats.any(func(s):return s.bot):btn("移除人机",780,634,154,58,cmd.bind("removebot"))
			btn(tr2("交换执色再战" if v.phase==5 else "开始对弈","Rematch" if v.phase==5 else "Play") if game_id>=10 else ("下一手" if v.phase==5 else "开始发牌"),985,630,267,68,cmd.bind("start"),GOLD,24)
			if v.seats.any(func(p):return not p.online):
				btn("清理离线",26 if v.phase==0 else 671,78 if v.phase==0 else 16,156,46,cmd.bind("clear"),PANE)
		if game_id==0 and me.chips<v.entry:
			if me.can_rebuy:btn(tr2("重新买入","Rebuy"),484 if net.host else 985,630,126 if net.host else 250,68,holdem.rebuy.bind(self),SKY)
		elif not net.host or (game_id!=9 and me.chips==0):
			btn("补码并准备" if game_id!=9 and me.chips==0 else ("取消准备" if me.ready else "准备"),350 if net.host else 985,630,250,68,cmd.bind("ready"),SKY)
		if v.phase==0:
			if net.host and (game_id!=0 or me.chips>=v.entry) and net.mode=="LAN" and addresses.size()>0:
				btn("地址码" if code_index<0 else "下一项",484,633,126,58,toggle_code,JADE)
			btn("向左换座",26,634,150,58,cmd.bind("left"))
			btn("向右换座",188,634,150,58,cmd.bind("right"))
	elif game_id!=0:
		variant_ui(v,me)
	elif v.turn!=v.me:felt.actions(self,v,me)
	elif v.turn==v.me:
		if net.mode=="LAN" and me.get("bank",0)>0:btn("+15s · %d"%me.bank,997,561,170,48,cmd.bind("bank"),SKY,17)
		if v.style>=H.FLOP:
			for j in v.house_actions.size():
				var op=v.house_actions[j]
				var cost=H.House.BET[op]*int(v.bb)
				var all_in=cost>0 and cost==me.chips
				var action=confirm_all.bind(int(me.bet+cost),op) if all_in else cmd.bind(op)
				btn(H.House.LABELS[op][int(en)]+(" · "+str(cost) if cost else ""),40+j*304,630,285,64,action,RED if all_in else GOLD if cost else PANE if op=="fold" else SKY)
			return
		var call_amt=mini(v.target-me.bet,me.chips)
		btn("弃牌",26,630,137,64,cmd.bind("fold"),PANE)
		var top=int(v.ceiling)
		if v.style==H.SHOVE and v.raise and top>v.target:
			btn("全下 "+str(top),200,630,310,64,confirm_all.bind(top),RED)
			return
		var call_all=call_amt>0 and call_amt==me.chips
		btn("跟注 "+str(call_amt) if call_amt else "过牌",175,630,156,64,confirm_all.bind(int(me.bet+me.chips),"call") if call_all else wager.bind("call",int(me.bet+call_amt)),RED if call_all else SKY,18)
		if v.raise and top>v.target:
			if v.fixed:
				btn(tr2("加注至 ","Raise to ")+str(top),402,630,278,64,confirm_all.bind(top) if top==me.bet+me.chips else wager.bind("raise",top),RED if top==me.bet+me.chips else GOLD)
				return
			var initial=str(mini(v.min,top)) if raise_draft==null else raise_draft
			var caption=Label.new()
			caption.text=tr2("加注到","Raise to")
			caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			caption.add_theme_font_size_override("font_size",17)
			caption.add_theme_color_override("font_color",CREAM)
			place(caption,337,636,83,52)
			amount=field("amount",initial,"加注到",422,637,118,9)
			amount.alignment=HORIZONTAL_ALIGNMENT_CENTER
			amount.add_theme_font_size_override("font_size",17)
			amount.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
			var slider=HSlider.new()
			slider.min_value=mini(v.min,top)
			slider.max_value=top
			slider.step=1
			slider.value=int(initial) if initial.is_valid_int() else slider.min_value
			slider.value_changed.connect(func(val):
				raise_draft=str(int(val))
				amount.text=raise_draft)
			amount.text_changed.connect(func(value):
				raise_draft=value
				# Update the rail without replacing partially typed text or
				# generating drag feedback from the numeric keyboard.
				if value.is_valid_int():slider.set_value_no_signal(int(value)))
			preload("res://chip_rail.gd").new().attach(slider,sfx)
			place(slider,550,667,370,40)
			felt.sizes(self,v,me.bet,slider)
			btn(tr2("确认加注","Raise"),929,630,147,64,raise_to,GOLD)
			if top==me.bet+me.chips:btn("全下 "+str(top),1087,630,165,64,confirm_all.bind(top),RED,17)
			else:btn(tr2("上限 ","Max ")+str(top),1087,630,165,64,select_raise.bind(slider,top),PANE,17)

func select_raise(slider,value):
	if slider.value!=value:sfx.chip_tick(inverse_lerp(slider.min_value,slider.max_value,value))
	slider.value=value
	raise_draft=str(int(value))
	amount.text=raise_draft

func wager(op,total):
	var p=current.seats[int(current.me)]
	var cost=total-p.bet
	if not cfg.guard or cost*2<=p.chips:
		cmd(op,total)
		return
	var revision=net.rev
	var send=func():
		dialog.dismiss()
		if net.active and revision==net.rev and current.turn==current.me:cmd(op,total)
	dialog.present(self,tr2("确认大额下注？","Confirm large wager?"),tr2("追加 %d，占剩余筹码 %.1f%% · 本轮总额 %d","Add %d (%.1f%% of your stack) · Total %d")%[cost,cost*100.0/p.chips,total],[[tr2("取消","Cancel"),dialog.dismiss,PANE],[tr2("确认下注","Confirm"),send,GOLD]],dialog.dismiss)

func confirm_all(total,op="raise"):
	var revision=net.rev
	var send=func():
		dialog.dismiss()
		if net.rev==revision and current.turn==current.me:cmd(op,total)
	var cost=total-current.seats[int(current.me)].bet
	var detail=tr2("再投入 %d · 本轮总额 %d · 剩余筹码 0","Add %d · Total %d · Stack left 0")%[cost,total]
	dialog.present(self,tr2("确认全下？","Go all in?"),detail,[[tr2("取消","Cancel"),dialog.dismiss,PANE],[tr2("确认全下","Confirm all in"),send,RED]],dialog.dismiss)

func solo_exit(keep):
	if net.mode!="SOLO" or not modal_leave:return
	var ok=net.store_game() if keep else net.discard_progress()
	if not ok:
		notify(tr2("存档操作失败，仍在牌桌中","Save operation failed. Table remains open."))
		return
	if not keep:
		archive.commit(self,false)
		journal.commit(self,false)
	var quitting=exit_app
	leave()
	if quitting:quit_game()

func confirm_leave():
	if modal_leave:return
	modal_leave=true
	sliding=false
	var actions=[["返回牌桌",reveal,PANE]]
	var heading=tr2("退出游戏？","Quit game?")
	var hint=""
	if net.mode=="SOLO":
		net.solo_paused=true
		if not exit_app:heading=tr2("退出单机牌桌？","Leave this table?")
		hint=tr2("不保存将恢复进桌前的存档；首次开局则不留存档。","Discard restores the previous save, if any.")
		actions.append([tr2("不保存退出","Discard & exit"),solo_exit.bind(false),RED])
		actions.append(["保存并退出",solo_exit.bind(true),JADE])
	else:
		if not exit_app:heading=tr2("解散房间？" if net.host else "离开牌桌？","Close room?" if net.host else "Leave table?")
		hint=tr2("解散后，所有玩家都会断开连接。" if net.host else "你将断开与房主的连接。","All players will disconnect." if net.host else "You will disconnect from the host.")
		if net.host and current.phase!=0:
			heading=tr2("退出对局？","Leave this game?")
			hint=tr2("回到房间可保留全员并调整玩法；解散会断开所有连接。","Return together to edit settings, or disband to disconnect everyone.")
			actions.append([tr2("回到房间","Return to room"),ask_return_room,SKY])
		actions.append(["解散房间" if net.host else "离开牌桌",leave_online,RED])
	dialog.present(self,heading,hint,actions,reveal)

func ask_return_room():
	if not net.host or net.mode!="LAN" or current.phase==0:return
	var event=game_id==0 and current.freezeout and current.champion<0
	if current.phase==5 and not event:
		cmd("return_room")
		return
	var prompt=tr2("本局作废，所有人一起回房并重新准备。","Void this round and return everyone to the room.")
	if event:prompt=tr2("将结束整场锦标赛并重置筹码，所有人保留座位。","End the entire tournament and reset chips. Everyone keeps their seat.")
	dialog.present(self,tr2("确认回到房间？","Return to room?"),prompt,[["返回牌桌",reveal,PANE],[tr2("确认回房","Confirm"),cmd.bind("return_room"),SKY]],reveal)

func leave_online():
	var quitting=exit_app
	leave()
	if quitting:quit_game()

func quit_game():
	# Stop pending button feedback and let the mixer retire active voices
	# before tearing down the scene, including during the victory sound.
	var playing=sfx.voices.any(func(player):return player.playing)
	sfx.paused=true
	sfx.configure(cfg,true)
	if playing:await get_tree().create_timer(0.12,true,false,true).timeout
	get_tree().quit()

func ask_quit():
	if dialog.visible:return
	if OS.get_name()=="iOS":
		dialog.present(self,tr2("退出游戏","Exit game"),tr2("从屏幕底部上滑返回主屏幕，或按主屏幕按钮。","Swipe up from the bottom or press the Home button."),[[tr2("知道了","OK"),dialog.dismiss,SKY]],dialog.dismiss)
	else:
		dialog.present(self,tr2("确定退出游戏？","Quit game?"),tr2("下次打开游戏时，可以继续已保存的单机牌局。","Saved games will be available next time."),[[tr2("取消","Cancel"),dialog.dismiss,PANE],[tr2("退出游戏","Quit game"),quit_game,RED]],dialog.dismiss)

func toggle_sound():
	muted=not muted
	sfx.configure(cfg,muted)
	table_ui()
func toggle_speed():
	if net.host:cmd("speed",1 if net.speed==4 else net.speed*2)
func raise_to():
	var me=current.seats[int(current.me)]
	var raw=amount.text.strip_edges()
	var n=int(raw) if raw.is_valid_int() else -1
	var minimum=mini(current.min,current.ceiling)
	if n<minimum or n>current.ceiling:
		notify(tr2("请输入 %d 至 %d 之间的整数筹码","Enter a whole number from %d to %d")%[minimum,current.ceiling])
		return
	if n==me.bet+me.chips:confirm_all(n)
	else:wager("raise",n)

func toggle_ledger():
	ledger_open=not ledger_open
	table_ui()

func draw_ledger():
	if game_id==0:
		holdem.info(self,current)
		return
	var d=current.seats[int(current.me)].get("ledger",{})
	var win=int(d.get("won",0))
	var loss=int(d.get("lost",0))
	box(20,78,300,194,NIGHT,9)
	box(25,83,290,184,INK,7)
	mid(tr2("本局收支 · 已结算 %d 手","Session · %d settled")%int(d.get("count",0)),25,115,290,19,CREAM)
	for i in 3:
		var col=[Color("72e8a4"),Color("ff8470"),GOLD][i]
		var y=155+i*42
		chip(53,y-2,col)
		label(tr2(["总盈利","总亏损","净盈亏"],["Winnings","Losses","Net"])[i],80,y,19,col)
		label("%+d"%[win,-loss,win-loss][i],166,y,20,col,126,HORIZONTAL_ALIGNMENT_RIGHT)

func toggle_code():
	code_index+=1
	if code_index>=addresses.size():code_index=-1
	else:qr=preload("res://address_code.gd").encode(addresses[code_index])
	table_ui()

func get_addresses():
	var a=[]
	for ip in IP.get_local_addresses():
		if not ip.is_valid_ip_address() or ip.contains(":"):continue
		if ip.begins_with("192.168."):a.push_front(ip)
		elif ip.begins_with("10.") or ip.begins_with("172."):a.append(ip)
	return a

func ips():
	return "   ".join(addresses.slice(0,3))

var undo_button
var dialog_undo
func _process(dt):
	personal.tick(self)
	if skins.strength:skins.clock+=dt
	var remaining=net.undo_left()
	for b in [undo_button,dialog_undo]:
		if is_instance_valid(b):
			b.visible=remaining>0
			b.text=tr2("撤销删除  ·  %d 秒","Undo delete  ·  %ds")%remaining
	if scanning:scan_result(net.discovery.android.scanStatus())
	sfx.clock(self)
	dice.tick(self,dt)
	anim+=dt*net.speed
	chess_ui.tick(self)
	if not menu and game_id==0:
		if not current.get("observer",false) and not current.get("paused",false) and current.get("offer",{}) and current.offer.seat==current.me and not dialog.visible and not covered and not modal_leave:
			guide.close_panel()
			chat.dismiss()
			dialog.offer(self)
		holdem.tick(self)
	if menu and page=="lobby" and joining_tab and not net.joining and shown!=net.discovery.version:relist()
	queue_redraw()
	overlay.queue_redraw()

func reveal():
	dialog.dismiss()
	exit_app=false
	net.solo_paused=false
	covered=false
	modal_leave=false
	table_ui()
func toggle_auto():
	cmd("manage",int(not net.auto))
func close_code():
	code_index=-1
	table_ui()

func _notification(what):
	if not is_node_ready():return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]:sfx.paused=what==NOTIFICATION_APPLICATION_PAUSED
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN]:sfx.focused=what==NOTIFICATION_APPLICATION_FOCUS_IN
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		felt.peeking=false
		sliding=false
		chess_ui.landing={}
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		chat.dismiss()
		if dialog.visible:return
		guide.close_panel()
		if menu:ask_quit()
		else:
			exit_app=true
			confirm_leave()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:back_out()
	elif what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and not menu and cfg.privacy:
		chat.dismiss()
		guide.close_panel()
		covered=true
		table_ui()
func back_out():
	if chat.visible:
		chat.dismiss()
		return
	if guide.visible:
		guide.close_panel()
		return
	if dialog.visible:
		if dialog.cancel.is_valid():dialog.cancel.call()
		return
	if menu:
		if page=="review":
			journal.close_review(self)
			return
		if page=="main":
			ask_quit()
			return
		if net.joining or net.retry_at:leave()
		else:go(menu_parent())
	elif code_index>=0:close_code()
	elif log_open:toggle_log()
	elif recap.visible:recap.inspect(self)
	elif modal_leave:reveal()
	else:confirm_leave()

func spacing(n):
	return minf(94,1120.0/maxi(1,n-1))
func hand_index(pos):
	var cards=current.seats[int(current.me)].cards
	var n=cards.size()
	if n==0 or pos.y<455 or pos.y>604:return -1
	if game_id==9:
		var k=floori((pos.x-640+n*40)/80.0)
		return k if k>=0 and k<n else -1
	if game_id==0:
		if n!=2 or absf(pos.y-522)>=65 or absf(pos.x-640)>=100:return -1
		return 0 if pos.x<640 else 1
	var step=spacing(n)
	var dx=pos.x-(640-(n-1)*step/2.0)
	if dx< -43 or dx>(n-1)*step+43:return -1
	return clampi(floori((dx+43)/step),0,n-1)

func tap_hand(pos):
	var index=hand_index(pos)
	if index<0 or index==last_drag:return
	if last_drag<0:sweep_steps=0
	else:sweep_steps+=absi(index-last_drag)
	if game_id==0 or (game_id==9 and current.phase==1):
		if selected!=index or (game_id==0 and cfg.peek and last_drag<0):pick_feedback(game_id==9,true,sweep_steps)
		selected=index
		last_drag=index
		return
	var before=masks
	if last_drag<0:drag=1 if not (masks&(1<<index)) else 0
	for j in range(mini(index,last_drag) if last_drag>=0 else index,maxi(index,last_drag)+1):
		if front_mask&(1<<j):continue
		if drag:masks|=1<<j
		else:masks&=~(1<<j)
	last_drag=index
	if before!=masks:pick_feedback(game_id==9,drag==1,sweep_steps)

func pick_feedback(piece,up=true,steps=0):
	if current.get("observer",false) or current.get("paused",false) or current.get("auto",false) or current.get("phase",0) in [0,5]:return
	sfx.pick(piece,up,steps)

func _input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:felt.peeking=false
	if e is InputEventMouseMotion and felt.peeking and not Rect2(535,451,210,157).has_point(to_local(e.position)):felt.peeking=false
	if chat.visible:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:chat.dismiss()
		return
	if guide.visible:
		if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:back_out()
		return
	if dialog.visible:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:back_out()
		return
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_ESCAPE:back_out()
		if e.keycode==KEY_F8:adjust("scan")
		if e.keycode==KEY_F11 and not OS.has_feature("mobile"):
			get_window().mode=Window.MODE_FULLSCREEN if get_window().mode==Window.MODE_WINDOWED else Window.MODE_WINDOWED
	if menu or recap.visible or not (e is InputEventMouseButton or e is InputEventMouseMotion):return
	var pos=to_local(e.position)
	if e is InputEventMouseButton:
		sliding=false
		last_drag=-1
		if game_id>=10 and current.phase==1 and not (modal_leave or covered or log_open) and e.button_index==MOUSE_BUTTON_LEFT:
			chess_ui.tap(self,current,pos,e.pressed)
			return
		if not e.pressed:return
		if code_index>=0 and not Rect2(410,206,460,267).has_point(pos) and not Rect2(492,635,270,54).has_point(pos):
			close_code()
			get_viewport().set_input_as_handled()
			return
		if modal_leave or covered or log_open or e.button_index!=MOUSE_BUTTON_LEFT:return
		var tiles=game_id==9 and current.phase in [1,4] and current.turn==current.me
		var poker=game_id in [1,2,3,5,6,7] and current.phase in [1,3]
		if (game_id==0 or tiles or poker) and hand_index(pos)>=0:
			if game_id==0:felt.peeking=cfg.peek
			sliding=true
			tap_hand(pos)
	elif not (modal_leave or covered or log_open or code_index>=0):
		if sliding:tap_hand(pos)
		elif not OS.has_feature("mobile") and not e.button_mask and current.phase in [1,3] and game_id in [0,1,2,3,5,6,7,9]:
			var index=hand_index(pos)
			if index!=hover_index:
				hover_index=index
				if index>=0 and not (current.auto or current.get("paused",false) or current.get("observer",false)):
					sfx.hover(game_id==9,index)

func front():
	if not (menu or covered or chat.visible or guide.visible or dialog.visible or recap.visible):chat.toast()
	if retro:
		for y in range(floori(surface.position.y),ceili(surface.end.y),4):overlay.draw_line(Vector2(surface.position.x,y),Vector2(surface.end.x,y),Color(0,0,0,0.074))
	if Time.get_ticks_msec()<expiry:
		if connection_notice:
			var width=clampf(face.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+40,174,790)
			overlay.draw_rect(Rect2(640-width/2,69,width,29),NIGHT)
			overlay.draw_rect(Rect2(640-width/2,96,width,3),GOLD)
			overlay.draw_string(face,Vector2(640-width/2,90),msg,HORIZONTAL_ALIGNMENT_CENTER,width,17,GOLD)
			return
		overlay.draw_rect(Rect2(305,305,670,72),NIGHT)
		overlay.draw_string(face,Vector2(305,352),msg,HORIZONTAL_ALIGNMENT_CENTER,670,23,GOLD)

func _draw():
	sky()
	personal.paint(self)
	Seasons.paint(self)
	paint.set_shader_parameter("title_screen",menu and page=="main")
	if menu:
		if page!="lobby":
			draw_menu()
			return
		logo(game_name())
		box(552,26,675,665,Color("152124"),12)
		box(552,20,675,660,Color("677b78"),12)
		box(557,25,665,650,Color("303d40"),10)
		if net.joining or net.retry_at:
			var retrying=net.attempts>0
			var left=maxi(0,ceili(((net.retry_at if net.retry_at else net.until)-Time.get_ticks_msec())/1000.0))
			mid(tr2("连接中断 · 正在重连","Disconnected · Reconnecting") if retrying else tr2("正在连接牌桌…","Connecting…"),560,312,660,29)
			mid(("%d / 3   ·   "%net.attempts if retrying else "")+"%d s"%left,560,360,660,22,GOLD)
			return
		mid("局域网  /  热点",600,283,576,21,JADE)
		label("玩家昵称",600,165,17,DIM)
		label("房间口令",894,165,17,DIM)
		label("房主地址" if joining_tab else "牌桌名称",600,335,17,DIM)
		if joining_tab:
			var local=" / ".join(net.discovery.addresses.slice(0,2))
			var hint=tr2("本机  ","Local  ")+local if local else "检查 Wi-Fi 连接，也可输入房主 IP"
			if net.discovery.warnings:hint=net.discovery.warnings
			if net.discovery.ios and net.discovery.service=="error":hint=net.discovery.status(en)
			label(hint,600,431,17,DIM,570)
			if devices.is_empty() and Time.get_ticks_msec()-net.discovery.started>5500:
				label("可输入房主 IP 直连，或检查同一 Wi-Fi 是否开启设备隔离",600,531,16,CREAM)
			if devices.is_empty():label(("暂未发现房间" if Time.get_ticks_msec()-net.discovery.started>5500 else "正在寻找附近牌桌…"),605,484,20,CREAM)
		else:
			if game_id<10:
				for i in 4:label(["初始筹码",tr2("规则","Rules") if game_id in [1,2,3,5,6,7,9] else (tr2("底注","Stake") if game_id else holdem.stake_label(self,holdem.settings.style)),"行动限时","人数上限"][i],602+i*146,438,17,DIM)
				if game_id!=0:label(tr2("连续两次超时自动托管 · 点击「接管」恢复操作","Two timeouts enable auto play · Take back anytime"),600,534,16,DIM)
			else:label(tr2("棋钟、执色与悔棋由房主设置","Host sets clock, side and takebacks"),600,434,18,DIM)
		if net.host_lost and net.can_retry:
			label(tr2("房主连接中断 · 请等房主恢复整桌后重连" if game_id==0 else "房主连接中断 · 请确认原房间仍在","Host offline · Wait for host, then reconnect"),600,663,16,GOLD,414)
		else:label("同一 Wi-Fi 或热点  ·  无需联网",600,663,17,DIM)
	else:draw_table()

func draw_table():
	var v=current
	var phase=int(v.phase)
	var me=int(v.me)
	var mine=v.seats[me]
	var t=int(v.turn)
	var secs=maxi(0,ceili((net.until-Time.get_ticks_msec())/1000.0))
	box(12,7,1256,68,NIGHT,10)
	box(16,7,1248,61,INK,8)
	var title_line=active_title()+"  /  "+v.room
	if game_id==0:
		title_line=holdem.title(self,v.freezeout)+"  /  "+tr2(H.CN,H.EN)[int(v.style)]
		if phase and v.freezeout:
			var elapsed=int(v.elapsed_ms)+(0 if phase==5 or net.solo_paused else Time.get_ticks_msec()-net.synced_at)
			var left=ceili((v.level_ms-elapsed%int(v.level_ms))/1000.0)
			title_line=holdem.title(self,true)+" · "+(tr2("下手升盲","Blinds up next") if int(elapsed/v.level_ms)>v.level_index else tr2("升盲 ","Level ")+("%02d:%02d"%[left/60,left%60]))
	if phase and game_id in Room.SCORED:
		var title_size=16
		while title_size>12 and face.get_string_size(title_line,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x>197:title_size-=1
		label(title_line,143,33,title_size,GOLD,197)
	else:label(title_line,24,49,20,GOLD,205 if phase==0 else 212 if net.mode=="LAN" else 310)
	var blinds=""
	if game_id==0 and phase:
		blinds=holdem.table_stakes(self,v)
	if phase and game_id in Room.SCORED:
		var line="#%d   "%int(v.hand)+blinds
		var font_size=16
		while font_size>12 and face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>197:font_size-=1
		if face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>197:line=blinds.replace(" ","")
		label(line,143,55,font_size,SKY,197)
	elif phase and net.mode=="LAN":
		label("#"+str(int(v.hand)),240,35 if blinds else 49,16,SKY,100)
		if blinds:label(blinds,240,55,15,SKY,100)
	elif phase:label(tr2("第 %d 局","Round %d")%int(v.hand),343,49,17,SKY,105 if phase==5 else 188)
	if t==me and Time.get_ticks_msec()<turn_flash:draw_rect(Rect2(18,73,1244,5),GOLD)
	if game_id!=0 and phase!=0:
		if game_id>=10:chess_ui.paint(self,v)
		else:draw_variant(v,me,secs)
		if log_open:draw_log()
		if ledger_open:draw_ledger()
		return
	draw_rect(Rect2(365,262,550,149),Color("123e322a"))
	if phase==0:
		if code_index<0:mid("等待好友入座" if v.seats.size()<2 else "好友牌桌",254,293,772,39)
		if code_index<0:
			var count_line="%d / %d 位玩家    ·    %d 筹码"%[v.seats.size(),int(v.cap),int(v.buy)]
			if game_id>=10:count_line=tr2("两人对弈 · 双方就绪后开局","Two seats · Ready to play")
			elif game_id in Catalog.EXTENDED and v.seats.size()>4:count_line+=tr2(" · 扩展模式"," · Extended")
			mid(count_line,345,339,590,21,GOLD)
		if code_index<0 and net.mode=="LAN":mid("房主 IP    "+(ips() if net.host else net.addr),210,388,860,21)
		if code_index<0 and net.host and net.discovery.ios:mid(net.discovery.status(en),325,463,630,17,CREAM)
		if code_index<0:mid(tr2("房主可添加人机 · 好友准备后开局","Add bots or wait for guests to ready up"),350,432,580,17,Color("ace2cb"))
	else:
		var pot_y=240 if v.board_b else 246
		box(474,pot_y-22,332,47,NIGHT,9)
		box(478,pot_y-19,324,39,INK,7)
		felt.stack(self,504,pot_y+7,v.pot)
		if v.style>=H.FLOP:
			mid(tr2("对庄 · 已投 ","Wagered ")+str(int(mine.total)) if phase<5 else tr2("庄家底牌","Dealer"),526,pot_y+7,258,20,GOLD)
			for j in 2:card(int(v.house_cards[j]) if phase==5 else -1,838+j*57,pot_y,0.48)
		else:
			var stage=tr2(Poker.STAGE,["Waiting","Preflop","Flop","Turn","River","Showdown"])[phase]
			var pot=tr2("底池 ","Pot ")+felt.units(self,v,v.pot) if phase<5 else tr2("结算","Result")
			felt.seat_text(self,pot,607,pot_y+8,158,22,GOLD)
			draw_rect(Rect2(692,pot_y-12,2,24),PANE)
			felt.seat_text(self,stage,747,pot_y+6,98,17,CREAM)
		if v.board_b:
			for row in 2:
				var cards=v.board if row==0 else v.board_b
				var y=305+row*74
				mid(str(row+1),415,y+7,50,19,GOLD)
				for j in 5:
					var x=500+j*70
					box(x-29,y-34,58,68,Color("184f40"))
					if j<cards.size():card(int(cards[j]),x,y,0.54)
		for i in (0 if v.board_b else 5):
			var x=432+i*104
			box(x-46,282,92,126,Color("184f40"))
			if i<v.board.size():
				var gap=0.19 if v.running_out else 0.12
				var p=clampf((anim-gap*(i-old_count))/(0.52 if i==4 else 0.38),0,1) if i>=old_count and cfg.motion and not cfg.eco else 1.0
				var c=int(v.board[i])
				card(c if p>=0.5 else -1,x,345-8*sin(PI*p),1,0,c in v.best,maxf(0.04,absf(cos(p*PI))),not v.best.is_empty() and c not in v.best)
				if i>=old_count:skins.burst(self,Vector2(x,345),anim-gap*(i-old_count)-0.25,Vector2(42,53),skins.poker.foil)
		if v.running_out:mid(tr2("全下 · 公开底牌","All-in · Showdown"),220,436,840,21,GOLD)
		elif v.offer:mid(v.seats[int(v.offer.seat)].name+tr2(" · 保险决定 %d 秒"," · Protection %ds")%secs,220,436,840,21,GOLD)
		elif phase==5:mid(v.result,220,436,840,21,GOLD)
		elif not v.observer and mine.active and not felt.hidden(self) and cfg.tips and felt.hint:
			mid(felt.hint,365,437,550,18,CREAM)
	var spots=[Vector2(640,536),Vector2(176,504),Vector2(145,343),Vector2(225,186),Vector2(480,144),Vector2(800,144),Vector2(1055,186),Vector2(1135,343),Vector2(1104,504)]
	var n=v.seats.size()
	chairs.clear()
	for i in n:
		var pl=v.seats[i]
		var rel=posmod(i-me,n)
		var status=felt.status(self,v,pl,i)
		if i==t and i!=me and net.mode!="SOLO" and pl.online and phase in [1,2,3,4] and not (v.offer or v.running_out):
			status+=" · %ds"%secs
		var pos=spots[roundi(9.0*rel/n)] if n<=9 else Vector2(640,536)
		if n>9 and rel>0:
			var idx=rel-1
			if idx<7:pos=Vector2(112+176*idx,139)
			else:pos=Vector2(99+174*(idx%2)+(909 if idx>=15 else 0),243+int(((idx-7)%8)/2)*98)
			chairs.append(pos)
			box(pos.x-81,pos.y-43,162,87,RED if not pl.online else GOLD if i==t or i in v.winners else SKY if pl.ready else NIGHT)
			box(pos.x-78,pos.y-40,156,81,INK)
			felt.seat_text(self,felt.role(self,v,i)+pl.name,pos.x,pos.y-17,152,16,GOLD if i==t else CREAM)
			mid(felt.units(self,v,pl.chips)+" / "+felt.units(self,v,pl.bet),pos.x-76,pos.y+4,152,16,SKY)
			if pl.active and pl.cards.is_empty() and phase!=5:
				for k in 2:card(-1,pos.x-65+k*17,pos.y+22,0.19)
				felt.seat_text(self,status,pos.x+16,pos.y+28,116,16,CREAM if pl.online else RED)
			else:felt.seat_text(self,status if not pl.online or pl.cards.is_empty() else Guide.card_names(pl.cards),pos.x,pos.y+28,152,16,RED if not pl.online else CREAM)
			continue
		if n==2 and rel==1:pos=Vector2(640,145)
		if phase and v.board_b and pos.y<150:pos.y=135
		if i==me:pos=Vector2(455,525) if phase and not v.observer else Vector2(445 if n>9 else 408,533)
		chairs.append(pos)
		var x=pos.x
		var y=pos.y
		var is_me=i==me
		var equity=""
		for rate in v.get("rates",[]):
			if rate.seat==i and not rate.pool:equity=" %.1f%%"%(rate.equity*100)
		var active_col=GOLD if i==t or i in v.winners else (SKY if pl.ready else Color("60736f"))
		if not pl.online:active_col=RED
		if is_me and phase and not v.observer:
			felt.hero(self,v,pl,status+equity,active_col,secs)
		else:
			var half=85 if n>9 else 105
			box(x-half,y-41,2*half,96,NIGHT,8)
			box(x-half,y-46,2*half,94,active_col,8)
			box(x-half+4,y-42,2*half-8,86,INK,6)
			box(x-half+8,y-6,2*half-16,31,NIGHT,4)
			var suffix=equity if equity else tr2(" · 机"," · AI") if pl.get("bot",false) else ""
			felt.seat_text(self,felt.role(self,v,i)+pl.name+suffix,x,y-15,2*half-12,17,CREAM if pl.online else DIM)
			felt.seat_text(self,felt.units(self,v,pl.chips)+"  ·  "+status,x,y+15,2*half-16,17,Color("ff8470") if not pl.online else GOLD if i==t or i in v.winners else CREAM if pl.active else DIM)
			if t==i and pl.online and net.mode!="SOLO":draw_rect(Rect2(x-half+10,y+29,(2*half-20)*clampf(float(secs)/v.timer,0,1),5),SKY)
			if pl.bet:
				var b=Vector2(x,y).lerp(Vector2(640,330),0.28)
				if is_me:b=Vector2(822,528)
				if y<220:b=Vector2(x+(-162 if x<=640 else 162),y+60 if y>160 else y-35)
				if not is_me and y>450:b=Vector2(x+142 if x<640 else x-142,y-52)
				box(b.x-49,b.y-21,98,40,NIGHT)
				felt.stack(self,b.x-29,b.y+5,pl.bet)
				felt.seat_text(self,felt.units(self,v,pl.bet),b.x+16,b.y+7,59,18,CREAM)
		if not pl.active and not (phase==5 and v.style==H.SHOW and pl.cards.size()==2):continue
		for j in 2:
			var tx=640+(j-0.5)*102 if is_me else x+(j-0.5)*34
			var ty=525 if is_me else y+49
			var hover=is_me and (selected==j or (not OS.has_feature("mobile") and Rect2(tx-46,ty-65,92,125).has_point(get_local_mouse_position())))
			var p=clampf((anim-j*0.09-rel*0.045)/0.43,0,1) if fresh_deal and cfg.motion and not cfg.eco else 1.0
			var ease_val=1+2.4*pow(p-1,3)+1.4*pow(p-1,2)
			var c=int(pl.cards[j]) if pl.cards.size()==2 and not (is_me and felt.hidden(self)) else -1
			var dest=Vector2(640,333).lerp(Vector2(tx,ty-(14 if hover else 0)),ease_val)
			card(c,dest.x,dest.y,(1.08 if hover else 1.0) if is_me else (0.55 if phase==5 else 0.35),(j-0.5)*0.13+(1-p)*0.5,c in v.best or hover,1.0,not v.best.is_empty() and c not in v.best)
	if phase and not v.observer and mine.active:
		if cfg.peek and felt.hidden(self) and not covered:
			box(553,504,174,40,NIGHT)
			mid(tr2("按住看牌","Hold to peek"),553,531,174,18,GOLD)
	if phase in [1,2,3,4]:holdem.turn_cue(self,v)
	if anim<0.42:
		var f=anim/0.42
		for origin in folding:
			var dest=origin.lerp(Vector2(640,350),f)
			for j in 2:card(-1,dest.x+18*j,dest.y-sin(PI*f)*44,0.56*(1-f),f*2.0+j*0.2)
	if game_id==0:felt.paint(self,v)
	box(12,615,1256,100,NIGHT,10)
	box(16,615,1248,94,INK,8)
	if v.get("observer",false):
		mid(tr2("只读观战 · 仅显示已公开的牌","Spectating · Public cards only"),0,668,1280,21,SKY)
		return
	if v.get("paused",false) or v.get("migrating",-1)>=0:
		mid(tr2("已暂停 · 点击上方继续","Paused · Tap Resume above") if v.paused else tr2("等待房主转让确认","Waiting for host transfer"),0,668,1280,21,GOLD)
		return
	if phase in [0,5]:
		if code_index>=0 and code_index<addresses.size():
			box(410,206,460,267,NIGHT)
			draw_rect(Rect2(553,219,174,174),Color.WHITE)
			for row in 21:
				for col in 21:
					if qr[row][col]:draw_rect(Rect2(577+col*6,243+row*6,6,6),Color.BLACK)
			mid(addresses[code_index],410,421,460,22,GOLD)
			mid(tr2("安卓加入页可扫码 · 也可复制 IP 粘贴","Scan on Android or paste this IP"),410,453,460,17)
		if game_id==0 and phase==5:
			if v.waiting_rebuy:mid(tr2("等待补码","Rebuy pending")+(" · %d s"%secs if net.mode=="LAN" else ""),210,668,355,20,GOLD)
			elif v.break_left:mid(tr2("休息 · %d 秒","Break · %ds")%maxi(0,(int(v.break_left)-Time.get_ticks_msec()+net.synced_at)/1000),210,668,550,20,GOLD)
			elif holdem.watching:mid(tr2("观战中","Watching"),410,668,158,20,SKY)
			elif v.freezeout and not net.host and v.champion<0:mid(tr2("等待下一手","Waiting for next hand"),343,668,390,22,SKY)
		elif not net.host:mid("已准备" if mine.ready else "准备后参与下一手",343,668,390,22,SKY)
	elif t!=me and (game_id!=0 or not mine.active or not mine.chips or v.auto or v.style==5 or v.style>=10):
		mid("等待其他玩家行动" if mine.active else "正在旁观本手",0,665,1280,23,DIM)
	if log_open:draw_log()
	if ledger_open:draw_ledger()

func draw_log():
	box(724,82,520,519,NIGHT)
	label(tr2("整场战绩","Standings") if holdem.standings else tr2("对弈记录","Move log") if game_id>=10 else "牌局记录",750,122,22,GOLD)

func log_panel(v):
	var entries=v.get("log_en",v.log) if en else v.log
	var body=RichTextLabel.new()
	body.name="GameLog"
	body.add_theme_font_override("normal_font",face)
	body.add_theme_font_size_override("normal_font_size",18)
	body.add_theme_color_override("default_color",CREAM)
	body.add_theme_constant_override("line_separation",7)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.scroll_following=true
	place(body,750,140,470,382)
	body.text="\n".join(entries) if entries else tr2("暂无记录","No entries yet")
	if holdem.standings:
		body.scroll_following=false
		holdem.stats_panel(self,v,body)
	body.gui_input.connect(scroll_log.bind(body))
	btn("收起记录",745,537,478,54,toggle_log,SKY)

func scroll_log(e,body):
	if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		body.get_v_scroll_bar().value-=e.relative.y

const Catalog=preload("res://catalog.gd")
const Guide=preload("res://guide.gd")
const Casino=preload("res://casino.gd")
var page="main"
var online_menu=false
var game_id=0
var solo_size=4
var en=false
var prefs=ConfigFile.new()
var cfg={"season":0,"auto_update":false,"english":false,"quality":1,"resolution":0,"fps":1,"scan":true,"motion":true,"volume":3,"eco":false,"sync":true,"scale":1,"skill":1,"privacy":false,"render":0}
var masks=0
var drag=-1
var last_drag=-1
var sweep_steps=0
var hover_index=-1
var covered=false
var show_history=false
var choosing=false
var modal_leave=false
var exit_app=false
var surface=Rect2(0,0,1280,720)
const LEVELS=["新手","普通","困难","专家"]
const FRAMES=[30,60,90,120]
const SIZES=[Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]
func tr2(a,b):
	return b if en else a
func title_of(id):
	return (Catalog.EN if en else Catalog.CN)[int(id)]
func active_title():
	return (Catalog.REGIONS_EN if en else Catalog.REGIONS)[net.region] if game_id==9 else title_of(game_id)
func game_name():
	return active_title()+"   /   "+Catalog.count(game_id,en)
func load_cfg():
	cfg.merge({"wall":0,"shade":1})
	cfg.merge(felt.DEFAULTS.duplicate(true))
	if sfx.touch.supported():cfg.buzz=2
	cfg.merge(skins.DEFAULTS)
	for key in sfx.DEFAULTS:
		if key!="volume":cfg["sfx_"+key]=sfx.DEFAULTS[key]
	if prefs.load(prefs_path)==OK:
		default_nick=str(prefs.get_value("profile","nickname","")).strip_edges().left(8)
		nick=default_nick
		for k in cfg:cfg[k]=prefs.get_value("options",k,cfg[k])
	cfg.season=clampi(int(cfg.season),0,4)
	cfg.buzz=sfx.touch.setting(cfg.buzz)
	personal.configure(self)
	apply_cfg()
func apply_cfg():
	en=cfg.english
	retro=cfg.scan
	four_color=cfg.four_color
	skins.configure(cfg)
	sfx.configure(cfg,muted)
	Engine.max_fps=30 if cfg.eco else FRAMES[cfg.fps]
	paint.set_shader_parameter("motion",cfg.motion and not cfg.eco)
	paint.set_shader_parameter("density",120.0 if cfg.eco else [150.0,240.0,360.0][cfg.quality])
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if cfg.sync else DisplayServer.VSYNC_DISABLED)
	var win=get_window()
	win.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if cfg.render==0 else Window.CONTENT_SCALE_MODE_VIEWPORT
	win.content_scale_size=[Vector2i(1280,720),Vector2i(1152,648),Vector2i(960,540)][cfg.render]
	layout()

func layout():
	var size=get_viewport_rect().size
	if size.x<=0 or size.y<=0:return
	var safe=Rect2(Vector2.ZERO,size)
	if OS.get_name() in ["Android","iOS"]:
		var area=Rect2(DisplayServer.get_display_safe_area())
		var ratio=size/Vector2(DisplayServer.window_get_size())
		if area.has_area():safe=safe.intersection(Rect2(area.position*ratio,area.size*ratio))
		if not safe.has_area():safe=Rect2(Vector2.ZERO,size)
	var fit=minf(safe.size.x/1280.0,safe.size.y/720.0)*[0.85,0.93,1.0][cfg.scale]
	scale=Vector2.ONE*fit
	position=safe.get_center()-Vector2(640,360)*fit
	surface=Rect2(-position/fit,size/fit)
	bg.position=surface.position-Vector2.ONE
	bg.size=surface.size+Vector2(2,2)

func adjust(k):
	var limits={"season":5,"quality":3,"resolution":4,"fps":4,"volume":5,"scale":3,"skill":4,"render":3}
	if k.begins_with("sfx_"):limits[k]=5
	cfg[k]=(cfg[k]+1)%limits[k] if limits.has(k) else not cfg[k]
	prefs.set_value("options",k,cfg[k])
	prefs.save(prefs_path)
	if k=="resolution":
		if cfg.resolution==3:get_window().mode=Window.MODE_FULLSCREEN
		else:
			get_window().mode=Window.MODE_WINDOWED
			get_window().size=SIZES[cfg.resolution]
			get_window().move_to_center()
	apply_cfg()
	if not menu:table_ui() # refresh current controls
	else:go(page)

func menu_parent():
	match page:
		"skins":return "settings"
		"games":return "type"
		"regions":return "games"
		"solo","lobby":
			return "regions" if game_id==9 else "games"
	return "main"

func choose_mode(online):
	online_menu=online
	go("games")
	if online:net.discovery.bonjour("browse")

func open_game():
	if not online_menu:go("solo")
	else:enter_lobby()

func choose_game(id):
	game_id=id
	solo_size=clampi(4,Catalog.MIN[id],Catalog.MAX[id])
	net.region=0
	if id==9:
		region_filter=0
		region_offset=0
		region_text=""
		go("regions")
		return
	open_game()

func select_region(i):
	net.region=i
	var recent=prefs.get_value("mahjong","recent",[])
	recent.erase(i)
	recent.push_front(i)
	prefs.set_value("mahjong","recent",recent)
	prefs.save(prefs_path)
	open_game()

func region_page(filter_id):
	region_offset=0
	region_filter=filter_id
	go("regions")

func star_region(i):
	var stars=prefs.get_value("mahjong","stars",[])
	if i in stars:stars.erase(i)
	else:stars.append(i)
	prefs.set_value("mahjong","stars",stars)
	prefs.save(prefs_path)
	go("regions")

func turn_regions(offset):
	region_offset=offset
	region_rows(region_text)

func region_rows(query):
	if query!=region_text:region_offset=0
	region_text=query
	for b in panel.get_children():
		if b.has_meta("region") or b.has_meta("pager"):
			panel.remove_child(b)
			b.queue_free()
	var stars=prefs.get_value("mahjong","stars",[])
	var indices=[Catalog.MJ.ORDER,stars,prefs.get_value("mahjong","recent",[])][region_filter]
	var term=query.strip_edges().to_lower()
	var ids=indices.filter(func(i):return i in Catalog.MJ.ORDER and (term.is_empty() or (Catalog.REGIONS[i]+Catalog.REGIONS_EN[i]+Catalog.MJ.ALIASES[i]+Catalog.MJ.HINT[i]).to_lower().contains(term)))
	var pages=maxi(1,ceili(ids.size()/5.0))
	region_offset=clampi(region_offset,0,pages-1)
	if pages>1:
		var prev=btn(tr2("上一页","Prev"),158,61,161,47,turn_regions.bind(region_offset-1),PANE,18)
		prev.disabled=region_offset==0
		prev.set_meta("pager",true)
		var next=btn(tr2("下一页","Next")+"  %d/%d"%[region_offset+1,pages],937,61,180,47,turn_regions.bind(region_offset+1),PANE,18)
		next.disabled=region_offset+1==pages
		next.set_meta("pager",true)
	var j=0
	for i in ids.slice(region_offset*5,region_offset*5+5):
		var text=(Catalog.REGIONS_EN if en else Catalog.REGIONS)[i]
		var hint=tr2(Catalog.MJ.HINT,Catalog.MJ.SHORT)[i]
		btn(text+"    /    "+hint,158,209+70*j,850,55,select_region.bind(i),SKY if j==0 else PANE).set_meta("region",true)
		btn("★" if i in stars else "☆",1022,209+70*j,95,55,star_region.bind(i),GOLD if i in stars else INK,26).set_meta("region",true)
		j+=1
	if j==0:btn(tr2("没有匹配的玩法","No matches"),158,265,950,66,func():pass,INK).set_meta("region",true)

func nearby_tiles():
	enter_lobby()
	tiles_only=true
	switch_tab(true)
func open_developer_profile():
	if OS.shell_open(DEVELOPER_PROFILE)!=OK:
		DisplayServer.clipboard_set(DEVELOPER_PROFILE)
		notify(tr2("无法打开浏览器，已复制 GitHub 主页地址","Browser unavailable. GitHub profile link copied."))

func go(dest):
	chat.dismiss()
	chat.toast_until=0
	recap.close()
	dialog.dismiss()
	save()
	page=dest
	net.discovery.stop()
	menu=true
	wake()
	code_index=-1
	current={}
	log_open=false
	show_history=false
	choosing=false
	modal_leave=false
	exit_app=false
	covered=false
	last_hand=0
	clear_ui()
	if page=="lobby":
		home()
		return
	if page=="main":
		var credit=btn("@ck",23,22,120,51,open_developer_profile,NIGHT,23)
		credit.icon=preload("res://github-white.svg")
		credit.add_theme_constant_override("icon_max_width",38)
		credit.add_theme_constant_override("h_separation",7)
		credit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		credit.tooltip_text=tr2("开发者 @ck · 打开 GitHub 主页","Developer @ck · Open GitHub profile")
		btn("设置",257,552,186,66,go.bind("settings"),SKY,24)
		btn("开始游戏",458,539,364,82,go.bind("type"),RED,32)
		btn(tr2("退出游戏","Exit game"),837,552,186,66,ask_quit,INK,23)
		updates.entry(self,23,647,282,48)
		btn("中文  /  English",1035,647,222,48,adjust.bind("english"),NIGHT,17)
		return
	if page=="games":
		for i in Catalog.CN.size():
			var live=i in Catalog.OPEN
			btn(title_of(i)+("   ·   "+Catalog.count(i,en) if live else tr2("   ·   开发中","   ·   Soon")),147+(i%2)*502,126+int(i/2)*76,482,61,choose_game.bind(i),[RED,SKY,JADE,PANE][i%4] if live else INK,21).disabled=not live
		btn("返回",490,598,300,58,back_out)
		return
	if page=="regions":
		for j in 3:btn(tr2(["全部地区","收藏","最近玩过"],["Regions","Stars","Recent"])[j],158+173*j,130,160,52,region_page.bind(j),JADE if region_filter==j else PANE)
		field("region",region_text,tr2("搜索地区或玩法","Search"),686,130,431).text_changed.connect(region_rows)
		region_rows(region_text)
		btn("返回",158 if online_menu else 490,586,254 if online_menu else 300,63,back_out)
		if online_menu:btn(tr2("搜索附近麻将桌","Find nearby tables"),430,586,687,63,nearby_tiles,RED)
		return
	if page=="skins":
		SkinMenu.controls(self)
		return
	if page=="settings":
		btn(tr2("皮肤工坊","Skins"),147,54,171,49,go.bind("skins"),GOLD,19)
		btn(tr2("更换背景","Backgrounds"),328,54,176,49,personal.gallery.bind(self),JADE,19)
		btn(tr2("牌桌偏好","Table preferences"),844,54,275,49,felt.options.bind(self),SKY,19)
		var vals={"quality":tr2(["低","标准","高"][cfg.quality],["Low","Normal","High"][cfg.quality]),"render":["100%","90%","75%"][cfg.render],"scale":["85%","93%","100%"][cfg.scale],"fps":str(FRAMES[cfg.fps]),"volume":str(cfg.volume*25)+"%","resolution":["1280 × 720","1600 × 900","1920 × 1080",tr2("全屏","Full screen")][cfg.resolution]}
		var keys=["quality","resolution","render","fps","sync","scan","motion","eco","scale","volume","privacy","english"]
		var labels=tr2(["背景画质","分辨率","渲染精度","帧率上限","垂直同步","扫描线","动态背景","飞行省电","界面比例","音效设置","切后台遮牌","英文界面"],["Quality","Window","Render","FPS cap","VSync","CRT lines","Motion","Eco mode","UI scale","Sound","Hide on blur","English"])
		if sfx.touch.supported():labels[9]=tr2("音效设置与震动","Sound & haptics")
		keys.append_array(["season","auto_update"])
		labels.append_array(tr2(["主题","自动检查更新"],["Theme","Auto check"]))
		vals["season"]=(Seasons.EN if en else Seasons.CN)[cfg.season]
		for i in keys.size():
			var k=keys[i]
			var fixed=k=="resolution" and OS.has_feature("mobile")
			var val=tr2("自适应","Auto") if fixed else vals.get(k,tr2("开","On") if cfg[k] else tr2("关","Off"))
			btn(labels[i]+"    /    "+val,147+(i%2)*502,120+int(i/2)*64,482,51,sfx.settings.bind(self) if k=="volume" else adjust.bind(k),JADE if cfg[k] and not vals.has(k) else PANE,21).disabled=fixed
		var profile=field("profile",default_nick,tr2("留空自动编号","Auto if blank"),259,601,320,8)
		profile.text_submitted.connect(func(_value):go("main"))
		updates.entry(self,599,601,291,54)
		btn(tr2("保存并返回","Save & back"),907,601,226,54,go.bind("main"),RED)
		return
	if page=="type":
		btn("单机游戏",624,270,530,76,choose_mode.bind(false),RED,26)
		btn("联机游戏",624,365,530,76,choose_mode.bind(true),SKY,26)
	elif page=="solo":
		history_button()
		if net.undo_left():undo_button=btn("",624,594,530,48,restore_deleted,GOLD,18)
		if game_id==0:holdem.settings_buttons(self,false)
		elif game_id<10:btn("快速开始",624,228,530,68,start_solo.bind(true),RED,24)
		var row=428 if game_id==0 else 312
		btn("新游戏",624,row,258,55,start_solo.bind(false),SKY,23)
		btn("继续存档",896,row,258,55,choose_save,JADE,23).disabled=net.save_list(game_id).is_empty()
		row=361 if game_id==0 else 395
		btn(tr2("人机难度  /  ","AI  /  ")+tr2(LEVELS,["Easy","Normal","Hard","Expert"])[cfg.skill],624,row,258,55,adjust.bind("skill"))
		if game_id>=10:chess_ui.settings_buttons(self,896,395,false)
		else:btn(tr2("扩展  /  " if game_id in Catalog.EXTENDED and solo_size>4 else "总人数  /  ","Seats  /  ")+str(solo_size),896,row,258,55,cycle_seats).disabled=Catalog.MAX[game_id]==Catalog.MIN[game_id]
	var split=page=="solo" and game_id==0
	btn("返回",896 if split else 624,530,258 if split else 530,57,back_out)

func cycle_seats():
	solo_size+=1
	if game_id==0:
		if solo_size>H.settings_capacity(holdem.settings):solo_size=1 if holdem.settings.style>=H.FLOP else 2
		go("solo")
		return
	if not Catalog.allowed(game_id,solo_size):solo_size+=1
	if solo_size>Catalog.MAX[game_id]:solo_size=Catalog.MIN[game_id]
	go("solo")
func enter_lobby():
	watch_only=false
	if game_id==0:options[2]=VALUES[2].find(15)
	nick=default_nick
	tiles_only=false
	room_page=0
	joining_tab=false
	options[3]=0
	page="lobby"
	address=""
	home()
func start_solo(quick_start):
	var count=clampi(4,Catalog.MIN[game_id],Catalog.MAX[game_id]) if quick_start else solo_size
	net.skill=cfg.skill
	var buy=VALUES[0][options[0]] if game_id==0 else 1000
	var bb=VALUES[1][options[1]] if game_id==0 else 10
	net.create(default_nick,"","SOLO",tr2("单机","Solo"),buy,bb,30,count,game_id,holdem.settings if game_id==0 else chess_ui.settings)
	for k in count-1:cmd("local" if game_id>=10 and chess_ui.settings.shared else "addbot")
	cmd("start")
func restore_deleted():
	if not net.undo_delete():
		notify(tr2("无法撤销：已过期或存在同名存档","Expired or file already exists"))
		return
	if page=="lobby":save()
	go(page)
	if page=="solo":choose_save()

func edit_save(item,index):
	var back=choose_save.bind(index)
	var edit=LineEdit.new()
	edit.max_length=12
	edit.text=item.label
	edit.placeholder_text=tr2("存档名称 · 最多 12 个字","Name · 12 characters")
	var apply=func(pin):
		if not net.edit_slot(game_id,item,edit.text,pin):
			notify(tr2("存档已变化或无法修改","Save changed or unavailable"))
		choose_save(0 if pin!=item.pin else index)
	dialog.present(self,tr2("管理存档","Manage save"),"",[[tr2("取消","Cancel"),back,PANE],[tr2("取消置顶","Unpin") if item.pin else tr2("置顶","Pin"),apply.bind(not item.pin),GOLD],[tr2("保存名称","Rename"),apply.bind(item.pin),JADE]],back)
	dialog.holder.add_child(edit)
	edit.position=Vector2(-313,-43)
	edit.size=Vector2(626,64)

func choose_save(index=0):
	var files=net.save_list(game_id)
	if files.is_empty():
		go("solo")
		return
	index=clampi(index,0,int((files.size()-1)/6)*6)
	var items=[]
	for i in range(index,mini(index+6,files.size())):
		var data=net.save_details(files[i])
		var text=tr2("存档不可读","Unreadable")
		if data:
			text=("★ " if files[i].pin else "")+(files[i].label if files[i].label else "#%d"%[i+1])+tr2(" · 第 %d 局 · %d 人"," · Rd %d · %d seats")%[data.hand,data.seats]+"\n"+data.date
		items.append([text,resume_solo.bind(files[i].path),JADE if i==0 else PANE,data.is_empty()])
	if files.size()>6:
		items.append([tr2("上一页","Previous"),choose_save.bind(index-6),SKY,index<=0])
		items.append([tr2("下一页","Next"),choose_save.bind(index+6),SKY,index+6>=files.size()])
	dialog.present_grid(self,tr2("选择存档","Choose save")+" · "+active_title(),tr2("置顶优先 · 再按时间排序 · 继续游戏只更新所选存档","Pinned first · Only the selected save will change"),items,2,dialog.dismiss)

	var buttons=dialog.holder.get_children()
	for j in mini(6,files.size()-index):
		var b=buttons[j+1]
		b.size.x=284
		b.add_theme_font_size_override("font_size",16)
		dialog.button(self,tr2("管理","Edit"),b.position.x+292,b.position.y,76,edit_save.bind(files[index+j],index),SKY,17)
		dialog.button(self,tr2("删除","Delete"),b.position.x+376,b.position.y,78,ask_delete.bind(files[index+j],index,items[j][0]),RED,17)
	if net.undo_left():dialog_undo=dialog.button(self,"",-176,117,352,restore_deleted,GOLD,17)

func ask_delete(item,index,details):
	var digest=FileAccess.get_sha256(item.path)
	var cancel=choose_save.bind(index)
	var id=game_id
	var remove=func():
		var ok=id==game_id and net.delete_slot(id,item,digest)
		choose_save(index)
		if not ok:notify(tr2("存档已变化或无法删除，请重新选择","Save changed or unavailable. Select again."))
	dialog.present(self,tr2("删除存档？","Delete save?"),active_title()+" · "+details+"\n"+tr2("仅删除这条存档 · 10 秒内可撤销","Only this save · Undo within 10s."),[[tr2("取消","Cancel"),cancel,PANE],[tr2("确认删除","Confirm delete"),remove,RED]],cancel)

func resume_solo(path=""):
	dialog.dismiss()
	if not net.resume_game(game_id,path):
		notify(tr2("无法读取存档","Save unavailable"))
		return
	var seat=net.g.seats[net.index(net.ticket)]
	var assigned=default_nick if default_nick else "小丑1号"
	if assigned!=seat.name:
		seat.name=assigned
		for other in net.g.seats:
			if other.key!=net.ticket and other.name.nocasecmp_to(assigned)==0:
				other.name=net.g.unique_name(other.name,other.key)
		net.publish(false)
func title_props():
	var t=Time.get_ticks_msec()*0.001 if cfg.motion and not cfg.eco else 0.0
	var bob=sin(t*1.65)*6
	# Small, separate silhouettes frame the three hero cards without covering controls.
	tile_art(31,251,295+bob,1.12,false,-0.27+0.025*sin(t))
	draw_set_transform(Vector2(171,400-bob),0.17,Vector2.ONE*1.42)
	chess_ui.draw_piece(self,Vector2.ZERO,1,true)
	draw_set_transform(Vector2(300,461+bob),-0.16,Vector2(2.16,1.76))
	chip(0,0,SKY)
	chip(0,-7,RED)
	draw_set_transform(Vector2(1034,285-bob),0.18+0.04*sin(t),Vector2.ONE*1.55)
	chess_ui.western_piece(self,Vector2.ZERO,5,true)
	draw_set_transform(Vector2.ZERO)
	dice.cube(self,Vector2(1104,410+bob),58,4,Vector3(-0.46,0.53,-0.29+0.05*sin(t)))
	dice.cube(self,Vector2(985,449-bob),47,5,Vector3(-0.4,-0.32,0.32))

func draw_menu():
	if page=="skins":
		SkinMenu.paint(self)
		return
	if page=="review":
		journal.paint(self)
		return
	if page in ["games","settings","regions"]:
		box(110,35,1060,655,NIGHT,14)
		box(115,34,1050,643,INK,12)
		var heading=tr2("设置","Settings")
		if page=="games":heading=tr2("联机游戏 · 选择玩法","Multiplayer · Choose a game") if online_menu else tr2("单机游戏 · 选择玩法","Solo · Choose a game")
		if page=="regions":heading=tr2("麻将 · 地方规则","Mahjong · Regional rules")
		mid(heading,0,101,1280,37,GOLD)
		if page=="settings":
			mid(tr2("单机与联机共用 · 最多 8 个字，留空自动编号","Solo & LAN · up to 8 characters, blank for auto"),147,584,555,17,DIM)
			mid(tr2("玩家昵称","Nickname"),140,635,115,21,GOLD)
			mid(tr2("省电模式锁定 30 FPS，关闭动态背景","Eco locks 30 FPS and disables motion"),702,584,431,16,DIM)
		return
	if page=="main":
		title_props()
		title_art()
		return
	var mode_page=page=="type"
	logo(tr2("选择模式","Choose a mode") if mode_page else game_name())
	box(580,90,618,540,NIGHT,14)
	box(586,87,606,532,INK,12)
	if mode_page:
		mid(tr2("开始游戏","Play"),580,188,618,36,GOLD)
		return
	mid(active_title(),580,163,618,36,GOLD)
	mid(Catalog.HELP[game_id][int(en)],586,204,606,18,DIM)
	if page=="solo":mid(tr2("单机自动存档 · 不保存退出可恢复进桌前的存档","Autosave · Discard on exit restores your previous save"),586,513,606,16,DIM)

func toggle_history():
	show_history=not show_history
	table_ui()
func card_hint_button(x,w):
	var b=btn("提示",x,630,w,65,hint_cards,JADE)
	# Tie the feedback to this turn's button. Rebuilding the table removes both.
	var reset=Timer.new()
	reset.one_shot=true
	b.add_child(reset)
	reset.timeout.connect(func():b.text=translate_ui("提示"))
	fields.card_hint=b
	fields.hint_reset=reset
func hint_cards():
	var suggestion=int(current.hint)
	if suggestion:
		masks=suggestion
	elif fields.has("card_hint"):
		fields.card_hint.text=tr2("要不起","Can't beat") if game_id!=6 else tr2("暂无提示","No hint")
		fields.hint_reset.start(1.4)
func play_cards():
	if not masks:hint_cards()
	else:cmd("play",masks)
func duel_list():
	choosing=not choosing
	table_ui()
func variant_ui(v,p):
	var mine=v.me==v.turn
	if game_id==9:
		if not mine:return
		if v.phase==4:
			btn(tr2("提示","Hint"),440,630,220,65,func():masks=int(v.advice[1]),JADE)
			btn(tr2("选三张同花色交换","Exchange 3 of one suit"),674,630,550,65,cmd_exchange,GOLD)
			return
		if v.phase==2:
			for k in 3:btn("缺"+"万筒条"[k],190+k*305,630,284,64,cmd.bind("lack",k),[RED,SKY,JADE][k])
		else:
			var list=v.options.duplicate()
			if v.phase==3:list.append("pass")
			for k in list.size():
				var op=list[k]
				var title_op={"hu":"胡","kong":"杠","pong":"碰","pass":"过"}.get(op,"")
				if op.begins_with("chi"):
					var low=int(v.tile)-int(op.right(1))
					title_op=tr2("吃 ","Chow ")+str(low%9+1)+"–"+str(low%9+3)
				btn(title_op,32+k*170,631,154,64,cmd.bind(op),RED if op=="hu" else SKY)
			if v.phase==1:
				btn("提示",703,630,190,65,tile_hint,JADE)
				btn("出牌",905,630,335,65,discard_tile,GOLD)
		return
	if game_id in [6,7]:
		extra_ui(v)
		return
	if game_id in [1,2,3,5]:
		btn("收起" if show_history else "回看",26,633,150,58,toggle_history)
		if not mine:return
		if v.phase==2:
			for i in 4:
				btn(tr2("不叫","Pass") if not i else str(i)+tr2(" 分"," pts"),235+i*251,630,238,65,cmd.bind("bid",i),SKY if i else PANE).disabled=i>0 and i<=v.bid
		else:
			btn("重选",198,633,151,58,func():masks=0)
			card_hint_button(595,180)
			btn("不出",789,630,180,65,cmd.bind("pass"),RED).disabled=v.combo.is_empty() or (game_id==5 and v.hint!=0)
			btn("出牌",984,630,267,65,play_cards,GOLD,25)
	elif mine and game_id==8:
		for i in 4:
			var b=btn(["要牌","停牌","加倍","分牌"][i],35+i*306,630,292,65,cmd.bind(["hit","stand","double","split"][i]),[SKY,RED,GOLD,JADE][i],24)
			if i>=2:b.disabled=p.cards.size()!=2 or p.chips<v.bb or (i==3 and (v.hands.size()>1 or int(p.cards[0])%13!=int(p.cards[1])%13))
	elif mine and game_id==4:
		if choosing:
			btn("返回",26,633,164,58,duel_list)
			var idx=0
			for i in v.seats.size():
				if i!=v.me and v.seats[i].active:
					btn(v.seats[i].name,212+129*(idx%8),630-72*int(idx/8),120,58,cmd.bind("duel",i),RED,16)
					idx+=1
			return
		var cost=int(v.target)*(2 if p.seen else 1)
		btn("弃牌",26,633,185,58,cmd.bind("fold"),RED)
		btn("看牌",224,633,180,58,cmd.bind("peek"),PANE).disabled=p.seen
		btn(tr2("跟注 ","Call ")+str(cost),418,633,243,58,cmd.bind("call"),SKY).disabled=cost>p.chips
		btn(tr2("加注 ","Raise ")+str(cost*2),674,633,273,58,cmd.bind("up"),JADE).disabled=cost*2>p.chips or v.target>=v.bb*8
		btn(tr2("比牌 ","Duel ")+str(cost*2),962,633,289,58,duel_list,GOLD).disabled=cost*2>p.chips

func accent(row,index=-1):
	accent_row=row if skins.strength and not covered else ""
	accent_index=index
	accent_at=skins.clock

func observe_accent(old,v):
	if not skins.strength or covered or v.phase==0 or old.get("phase",0) in [0,5] or old.game_id!=v.game_id or old.hand!=v.hand:
		accent_row=""
		return
	match int(v.game_id):
		1,2,3,5:
			if v.combo.is_empty():accent_row=""
			elif old.combo and v.lead!=old.lead:accent("beat")
		4:
			if v.pot>old.pot:accent("pot")
			elif v.seats[int(v.me)].cards and not old.seats[int(v.me)].cards:accent("peek")
		6:
			if not v.board and old.board and v.turn>=0:accent("trick_win",int(v.turn))
			elif v.trick.size()>1 and v.board!=old.board:accent("trick",v.trick.size()-1)
		8:
			for j in v.hands.size():
				if j>=old.hands.size() or v.hands[j]!=old.hands[j]:
					accent("hit",j)
		9:
			if v.details.size()>old.details.size():accent("hu",int(old.turn))
			else:
				for j in v.melds.size():
					if v.melds[j].size()>old.melds[j].size():accent("meld",j)

func accent_age(row,index=-1):
	if not skins.strength or covered or row!=accent_row or index!=accent_index:return 1.0
	return skins.clock-accent_at

func row_cards(cards,cx,cy,factor=1.0,span=650.0,age=1.0):
	var dx=minf(factor*96,span/maxi(1,cards.size()-1))
	var u=clampf(age/0.32,0,1)
	var swing=sin(u*TAU*1.5)*(1-u)
	var lift=sin(PI*u)*6*factor
	for j in cards.size():
		var offset=(j-(cards.size()-1)*0.5)*dx
		card(int(cards[j]),cx+offset+4*swing,cy-lift+offset*0.012*swing,factor,0.072*swing)
	if cards and age<0.58:
		var half=(cards.size()-1)*dx*0.5+42*factor
		skins.burst(self,Vector2(cx,cy-lift),age,Vector2(half,53*factor),skins.poker.foil,accent_row=="beat")

func draw_variant(v,me,secs):
	var p=v.seats[me]
	var n=v.seats.size()
	var w=minf(299,1200.0/n)
	var shed=game_id in [1,2,3,5,6]
	var end=v.phase==5
	for i in n:
		var s=v.seats[i]
		if n>8:
			var cols=ceili(n/2.0)
			var span=1230.0/cols
			var left=25+(i%cols)*span
			var y=87+int(i/cols)*49
			box(left,y,span-6,44,GOLD if i==v.turn or i in v.winners else JADE if i==me else INK)
			var ink=NIGHT if i==v.turn or i in v.winners else CREAM
			mid(s.name,left,y+17,span-6,15,ink)
			mid(offline(s) if not s.online else str(int(s.chips))+" · "+translate_ui(s.status),left,y+36,span-6,14,ink if s.online else Color("ff8470") if ink==CREAM else NIGHT)
			continue
		var x=640+(i-n*0.5)*w
		var col=GOLD if i==v.turn or i in v.winners else (RED if i%2==0 else SKY) if game_id==1 else PANE
		box(x+5,94,w-10,88,col,8)
		box(x+9,98,w-18,80,INK,6)
		var role=tr2("你 · ","You · ") if i==me else (tr2("人机 · ","CPU · ") if s.bot else "")
		if v.get("solo",-1)==i:role=tr2("地主 · ","Boss · ")
		felt.seat_text(self,role+s.name,x+w/2,128,w-20,18,GOLD if i==me else CREAM)
		var status=offline(s) if not s.online else (translate_ui("托管") if s.managed and not end else translate_ui(s.status))
		mid((str(int(s.count))+tr2(" 张"," left") if shed else str(int(s.chips)))+"  /  "+status,x+9,162,w-18,17,DIM if s.online else Color("ff8470"))
		if game_id==6:skins.burst(self,Vector2(x+w/2,138),accent_age("trick_win",i),Vector2(w*0.38,30),skins.poker.foil,true)
	box(12,615,1256,100,NIGHT,10)
	box(16,615,1248,94,INK,8)
	if not end and v.turn!=v.me:mid(tr2("等待其他玩家行动","Waiting for other players"),250,670,780,23,DIM)
	var action=v.result if end else action_label(v,int(v.turn))
	if not end and net.mode!="SOLO" and v.seats[int(v.turn)].online:action+="    ·    "+str(secs)+" s"
	mid(action,130,433,1020,24,GOLD)
	if game_id==9:
		draw_tiles(v,p)
		return
	if game_id==7 and end:
		for j in v.rows.size():
			var x=640+(j-(n-1)*0.5)*w
			for lane in 3:row_cards(v.rows[j][lane],x,[245,335,517][lane],0.65,w-100)
		return
	if shed or game_id==7:
		if game_id==1:
			var r="23456789TJQKA"
			label(tr2("红队 ","Red ")+r[int(v.levels[0])-2]+"     /     "+tr2("蓝队 ","Blue ")+r[int(v.levels[1])-2],45,224,20,CREAM)
			label(tr2("级牌  ","Level  ")+r[int(v.level)-2],45,258,23,GOLD)
		elif game_id in [2,3]:
			label(tr2("叫分","Bid") if v.phase==2 else "× "+str(int(v.mult)),52,234,24,GOLD)
			row_cards(v.kitty,1060,253,0.56,310)
		if game_id==7:
			if v.turn==me and not covered:
				var a=preload("res://combo.gd").pick(p.cards,front_mask)
				var b=preload("res://combo.gd").pick(p.cards,masks)
				var c=preload("res://combo.gd").pick(p.cards,8191^(front_mask|masks))
				mid(tr2("选中道 5 张 · 剩余 5 张为尾道","Select 5 for middle; 5 remain for back") if front_mask else tr2("先选头道 3 张，或使用自动摆牌","Select 3 for front or tap Suggest"),50,229,1180,23,GOLD)
				var age=accent_age("arrange")
				row_cards(a,188,315,0.85,224,minf(age,accent_age("front")))
				row_cards(b,550,315,0.85,326,age-0.06)
				row_cards(c,1030,315,0.85,340,age-0.12)
		elif game_id==6:
			var status=tr2("庄家请选择主花色","Choose trumps") if v.phase==2 else (tr2("选 %d 张扣底","Bury %d cards")%v.bury if v.phase==3 else tr2("主花色 ","Trump ")+["♠","♥","♣","♦"][int(v.trump)]+"  /  "+"23456789TJQKA"[int(v.level)-2])
			mid(status+tr2("    ·    闲家 ","    ·    Attack ")+str(int(v.points))+" / 80",0,226,1280,22,GOLD)
			for j in v.trick.size():
				mid(v.trick[j][0],40+j*w,264,w,17)
				row_cards(v.trick[j][1],40+(j+0.5)*w,330,0.72,w-75,accent_age("trick",j))
		elif not v.combo.is_empty():
			mid(v.seats[int(v.lead)].name+"   /   "+translate_ui(v.combo[0]),340,234,600,22,CREAM)
			var hop=13*sin(minf(1,anim*3)*PI) if cfg.motion and not cfg.eco else 0.0
			row_cards(v.board,640,320-hop,0.96,696,accent_age("beat"))
		elif not end:mid(tr2("请叫分","Bid now") if v.phase==2 else tr2("自由出牌","Free lead"),300,325,680,32,DIM)
		if v.tracker and game_id not in [6,7]:
			var counts=[]
			for k in 13:
				var used=0
				for c in v.played+p.cards:
					if c<52 and int(c)%13==k:used+=1
				var base=8 if game_id in [1,3] else 4
				if game_id==5 and n==3:base=[1,3][int(k==12)] if k in [0,12] else 4
				if game_id==5 and n==6:base=1 if k==0 else 3 if k==12 else 4
				if game_id==5 and n==5 and k==0:base=2
				if game_id==1 and n==8 and k==0:base=4
				counts.append("23456789TJQKA"[k]+":"+str(base-used))
			mid("   ".join(counts),35,464,1210,16,DIM)
		var step=spacing(p.cards.size())
		for j in p.cards.size():
			var picked=(masks|front_mask)&(1<<j)
			var x=640+(j-(p.cards.size()-1)*0.5)*step
			var progress=clampf((anim-j*0.016)*3,0.0,1.0) if fresh_deal else 1.0
			card(-1 if covered else int(p.cards[j]),lerpf(640,x,progress),lerpf(315,540-(23 if picked else 0),progress),0.96,0,picked!=0)
		if show_history:
			box(304,184,672,275,NIGHT)
			for j in mini(4,v.history.size()):
				label(v.history[j][0],330,226+j*65,17,GOLD)
				row_cards(v.history[j][1],716,222+j*65,0.45,433)
	elif game_id==4:
		mid(tr2("底池 ","Pot ")+str(int(v.pot))+"   /   "+tr2("轮次 ","Round ")+str(1+int(v.rounds/n)),160,230,960,22,GOLD)
		skins.burst(self,Vector2(640,222),accent_age("pot"),Vector2(118,17),skins.poker.foil)
		if end:
			for i in n:
				if i!=me:row_cards(v.seats[i].cards,640+(i-(n-1)*0.5)*w,316,0.4 if n>8 else 0.75,maxf(20,w-45))
		else:
			for i in n:
				if i!=me and v.seats[i].active:row_cards([-1,-1,-1],640+(i-(n-1)*0.5)*w,316,0.4 if n>8 else 0.66,minf(84,w-43))
		row_cards([-1,-1,-1] if covered or p.cards.is_empty() else p.cards,640,535,1,650,accent_age("peek"))
	else:
		mid(tr2("庄家","Dealer"),230,227,820,22,GOLD)
		row_cards(v.board,640,312,1.0)
		for j in v.hands.size():
			var a=v.hands[j]
			var x=640 if v.hands.size()==1 else 326+628*j
			if covered:continue
			row_cards(a,x,532,0.91,432,accent_age("hit",j) if Casino.total21(a)<=21 else 1.0)
			label(str(Casino.total21(a)),x-275,544,27,GOLD if v.slot==j else CREAM)

const TRANSLATIONS={
	"开始游戏": "Play",
	"设置": "Settings",
	"退出": "Exit",
	"单机游戏": "Solo",
	"联机游戏": "Multiplayer",
	"返回": "Back",
	"快速开始": "Quick play",
	"新游戏": "New game",
	"继续存档": "Continue",
	"局域网  /  热点": "LAN / Hotspot",
	"创建牌桌": "Host",
	"加入牌桌": "Join",
	"创建并入座": "Create room",
	"取消连接": "Cancel",
	"自动编号": "Auto",
	"可留空": "Optional",
	"粘贴": "Paste",
	"重新搜索": "Rescan",
	"重连上局": "Reconnect",
	"房间名称": "Room name",
	"记录": "Log",
	"静音": "Mute",
	"开声": "Sound",
	"收起记录": "Close log",
	"添加人机": "Add bot",
	"移除人机": "Drop bot",
	"下一手": "Next deal",
	"开始发牌": "Deal",
	"清理离线": "Remove offline",
	"准备": "Ready",
	"取消准备": "Unready",
	"向左换座": "Left",
	"向右换座": "Right",
	"地址码": "QR code",
	"下一项": "Next",
	"弃牌": "Fold",
	"过牌": "Check",
	"加注到": "Raise to",
	"返回牌桌": "Back",
	"解散房间": "Close room",
	"离开牌桌": "Leave",
	"托管": "Auto",
	"取消托管": "Manual",
	"切换玩法": "Game",
	"保存并退出": "Save & exit",
	"显示手牌": "Reveal",
	"回看": "History",
	"收起": "Close",
	"重选": "Clear",
	"提示": "Hint",
	"不出": "Pass",
	"出牌": "Play",
	"要牌": "Hit",
	"停牌": "Stand",
	"加倍": "Double",
	"分牌": "Split",
	"看牌": "Peek",
	"座位已满": "Full",
	"等待": "Waiting",
	"等待行动": "Waiting",
	"旁观": "Watching",
	"跟注": "Call",
	"下注": "Bet",
	"加注": "Raise",
	"全下": "All in",
	"下手入局": "Next hand",
	"淘汰": "Out",
	"重新报名": "Re-enter",
	"等待增购": "Add-on",
	"等待补码": "Rebuy",
	"已补码": "Rebought",
	"已放弃": "Declined",
	"单张": "Single",
	"对子": "Pair",
	"三张": "Triple",
	"炸弹": "Bomb",
	"同花顺": "Straight flush",
	"顺子": "Straight",
	"闷牌": "Blind",
	"已看": "Seen",
	"不要": "Pass",
	"玩家昵称": "Nickname",
	"房间口令": "Password",
	"房主地址": "Host IP",
	"牌桌名称": "Room name",
	"初始筹码": "Chips",
	"小盲 / 大盲": "Blinds",
	"行动限时": "Time",
	"人数上限": "Seats",
	"暂未发现房间": "No rooms found",
	"正在寻找附近牌桌…": "Looking for rooms…",
	"正在连接牌桌…": "Connecting…",
	"点击上面的数值可切换设置": "Tap any value to change it",
	"同一 Wi-Fi 或热点  ·  无需联网": "Use the same Wi-Fi or hotspot",
	"等待好友入座": "Waiting for players",
	"好友牌桌": "Private table",
	"轮到你": "Your turn",
	"牌局记录": "Hand log",
	"等待其他玩家行动": "Waiting for other players",
	"正在旁观本手": "Observing",
	"单人可添加人机开局，好友准备后参与发牌": "Add bots or wait for friends to get ready"
}
func translate_ui(s):
	if not en:return s
	for prefix in ["标准","快速","极速","跟注 ","全下 "]:
		if s.begins_with(prefix):return s.replace(prefix,{"标准":"Std","快速":"Fast","极速":"Max","跟注 ":"Call ","全下 ":"All in "}[prefix])
	return TRANSLATIONS.get(s,s)
var front_mask=0
func pick_front():
	if preload("res://combo.gd").pick(current.seats[int(current.me)].cards,masks).size()!=3:
		notify(tr2("请选择三张作为头道","Select three for the front"))
		return
	front_mask=masks
	masks=0
	accent("front")
	table_ui()
func arrange_hint():
	front_mask=int(current.proposal)&8191
	masks=int(current.proposal)>>13
	accent("arrange")
	table_ui()
func arrange_reset():
	masks=0
	front_mask=0
	table_ui()
func confirm_rows():
	var bits=front_mask|(masks<<13)
	var rows=preload("res://thirteen.gd").split_rows(current.seats[int(current.me)].cards,bits)
	if rows.is_empty() or preload("res://thirteen.gd").evaluate(rows).is_empty():
		notify(tr2("倒水或张数不对 · 尾道 ≥ 中道 ≥ 头道","Invalid layout · Back ≥ Middle ≥ Front"))
		return
	cmd("arrange",bits)
func extra_ui(v):
	if game_id==7:
		if v.turn==v.me:
			btn("重选",28,634,183,59,arrange_reset)
			btn(tr2("自动摆牌","Suggest"),228,634,234,59,arrange_hint,SKY)
			btn(tr2("确定头道","Set front") if not front_mask else tr2("确认摆牌","Submit"),902,632,340,63,pick_front if not front_mask else confirm_rows,GOLD,23)
		return
	btn("收起" if show_history else "回看",26,633,150,58,toggle_history)
	if v.turn!=v.me:return
	if v.phase==2:
		for i in 4:btn(tr2(["黑桃","红桃","梅花","方片"],["Spades","Hearts","Clubs","Diamonds"])[i],235+251*i,630,235,61,cmd.bind("trump",i),RED if i%2 else SKY)
	else:
		btn("重选",192,633,166,58,func():masks=0)
		card_hint_button(700,216)
		btn(tr2("扣底","Bury") if v.phase==3 else "出牌",932,630,310,65,play_cards,GOLD,23)
func cmd_exchange():
	cmd("exchange",masks)
func tile_hint():
	var a=current.advice
	if a[0]=="discard":selected=current.seats[int(current.me)].cards.find(a[1])
	else:notify("建议："+("胡" if a[0]=="hu" else "杠"))
func discard_tile():
	if selected<0:notify(tr2("请先选择一张牌","Select a tile first"))
	else:cmd("discard",int(current.seats[int(current.me)].cards[selected]))
func tile_art(c,x,y,k,lit=false,angle=0.0):
	var skin=skins.mahjong
	draw_set_transform(Vector2(x,y),angle,Vector2.ONE*k)
	box(-33,-40,72,103,Color("0e222877"),6)
	if lit:box(-39,-53,78,115,GOLD,7)
	box(-36,-49,72,107,skin.tile_base.darkened(0.28),6)
	box(-36,-49,72,104,skin.tile_base,6)
	box(-35,-49,70,99,skin.rim,6)
	box(-34,-49,68,95,skin.paper,6)
	draw_rect(Rect2(-27,-49,54,3),skin.paper.lightened(0.32))
	draw_rect(Rect2(-26,51,52,2),skin.tile_base.lightened(0.25))
	if k>=0.85:skins.sheen(self,30,43,skin.foil,c+roundi(x/20.0),lit or k>1.0)
	if c>=27:
		var color=skin.suits[1 if c==31 else 2 if c==32 else 0]
		mid("东南西北中发白"[int(c)-27],-33,14,66,40,color)
		for side in [-1,1]:
			draw_rect(Rect2(-13,side*31-2,26,3),color)
			draw_rect(Rect2(-3,side*31-3,6,6),color)
	else:
		var col=skin.suits[[1,3,2][int(c/9)]]
		mid(str(int(c)%9+1),-33,-4,66,42,col)
		mid("万筒条"[int(c/9)],-33,34,66,33,col)
	if k>=0.85 or lit:skins.shimmer(self,Vector2(29,-43),skin.foil,c+roundi(x/20.0),lit or k>1.0)
	draw_set_transform(Vector2.ZERO)
func draw_tiles(v,p):
	for j in 4:
		var s=""
		if int(v.region) in [Catalog.MJ.MCR,Catalog.MJ.NANJING]:s=tr2("花 ","F ")+str(v.flowers[j].size())+"  "
		if v.missing[j]>=0:s="缺"+"万筒条"[int(v.missing[j])]+"  "
		for a in v.melds[j]:s+=preload("res://mahjong.gd").tile_name(a[0])+("杠" if a[1]==4 else "碰" if a[1]==3 else "起吃")+" "
		mid(s,47+j*299,211,287,16,CREAM)
		var hu=accent_age("hu",j)
		skins.burst(self,Vector2(190+j*299,203),minf(hu,accent_age("meld",j)),Vector2(93,13),skins.mahjong.foil,hu<0.58)
	mid(tr2("余 %d 张","Wall %d")%v.wall,25,292,150,21,GOLD)
	var rule=int(v.region)
	if rule==Catalog.MJ.NANJING or rule==Catalog.MJ.MCR:
		var count=v.flowers[int(v.me)].size()
		mid(tr2("我的花 %d","Flowers %d")%count,20,333,160,19,CREAM)
		if rule==Catalog.MJ.NANJING:mid(tr2("开门小胡 ≥ 4","Open: 4+"),20,364,160,16,DIM)
	if rule in [Catalog.MJ.RED,Catalog.MJ.HANGZHOU]:
		mid(tr2("红中百搭","Red wild") if rule==Catalog.MJ.RED else tr2("白板财神","White wild"),20,337,160,20,CREAM)
		mid(tr2("只可自摸","Draw only"),20,367,160,17,DIM)
	var recent=v.river.slice(maxi(0,v.river.size()-36))
	if recent.is_empty():dice.paint(self)
	for j in recent.size():tile_art(recent[j],212+49*(j%18),274+int(j/18)*77,0.65,j==recent.size()-1)
	if covered:return
	for k in p.cards.size():
		var lit=selected==k or (v.phase==4 and (masks&(1<<k))!=0)
		tile_art(p.cards[k],640+(k-(p.cards.size()-1)*0.5)*80,533-(18 if lit else 0),1.0,lit)



