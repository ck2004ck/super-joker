extends RefCounted
const H=preload("res://holdem.gd")
var settings={"event_limit":0,"freezeout":true,"minutes":5,"limit":-1,"style":0}
var watching=false
var deal_at=0
var standings=false

var source_seat=-1
var moved_at=0

func follow(previous,v):
	if v.turn<0 or v.phase in [0,5]:return
	if previous.get("hand",-1)==v.hand and previous.get("turn",-1)==v.turn and previous.get("phase")==v.phase:return
	source_seat=int(previous.get("turn",-1)) if previous.get("hand",-1)==v.hand else -1
	moved_at=Time.get_ticks_msec()

func turn_cue(t,v):
	var seat=int(v.turn)
	if seat<0 or seat>=t.chairs.size():return
	var origin=Vector2(640,236)
	var mine=Vector2(461 if t.chairs.size()>9 else 408,533)
	if source_seat>=0 and source_seat<t.chairs.size() and source_seat!=seat:
		origin=mine if source_seat==v.me else t.chairs[source_seat]
	var dest=mine if seat==v.me else t.chairs[seat]
	var compact=t.chairs.size()>9 and seat!=v.me
	var end=dest+Vector2(0,-45 if compact else -48)
	var elapsed=(Time.get_ticks_msec()-moved_at)/1000.0
	var moving=t.cfg.motion and not t.cfg.eco
	var f=clampf(elapsed/0.46,0,1) if moving else 1.0
	if f<1:
		var from=origin+Vector2(0,-42)
		for j in range(8,-1,-1):
			var u=f-j*0.042
			if u<0:continue
			var point=from.lerp(end,u)+Vector2(0,-minf(55,minf(from.y,end.y)-94)*sin(PI*u))
			if j:t.spark(point,4 if j<4 else 2,t.GOLD if j%2 else t.CREAM)
			else:t.card(-1,point.x,point.y,0.28,sin(u*TAU)*0.25,true)
	var y=end.y-8-(3*sin(elapsed*7) if moving else 0)
	t.pixels(["1111111","0111110","0011100","0001000"],end.x-14,y-5,4,t.NIGHT)
	t.pixels(["11111","01110","00100"],end.x-10,y-5,4,t.GOLD)

static func preset(v,bet,divisor):
	var after_call=int(v.pot)+int(v.target)-int(bet)
	var total=int(v.target)+roundi(float(after_call)/divisor)
	return clampi(total,mini(v.min,v.ceiling),int(v.ceiling))

func title(t,event):
	return t.tr2("锦标赛","Tournament") if event else t.tr2("现金桌","Cash table")

func rules(t,v):
	var id=int(v.style)
	var text=title(t,v.freezeout)+" · "+t.tr2(H.CN,H.EN)[id]+" · "+t.tr2("虚拟筹码","Play chips")+"\n"
	if v.freezeout:
		text+=t.tr2("每 %d 分钟升盲，下手生效。锁定名单，断线照缴盲注。无补码时输光淘汰，同手按开手筹码排名，等额并列。","%d minute levels, effective next hand. No seat changes. Disconnected stacks post blinds. Simultaneous busts rank by starting stack, ties share rank.")%[v.level_ms/60000]
		if v.event_limit:
			text+="\n"+t.tr2("前三级开局的手牌输光可补码，每人最多 %d 次，每次 %d。人机自动补，联机在行动限时内决定，超时放弃。","Bust on levels 1–3: up to %d rebuys of %d each. Bots rebuy; LAN timeout declines.")%[v.event_limit,v.buy]
		else:text+="\n"+t.tr2("不补码，输光淘汰。","Freezeout: no rebuys.")
	else:
		text+=t.tr2("固定底注 · 每次买入 %d · ","Fixed stakes · Buy-in %d · ")%v.buy
		text+=t.tr2("不限重买","Unlimited rebuys") if v.limit<0 else t.tr2("最多重买 %d 次","Up to %d rebuys")%v.limit
	if id>=H.FLOP:
		text+="\n"+t.tr2("各自对庄 · 底注 %d · 最低带入 %d。平手退注，弃牌失去已投。","Against dealer · Ante %d · Minimum %d. Ties push, fold loses stakes.")%[v.bb,v.entry]
	elif id!=H.BOMB:
		text+="\n"+(t.tr2("前注 / 庄盲","Ante / button") if id==H.SHORT else t.tr2("小盲 / 大盲","SB / BB"))+" %d / %d"%[v.bb/2,v.bb]
	text+="\n"
	match id:
		H.NL:text+=t.tr2("无限注，最小加注幅度为本轮上一次完整加注额。","No limit. Minimum increment: last full raise.")
		H.POT:text+=t.tr2("最高可以跟注后再加一个底池。","Maximum raise: the size of the pot after calling.")
		H.FIXED,H.MIXED:
			if id==H.MIXED:text+=t.tr2("每 8 手切换固定限注和无限注。","Rotate fixed/no limit every 8 hands.")
			text+=t.tr2("固定限注：前两轮每注 1 大盲，后两轮 2 大盲，每轮最多四注。","Fixed: 1 BB preflop and flop, 2 BB turn and river. Four bets per street.")
		H.SHORT:text+=t.tr2("36 张，去掉 2–5。全员付前注，庄位另付庄盲，其左手先行动。A6789 最小，同花大于葫芦。","36 cards (6–A). Everyone antes; button posts a live blind. Left of button acts first. A6789 low. Flush beats full house.")
		H.SHOVE:text+=t.tr2("只可全下或弃牌。无人能再加注时，只需补齐有效筹码。","Shove or fold. Call only the effective amount when action closes.")
		H.SHOW:text+=t.tr2("无限注；本手结束时所有底牌公开，包括弃牌。","No limit. All hands, including folds, are revealed at settlement.")
		H.BOMB,H.DOUBLE,H.TWICE:
			if id==H.BOMB:text+=t.tr2("每人投 %d，跳过翻牌前下注。","Post %d each and start on the flop.")%(v.bb*2)
			if id==H.TWICE:text+=t.tr2("全下且无人可再下注时，未发公共牌发两次。","Run remaining streets twice after all-in action closes.")
			else:text+=t.tr2("两组公共牌，共用下注轮。","Two boards share betting rounds.")
			text+=t.tr2("每个池各分一半，单数多出的 1 给第一组。","Each pot is halved; odd chip to board one.")
		H.FLOP:text+=t.tr2("翻牌后弃牌或投 2 倍。庄家至少一对 4 才开牌，否则追加注退回。底注净赔：皇家 100，同花顺 20，四条 10，葫芦 3，同花 2，其他 1。","Fold or bet 2× on flop. Dealer needs 44+, otherwise play pushes. Ante pays royal 100, straight flush 20, quads 10, full house 3, flush 2, else 1.")
		H.STREETS:text+=t.tr2("翻牌前弃牌或投 2 倍；翻牌、转牌可各追加 1 倍。胜时追加注 1:1，顺子以上底注 1:1，否则退底注。","Fold or bet 2× preflop. Optional 1× on flop and turn. Winning bets pay even; ante pushes below a straight.")
		H.CHOICE:text+=t.tr2("底注和盲注各 1 倍。仅加一次：翻牌前 3–4 倍、翻牌 2 倍或河牌 1 倍，否则弃牌。庄家无对退底注。胜时盲注从顺子至皇家依次净赔 1、1.5、3、10、50、500，低于顺子退盲注。","Ante and blind 1× each. Bet once: 3–4× preflop, 2× flop, 1× river or fold. Dealer high card pushes ante. Winning blind pays straight through royal: 1, 1.5, 3, 10, 50, 500; lower hands push.")
	return text

func stake_label(t,style):
	if style>=H.FLOP:return t.tr2("底注","Ante")
	if style==H.BOMB:return t.tr2("每人投入","Post each")
	if style==H.SHORT:return t.tr2("前注 / 庄盲","Ante / BTN")
	return t.tr2("小盲 / 大盲","SB / BB")

func stake_value(style,bb):
	if style>=H.FLOP:return str(bb)
	if style==H.BOMB:return str(bb*2)
	return "%d / %d"%[bb/2,bb]

func settings_buttons(t,online):
	var cap=H.capacity(settings.style)
	t.solo_size=clampi(t.solo_size,1 if settings.style>=H.FLOP else 2,cap)
	if online and t.VALUES[3][t.options[3]]>cap:t.options[3]=t.VALUES[3].find(cap)
	var x=600 if online else 624
	var y=507 if online else 228
	var width=184 if online else 170
	var height=40 if online else 55
	if not online:
		var chips=t.VALUES[0][t.options[0]]
		var bb=t.VALUES[1][t.options[1]]
		t.btn(t.tr2("初始筹码","Chips")+"  ·  "+str(chips),624,294,258,55,t.change.bind(0),t.PANE,19)
		t.btn(stake_label(t,settings.style)+"  ·  "+stake_value(settings.style,bb),896,294,258,55,t.change.bind(1),t.PANE,18)
	var option=t.tr2("升盲 / %d 分钟","Levels / %d min")%settings.minutes
	if not settings.freezeout:
		option=t.tr2("不限重新买入","Unlimited rebuys") if settings.limit<0 else t.tr2("可重买 %d 次","Rebuys / %d")%settings.limit
	var count=settings.get("event_limit",0)
	var mode=t.tr2("现金桌","Cash")
	if settings.freezeout:mode=t.tr2("锦标赛 · 不补码","Freezeout") if not count else t.tr2("锦标赛 · 补%d次","Event · %d rebuys")%count
	t.btn(mode+" ↔",x,y,width,height,pick_mode.bind(t,online),t.RED,16)
	t.btn(t.tr2(H.CN,H.EN)[settings.style],x+width+10,y,width,height,select_style.bind(t,online),t.SKY,17)
	t.btn(option,x+2*(width+10),y,width,height,cycle.bind(t,false,online),t.JADE,17)

func pick_mode(t,online):
	var rows=[]
	for i in range(-1,4):
		var name=t.tr2("现金桌","Cash table") if i<0 else t.tr2("锦标赛 · 不补码","Freezeout") if i==0 else t.tr2("锦标赛 · 最多补 %d 次","Event · %d rebuys")%i
		rows.append([name,set_mode.bind(t,online,i),t.JADE if i==(settings.get("event_limit",0) if settings.freezeout else -1) else t.PANE])
	t.dialog.present_grid(t,t.tr2("选择桌型","Table type"),t.tr2("补码赛：前三级输光可补一份初始筹码 · 人机自动补码","Rebuy events: bust on levels 1–3 to buy one stack. Bots rebuy."),rows,2,t.dialog.dismiss)

func set_mode(t,online,count):
	t.dialog.dismiss()
	settings.freezeout=count>=0
	settings.event_limit=maxi(count,0)
	if settings.freezeout and settings.style>=H.FLOP:settings.style=0
	if online:
		t.save()
		t.home()
	else:t.go("solo")

func select_style(t,online):
	settings.style=(settings.style+1)%(H.FLOP if settings.freezeout else H.CN.size())
	if online:
		t.save()
		t.home()
	else:t.go("solo")

func cycle(t,mode,online):
	if mode:
		settings.freezeout=not settings.freezeout
		if settings.freezeout and settings.style>=H.FLOP:settings.style=0
	elif settings.freezeout:settings.minutes={5:10,10:15,15:1,1:3,3:5}[settings.minutes]
	else:settings.limit={-1:1,1:2,2:3,3:-1}[settings.limit]
	if online:
		t.save()
		t.home()
	else:t.go("solo")

func reset():
	watching=false
	standings=false
	deal_at=0

func watch(t):
	if t.current.seats[int(t.current.me)].get("pending",false):t.cmd("decline")
	t.dialog.dismiss()
	t.recap.close()
	watching=true
	standings=false
	t.log_open=false
	deal_at=Time.get_ticks_msec()+3500
	t.table_ui()

func tick(t):
	if not watching or not t.net.host or t.net.solo_paused or t.dialog.visible or t.log_open or t.recap.visible:return
	var v=t.current
	if v.phase!=5 or v.champion>=0 or v.waiting_rebuy:return
	if Time.get_ticks_msec()<deal_at:return
	deal_at=Time.get_ticks_msec()+3500
	if v.freezeout or v.seats.filter(func(s):return s.chips>=v.entry and s.online and (s.ready or s.bot)).size()>=(1 if v.style>=H.FLOP else 2):
		t.cmd("start")

func personal(t):
	if t.current.seats[int(t.current.me)].get("pending",false):t.cmd("decline")
	var v=t.current
	var p=v.seats[int(v.me)]
	var result=t.tr2("第 %d 名 / %d 人","Rank %d of %d")%[p.place,v.field_size] if v.freezeout else t.tr2("买入 %d · 带走 %d · 净盈亏 %+d","In %d · Out %d · Net %+d")%[p.invested,p.chips+p.cashed,p.chips+p.cashed-p.invested]
	result+="\n"+t.tr2("参与 %d 手 · 赢池 %d 手","Played %d · Won pots in %d")%[p.played,p.won]
	t.dialog.present(t,t.tr2("个人结算","My results"),result,[[t.tr2("观战","Watch"),watch.bind(t),t.JADE],["退出",exit_table.bind(t),t.RED]],watch.bind(t))
	if not v.freezeout and not p.retired:t.cmd("cash_out")

func exit_table(t):
	t.dialog.dismiss()
	t.confirm_leave()

func rebuy(t,bots=false):
	var v=t.current
	var count=v.seats.filter(func(s):return s.bot and s.can_rebuy).size() if bots else 1
	var detail=t.tr2("为 %d 名人机各买入 %d 筹码","Buy %d bots in for %d each")%[count,v.buy] if bots else t.tr2("本次 %d · 累计买入将为 %d","Buy %d · Total invested will be %d")%[v.buy,v.seats[int(v.me)].invested+v.buy]
	var revision=t.net.rev
	var confirm=func():
		t.dialog.dismiss()
		if t.net.rev!=revision or t.current.hand!=v.hand:return
		if not bots:watching=false
		t.cmd("rebuy_bots" if bots else "rebuy")
	t.dialog.present(t,t.tr2("确认重新买入？","Confirm rebuy?"),detail,[["取消",t.dialog.dismiss,t.PANE],[t.tr2("确认买入","Confirm"),confirm,t.GOLD]],t.dialog.dismiss)

func show_stats(t):
	standings=true
	t.log_open=true
	t.table_ui()

func controls(t,v,me):
	if v.waiting_rebuy:
		if me.can_rebuy:
			t.btn(t.tr2("放弃补码","Decline"),572,634,195,58,watch.bind(t),t.RED)
			t.btn(t.tr2("补码","Rebuy"),985,630,267,68,rebuy.bind(t),t.GOLD)
		return
	if v.champion>=0:
		if t.net.host:t.btn(t.tr2("返回大厅","Lobby") if t.net.mode=="SOLO" else t.tr2("回到房间","Return to room"),26,634,164,58,t.leave if t.net.mode=="SOLO" else t.cmd.bind("lobby"),t.SKY)
		t.btn(t.tr2("最终排名","Standings"),985,630,267,68,show_stats.bind(t),t.GOLD)
		return
	if t.net.host:
		t.btn("下一手",985,630,267,68,t.cmd.bind("start"),t.GOLD,24)
		if not v.freezeout:
			if t.net.mode!="SOLO":t.btn(t.tr2("回到房间","Return to room"),26,634,164,58,t.cmd.bind("lobby"),t.SKY)
			if v.seats.any(func(s):return s.bot and s.can_rebuy):
				t.btn(t.tr2("人机重买","Bot rebuys"),790,634,170,58,rebuy.bind(t,true),t.JADE)
	if me.can_rebuy:t.btn(t.tr2("重新买入","Rebuy"),572,634,195,58,rebuy.bind(t),t.SKY)
	if not v.freezeout and not me.retired:
		t.btn(t.tr2("结算观战","Cash out"),216,634,192,58,personal.bind(t),t.RED)
	if not t.net.host and not v.freezeout and me.chips>=v.entry:
		t.btn("取消准备" if me.ready else "准备",985,630,267,68,t.cmd.bind("ready"),t.SKY)

func rows(t,v):
	var players=v.seats.duplicate()
	players.sort_custom(func(a,b):
		if a.place and b.place:return a.place<b.place
		return a.chips>b.chips)
	var lines=[]
	for p in players:
		var score=t.tr2("参与 %d · 赢池 %d","Played %d · Won %d")%[p.played,p.won]
		if v.freezeout:
			var status=t.tr2("在赛","In") if not p.place else "#%d"%p.place
			if p.out_hand:status+=t.tr2(" · 第 %d 手出局"," · Out on hand %d")%p.out_hand
			lines.append("%s   %s   %d\n%s"%[status,p.name,p.chips,score])
		else:
			lines.append(p.name+"   "+score+"\n"+t.tr2("买入 %d · 余额 %d · 净额 %+d","In %d · Stack %d · Net %+d")%[p.invested,p.chips+p.cashed,p.chips+p.cashed+p.total-p.invested])
	return "\n\n".join(lines)
