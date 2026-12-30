extends RefCounted
# Personal history is a whitelist of visible client fields, never a room save.
var path="user://hands-v1.dat"
var records=[]
var frames=[]
var hand_key=""
var loaded=false
var starred=false
var page=0
var pending=[]
var current=""
var disabled=false
var detail_page=0
var day=""
var style=-1
var event=-1
var shown=0

func load_local():
	if loaded:return
	loaded=true
	if not FileAccess.file_exists(path):return
	var f=FileAccess.open(path,FileAccess.READ)
	if not f:
		disabled=true
		return
	var data=f.get_var(false)
	if data is Array:records=data
	else:disabled=true

func write():
	if disabled:return false
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return false
	f.store_var(records)
	f.flush()
	var ok=f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(path+".tmp",path)==OK

func commit(t,keep):
	if keep and pending:
		load_local()
		for h in pending:
			if records.any(func(r):return r.id==h.id):continue
			records.push_front(h)
		while records.size()>400:
			var i=records.size()-1
			while i>=0 and records[i].star:i-=1
			if i<0:break
			records.remove_at(i)
		if not write():t.notify(t.tr2("战绩保存失败","History write failed"))
	pending=[]
	frames=[]
	hand_key=""
	# LAN commits immediately and can still receive a voluntary reveal.
	# Solo commits end the session; a discarded hand may be played again.
	if t.net.mode=="SOLO":
		current=""
		shown=0

func observe(t,v):
	if v.game_id!=0 or not v.phase or v.get("observer",false):return
	if DisplayServer.get_name()=="headless" and path=="user://hands-v1.dat":return
	var me=v.seats[int(v.me)]
	if not me.has("opening"):return
	var key="%s:%d"%[v.session,v.hand]
	# Opening a completed save isn't another finish. Remember this snapshot
	# even if a nickname refresh or a reveal republishes the room.
	if v.phase==5 and t.net.mode=="SOLO" and t.current.is_empty():
		current=key
		shown=int(v.get("shown",0))
		return
	if key==current and v.phase==5:
		# A voluntary reveal adds a new public frame, never edits earlier frames.
		if int(v.shown)==shown:return
		shown=int(v.shown)
		for r in pending+records:
			if r.id!=key:continue
			var step=r.frames.back().duplicate(true)
			for i in mini(step.seats.size(),v.seats.size()):
				if step.seats[i].name==v.seats[i].name and v.seats[i].active:
					step.seats[i].cards=v.seats[i].cards.duplicate()
			step.cn="主动亮牌"
			step.en="Voluntary reveal"
			r.frames.append(step)
			if t.net.mode=="LAN" and not write():t.notify(t.tr2("战绩保存失败","History write failed"))
			break
		return
	if key!=hand_key:
		hand_key=key
		frames=[]
	var f={"board":v.board.duplicate(),"board_b":v.board_b.duplicate(),"mine":me.cards.duplicate(),"pot":int(v.pot),
		"turn":int(v.turn),"phase":v.phase,"seats":[],"cn":v.log.back() if v.log else "","en":v.log_en.back() if v.log_en else ""}
	for p in v.seats:
		f.seats.append({"name":p.name,"stack":int(p.chips),"bet":int(p.bet),"active":p.active,"cards":p.cards.duplicate()})
	if frames.is_empty() or frames.back()!=f:frames.append(f)
	if v.phase!=5 or not me.has("delta") or current==key:return
	current=key
	shown=int(v.get("shown",0))
	var showdown=me.active and v.seats.filter(func(p):return p.active).size()>1
	pending.append({"id":key,"session":v.session,"date":Time.get_datetime_string_from_system(false,true),"event":v.freezeout,"style":int(v.style),"hand":int(v.hand),"star":false,"delta":int(me.delta),"frames":frames,"show":showdown,"won":showdown and int(v.me) in v.winners,"flags":me.get("flags",{}).duplicate()})
	if t.net.mode=="LAN":commit(t,true)

static func stats(rows):
	var n=rows.size()
	var net=0
	var hi=rows[0].delta if n else 0
	var lo=hi
	var points=[0]
	var counts={"vpip":0,"pfr":0,"three":0,"chance":0,"show":0,"won":0}
	for j in range(n-1,-1,-1):
		var r=rows[j]
		net+=r.delta
		points.append(net)
		hi=maxi(hi,r.delta)
		lo=mini(lo,r.delta)
		for k in counts:counts[k]+=int(r.get(k,r.flags.get(k,false)))
	return {"n":n,"net":net,"hi":hi,"lo":lo,"points":points,"vpip":100.0*counts.vpip/maxi(n,1),"pfr":100.0*counts.pfr/maxi(n,1),"three":100.0*counts.three/maxi(1,counts.chance),"won":100.0*counts.won/maxi(1,counts.show)}

func filtered(id=""):
	return records.filter(func(r):
		return (not id or id==r.session) and (not starred or r.star) and (not day or day==r.date.left(10)) and (style<0 or r.style==style) and (event<0 or int(r.event)==event))

func filter_menu(t):
	var labels=t.tr2(["全部桌型","现金桌","锦标赛"],["All tables","Cash","Tournament"])
	var names=t.tr2(t.H.CN,t.H.EN)
	var rows=[
		[day if day else t.tr2("全部日期","All dates"),dates.bind(t,0),t.SKY],
		[labels[event+1],set_filter.bind(t,"event",(event+2)%3-1),t.JADE],
		[names[style] if style>=0 else t.tr2("全部变体","All variants"),set_filter.bind(t,"style",(style+2)%(names.size()+1)-1),t.JADE],
		[t.tr2("重置筛选","Reset filters"),set_filter.bind(t,"",0),t.PANE],
		[t.tr2("清空战绩和统计","Clear history & stats"),confirm_remove.bind(t,records.duplicate(),open.bind(t),true),t.RED,not records.size()]]
	t.dialog.present_grid(t,t.tr2("筛选与管理","Filters & management"),t.tr2("点击切换 · 匹配 %d 手","Tap to cycle · %d matches")%filtered().size(),rows,2,open.bind(t))

func dates(t,start):
	var days=[""]
	for r in records:
		if not r.date.left(10) in days:days.append(r.date.left(10))
	var rows=[]
	for d in days.slice(start,start+9):
		rows.append([d if d else t.tr2("全部日期","All dates"),set_filter.bind(t,"day",d),t.JADE if day==d else t.PANE])
	if start:rows.append([t.tr2("上一页","Previous"),dates.bind(t,start-9),t.SKY])
	if start+9<days.size():rows.append([t.tr2("下一页","Next"),dates.bind(t,start+9),t.SKY])
	t.dialog.present_grid(t,t.tr2("选择日期","Select date"),"",rows,3,filter_menu.bind(t))

func set_filter(t,k,value):
	if k:set(k,value)
	else:
		day=""
		style=-1
		event=-1
		starred=false
	filter_menu(t)

func confirm_remove(t,rows,back,all=false):
	var ids={}
	for r in rows:ids[r.id]=true
	var remove=func():
		var previous=records
		records=records.filter(func(r):return not ids.has(r.id))
		if not write():
			records=previous
			t.notify(t.tr2("删除失败，已保留战绩","Delete failed; history preserved"))
		open(t,page)
	t.dialog.present(t,t.tr2("清空全部战绩与统计？","Clear all history & stats?") if all else t.tr2("删除所选战绩？","Delete history?"),t.tr2("永久删除 %d 手，含其中的收藏，统计将重新计算。","Permanently delete %d hands including favorites and recalculate stats.")%ids.size(),[[t.tr2("取消","Cancel"),back,t.PANE],[t.tr2("确认删除","Delete"),remove,t.RED]],back)

func open(t,offset=0):
	load_local()
	var sessions=[]
	for r in filtered():
		if r.session not in sessions:sessions.append(r.session)
	page=clampi(offset,0,maxi(0,sessions.size()-1)/6*6)
	var items=[]
	for id in sessions.slice(page,page+6):
		var rows=filtered(id)
		var d=stats(rows)
		items.append([rows[0].date+" · "+t.holdem.title(t,rows[0].event)+"\n"+t.tr2("%d 手 · 净额 %+d","%d hands · Net %+d")%[d.n,d.net],summary.bind(t,id,0),t.JADE if d.net>=0 else t.PANE])
	items.append([t.tr2("上一页","Previous"),open.bind(t,page-6),t.PANE,page==0])
	items.append([t.tr2("下一页","Next"),open.bind(t,page+6),t.PANE,page+6>=sessions.size()])
	t.dialog.present_grid(t,t.tr2("德州战绩","Poker history")+" · %d"%filtered().size(),t.tr2("仅本机 · 按场次查看已保存的对局 · 最近 400 手，收藏优先保留","Local saved sessions · Last 400 hands, favorites retained first"),items,2,t.dialog.dismiss)
	t.dialog.button(t,t.tr2("全部","All") if starred else t.tr2("仅收藏","Favorites"),-457,-239,160,toggle.bind(t),t.SKY,17)

	t.dialog.button(t,t.tr2("筛选与管理","Filters"),212,-239,176,filter_menu.bind(t),t.GOLD if day or style>=0 or event>=0 else t.SKY,17)

func toggle(t):
	starred=not starred
	open(t)

func summary(t,id,offset):
	var rows=filtered(id)
	if not rows:
		open(t,page)
		return
	var d=stats(rows)
	var available=rows
	detail_page=clampi(offset,0,maxi(0,int((available.size()-1)/3)*3))
	var head=t.tr2("%d 手 · 净额 %+d · 最高 %+d · 最低 %+d","%d hands · Net %+d · High %+d · Low %+d")%[d.n,d.net,d.hi,d.lo]
	var body="VPIP %.1f%%    PFR %.1f%%    3-Bet %.1f%%    "%[d.vpip,d.pfr,d.three]+t.tr2("摊牌胜率 %.1f%%","Showdown wins %.1f%%")%d.won
	t.dialog.present_grid(t,head,body,[],2,open.bind(t,page))
	t.dialog.curve=d.points
	t.dialog.button(t,t.tr2("删整场","Delete session"),-460,-239,151,confirm_remove.bind(t,records.filter(func(r):return r.session==id),summary.bind(t,id,offset)),t.RED,16)
	for i in mini(available.size()-detail_page,3):
		var r=available[detail_page+i]
		t.dialog.button(t,("★ " if r.star else "")+"#%d · %+d"%[r.hand,r.delta],-454+i*307,12,294,replay.bind(t,r,0),t.JADE if r.delta>=0 else t.PANE,19)
	t.dialog.button(t,t.tr2("上一页","Previous"),-454,88,230,summary.bind(t,id,detail_page-3),t.PANE,18).disabled=detail_page<=0
	t.dialog.button(t,t.tr2("下一页","Next"),224,88,230,summary.bind(t,id,detail_page+3),t.PANE,18).disabled=detail_page+3>=available.size()
	t.dialog.button(t,t.tr2("生成战绩图片","Export image"),-200,88,400,share.bind(t,d,head,body),t.SKY,19)

func favorite(t,r,j):
	r.star=not r.star
	if not write():
		r.star=not r.star
		t.notify(t.tr2("收藏失败","Save failed"))
	replay(t,r,j)

func replay(t,r,j,seat_page=0):
	var f=r.frames[j]
	var title=t.tr2("第 %d 手 · 步骤 %d / %d","Hand %d · Step %d / %d")%[r.hand,j+1,r.frames.size()]
	t.dialog.present_grid(t,title,(f.en if t.en else f.cn)+t.tr2("   ·   底池 %d","   ·   Pot %d")%f.pot,[],2,summary.bind(t,r.session,detail_page))
	t.dialog.four_color=t.four_color
	t.dialog.replay=f
	t.dialog.button(t,t.tr2("删除此手","Delete hand"),-460,-239,157,confirm_remove.bind(t,[r],replay.bind(t,r,j)),t.RED,16)
	t.dialog.seat_start=seat_page*6
	t.dialog.button(t,t.tr2("上一步","Prev"),-454,103,213,replay.bind(t,r,j-1,seat_page),t.SKY,18).disabled=j==0
	t.dialog.button(t,t.tr2("下一步","Next"),-225,103,213,replay.bind(t,r,j+1,seat_page),t.SKY,18).disabled=j+1==r.frames.size()
	t.dialog.button(t,t.tr2("取消收藏","Unstar") if r.star else t.tr2("收藏","Favorite"),5,103,213,favorite.bind(t,r,j),t.GOLD,18)
	t.dialog.button(t,t.tr2("切换座位","More seats"),234,103,213,replay.bind(t,r,j,(seat_page+1)%ceili(f.seats.size()/6.0)),t.PANE,18).disabled=f.seats.size()<=6

func share(t,d,head,body):
	# Standalone vector image with aggregate stats only; no names or hole cards.
	var stamp=Time.get_datetime_string_from_system().replace(":","-")
	var dest=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("SuperJoker-"+stamp+".svg")
	var f=FileAccess.open(dest,FileAccess.WRITE)
	if not f:
		dest="user://SuperJoker-"+stamp+".svg"
		f=FileAccess.open(dest,FileAccess.WRITE)
	if not f:
		t.notify(t.tr2("图片保存失败","Export failed"))
		return
	var pathdata=[]
	for pt in curve_points(d.points,880,200):pathdata.append("%d,%d"%[pt.x+60,pt.y+240])
	f.store_string('<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="500"><rect width="100%" height="100%" rx="24" fill="#19282b"/><g fill="#fff8e9" font-family="sans-serif" font-size="26"><text x="60" y="66" fill="#ffb934">SUPER JOKER  /  '+stamp+'</text><text x="60" y="127">'+head.xml_escape()+'</text><text x="60" y="180">'+body.xml_escape()+'</text></g><polyline fill="none" stroke="#72e8a4" stroke-width="4" points="'+" ".join(pathdata)+'"/></svg>')
	f.close()
	t.notify(t.tr2("已保存到 ","Saved to ")+ProjectSettings.globalize_path(dest))

static func curve_points(points,w,h):
	var out=PackedVector2Array()
	var lo=points.min()
	var span=maxi(1,points.max()-lo)
	for i in points.size():out.append(Vector2(w*float(i)/maxi(1,points.size()-1),h*(1.0-(points[i]-lo)/float(span))))
	return out
