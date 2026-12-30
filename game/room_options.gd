extends RefCounted
const Rules=preload("res://room_rules.gd")
const H=preload("res://holdem.gd")
const Catalog=preload("res://catalog.gd")
var draft={}
var seats=0
var picking=false

func close(t):
	draft={}
	picking=false
	t.dialog.dismiss()

func choose(t):
	picking=true
	seats=t.current.seats.size()
	var items=[]
	for id in Catalog.OPEN:
		if not Rules.fits(id,seats):continue
		items.append([t.title_of(id),edit.bind(t,id),t.JADE if id==t.game_id else t.PANE])
	var hint=t.tr2("当前 %d 个座位（含人机和离线） · 只显示可玩的模式","%d seats including bots and offline players · Compatible games only")%seats
	t.dialog.present_grid(t,t.tr2("切换玩法","Switch game"),hint,items,3,close.bind(t))

func edit(t,id):
	var switching=picking
	picking=false
	seats=t.current.seats.size()
	draft=Rules.read(t.net,id) if t.net.host else t.current.room_rules.duplicate()
	if id==0 and seats==1 and draft.style<H.FLOP and t.net.host and switching:
		draft.style=H.FLOP
		draft.freezeout=false
		draft.cap=mini(draft.cap,H.capacity(draft.style))
	for k in draft:
		if draft[k] is float:draft[k]=int(draft[k])
	show(t)

func cycle(t,key,choices):
	draft[key]=choices[(choices.find(draft[key])+1)%choices.size()]
	if draft.id==0:
		if key=="freezeout" and draft.freezeout and draft.style>=H.FLOP:draft.style=0
		if draft.freezeout or draft.style>=7:draft.protect=0
		var caps=Rules.caps(draft,seats)
		if caps.is_empty():
			draft.protect=0
			caps=Rules.caps(draft,seats)
		if draft.cap not in caps:draft.cap=caps[0]
	show(t)

func choose_region(t):
	var items=[]
	for i in Catalog.MJ.ORDER:
		items.append([t.tr2(Catalog.REGIONS,Catalog.REGIONS_EN)[i],set_region.bind(t,i),t.JADE if i==draft.region else t.PANE])
	t.dialog.present_grid(t,t.tr2("麻将 · 地方规则","Mahjong · Variant"),t.tr2("选择后返回参数页，应用后全桌同步","Select a variant, then apply to the room"),items,3,show.bind(t))

func set_region(t,i):
	draft.region=i
	show(t)

func show(t):
	var d=draft
	if d.id==0 and t.net.host:
		var choices=Rules.caps(d,seats)
		if choices.is_empty():
			d.protect=0
			t.notify(t.tr2("当前人数超过发两次的上限","Too many seats for two runs"))
		elif d.cap not in choices:d.cap=choices[0]
	var id=d.id
	var items=[]
	var row=func(key,label,value,choices):
		var locked=not t.net.host or choices.size()<2
		items.append([label+"  /  "+value,cycle.bind(t,key,choices),t.PANE if locked else t.SKY,locked])
	if id>=10:
		row.call("clock",t.tr2("棋钟","Clock"),t.tr2(["不限时","5 分钟","10 分钟","10 分 + 5 秒"],["Untimed","5 min","10 min","10 + 5"])[d.clock],range(4))
		row.call("side",t.tr2("首座执色","Seat 1"),t.tr2(["先手","后手","随机"],["First","Second","Random"])[d.side],range(3))
		row.call("undo",t.tr2("悔棋","Undo"),t.tr2("开","On") if d.undo else t.tr2("关","Off"),[false,true])
	else:
		row.call("buy",t.tr2("初始筹码","Chips"),str(d.buy),Rules.BUY)
		row.call("timer",t.tr2("行动限时","Time"),str(d.timer)+t.tr2(" 秒"," s"),Rules.TIME)
		row.call("cap",t.tr2("人数上限","Seat limit"),str(d.cap),Rules.caps(d,seats))
		if id in [0,4,8]:
			row.call("bb",t.holdem.stake_label(t,d.style) if id==0 else t.tr2("底注","Stake"),t.holdem.stake_value(d.style,d.bb) if id==0 else str(d.bb),Rules.STAKES)
		if id==9:
			var locked=not t.net.host or seats!=4
			items.append([t.tr2("地方规则","Variant")+"  /  "+t.tr2(Catalog.REGIONS,Catalog.REGIONS_EN)[d.region],choose_region.bind(t),t.PANE if locked else t.SKY,locked])
		if id==0:
			row.call("freezeout",t.tr2("桌型","Table"),t.holdem.title(t,d.freezeout),[false,true] if seats>=2 else [])
			row.call("style",t.tr2("桌规","Variant"),t.tr2(H.CN,H.EN)[d.style],Rules.styles(seats,d.freezeout) if seats>=2 or d.style>=H.FLOP else [])
			if d.freezeout:
				row.call("event_limit",t.tr2("补码次数","Rebuys"),str(d.event_limit),range(7))
				row.call("minutes",t.tr2("升盲","Levels"),str(d.minutes)+t.tr2(" 分钟"," min"),Rules.LEVELS)
			else:
				row.call("limit",t.tr2("重买次数","Rebuys"),str(d.limit) if d.limit>=0 else t.tr2("不限","Unlimited"),Rules.REBUYS)
			if t.net.host:items.append([t.tr2("高级规则 / 预设","Rules / presets"),H.Structure.show.bind(t,d,show.bind(t)),t.GOLD])
			else:
				for k in H.Structure.VALUES:
					if d.freezeout==(k in ["protect","fee"]):continue
					var j=H.Structure.VALUES.keys().find(k)
					items.append([t.tr2(H.Structure.CN,H.Structure.EN)[j]+" · "+H.Structure.describe(t,k,d[k]),func():pass,t.PANE,true])
	var hint=t.tr2("仅房主可修改 · 请确认规则后准备","Host only · Review before getting ready")
	if t.net.host:
		hint=t.tr2("轻点修改 · 更换玩法、桌型、桌规或初始筹码会重置积分 · 全桌重新准备","Tap to change. Game, table, variant or buy-in changes reset scores. Guests must ready up.")
	t.dialog.present_grid(t,t.title_of(id)+"  ·  "+t.tr2("玩法参数","Settings"),hint,items,(3 if t.net.host else 5) if items.size()>8 else 2,close.bind(t),apply.bind(t) if t.net.host else Callable())

func apply(t):
	var d=draft
	close(t)
	t.net.apply_rules(d)
