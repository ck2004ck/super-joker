extends "res://dialog.gd"

var requested=false
var mood=0
var accent=GOLD
var stats=[]
var caption=""
var footer=""
var side_label=""
var podium=[]
var progress_fx=1.0

func _process(dt):
	if visible and progress_fx<1:
		progress_fx=minf(1,progress_fx+dt*1.25)
		queue_redraw()

func standings(t,v):
	podium=[]
	for rank in [2,1,3]:
		var tied=v.seats.filter(func(s):return s.place==rank)
		if not tied:continue
		var names=" / ".join(tied.map(func(s):return s.name))
		var total=tied.reduce(func(n,s):return n+int(s.get("reward",0)),0)
		podium.append([rank,names,total])
	heading=t.tr2("冠军领奖台","Podium")
	caption=t.tr2("锦标赛 · %d 人 · %d 手 · 奖池 %d 积分","Tournament · %d players · %d hands · %d pts")%[v.field_size,v.hand,v.get("prize_pool",0)]
	footer=t.tr2("并列显示合计奖励 · 个人积分见整场战绩","Ties show total points · See standings for individual prizes")
	accent=GOLD

func draw_podium():
	var w=500.0/podium.size()
	for j in podium.size():
		var entry=podium[j]
		var rank=entry[0]
		var x=-110+j*w
		var top=-43+16*(rank-1)
		var col=[GOLD,Color("b7cfda"),Color("ef9b61")][rank-1]
		fit(entry[1],x+4,top-11,w-8,20,col)
		box(x+3,top,w-7,48-top,NIGHT,6)
		box(x+3,top,w-7,6,col,3)
		fit("#%d"%rank,x,top+25,w,19,col)
		fit("+%d"%roundi(entry[2]*(1-pow(1-progress_fx,3))),x,top+47,w,18,CREAM)

func trophy():
	var rows=["0011111111100","1111111111111","1011111111101","1011111111101","0111111111110","0001111111000","0000111110000","0000011100000","0000001000000","0000011100000","0001111111000"]
	pixels(rows,-339,-125,12,Color("ad5826"))
	pixels(rows,-339,-133,12,GOLD)
	pixels(["111","110","100"],-301,-121,8,CREAM)
	box(-331,6,139,20,NIGHT,5)

func close():
	requested=false
	if visible:dismiss()

func inspect(t):
	close()
	t.table_ui()

func reopen(t):
	requested=true
	t.table_ui()

func describe(t,v):
	podium=[]
	var id=int(v.game_id)
	var me=int(v.me)
	var p=v.seats[me]
	var won=me in v.winners
	var delta=int(p.get("delta",0))
	var spectator=not p.has("opening") and v.seats.any(func(s):return s.has("opening"))
	mood=1 if won else -1
	if v.winners.is_empty():mood=0
	if id==8:mood=signi(delta) if p.has("delta") else signi(int(p.status))
	if id==7 and v.winners.size()==v.seats.size():mood=0
	if id==0 and p.has("delta"):mood=signi(delta)
	if spectator:mood=0
	heading=t.tr2("本局获胜","Victory") if mood>0 else t.tr2("本局落败","Defeat") if mood<0 else t.tr2("本局平局","Draw")
	if mood==0 and id in [2,3,9]:heading=t.tr2("本局流局","No contest")
	if spectator:heading=t.tr2("本局结束","Round over")
	if id>=10 and v.shared and v.winners:
		var first=v.winners[0]==v.first_side
		heading=t.tr2("红方获胜" if id==10 else "白方获胜","Red wins" if id==10 else "White wins") if first else t.tr2("黑方获胜","Black wins")
		mood=1
	accent=GOLD if mood>0 else RED if mood<0 else SKY
	caption=t.active_title()
	side_label=t.tr2("第 %d 局","Round %d")%int(v.hand)
	var names=v.winners.map(func(i):return v.seats[int(i)].name)
	footer=t.tr2("胜方  ","Winner  ")+" / ".join(names) if names else t.tr2("本局无胜方","No winner")
	if names and mood==0 and not spectator:footer=t.tr2("平局","Draw")
	var players=[t.tr2("本桌人数","Players"),str(v.seats.size())]
	var score=[t.tr2("本局净变化","Net change"),"%+d"%delta if p.has("delta") else "—"]
	var balance=[t.tr2("结算筹码","Balance"),str(int(p.get("opening",p.chips))+delta)]
	var remaining=[t.tr2("剩余手牌","Cards left"),str(int(p.get("count",0)))]
	match id:
		0:
			var kind=p.kind if p.kind else "弃牌"
			if t.en:
				var index=t.Poker.TYPES.find(kind)
				kind=t.Guide.HANDS[index] if index>=0 else "Uncontested" if kind=="胜出" else "Fold"
			stats=[[t.tr2("我的牌型","My hand"),kind],score,balance]
		1:
			var team=t.tr2("红队","Red") if me%2==0 else t.tr2("蓝队","Blue")
			stats=[[t.tr2("我的队伍","Team"),team],remaining,[t.tr2("双方等级","Team levels"),"%d : %d"%[v.levels[0],v.levels[1]]]]
		2,3:
			var role="—" if v.solo<0 else t.tr2("地主","Landlord") if me==v.solo else t.tr2("农民","Farmer")
			stats=[[t.tr2("我的身份","Role"),role],[t.tr2("倍数","Multiplier"),"×%d"%v.mult],score]
		4:stats=[[t.tr2("行动次数","Table actions"),str(int(v.rounds))],score,balance]
		5:stats=[remaining,score,balance]
		6:stats=[players,[t.tr2("闲家得分","Attack points"),str(int(v.points))],[t.tr2("双方等级","Team levels"),"%d : %d"%[v.levels[0],v.levels[1]]]]
		7:stats=[players,score,balance]
		8:
			var totals=v.hands.map(func(hand):return str(t.Casino.total21(hand)))
			stats=[[t.tr2("我的点数","My hands")," / ".join(totals)],[t.tr2("庄家点数","Dealer"),str(t.Casino.total21(v.board))],score]
			footer=t.tr2("对庄结算","Against the dealer")
		9:stats=[[t.tr2("全桌胡牌次数","Table wins"),str(v.details.size())],[t.tr2("牌墙剩余","Wall"),str(int(v.wall))],score]
		10,11:
			var reason=v.get("reason_en" if t.en else "reason",v.result.split(" · ")[0])
			var first_side=t.tr2("红方","Red") if id==10 else t.tr2("白方","White")
			if v.first_side!=me:first_side=t.tr2("黑方","Black")
			var seat=[t.tr2("我的执色","Side"),first_side]
			if v.shared:seat=[t.tr2("对弈模式","Mode"),t.tr2("同屏双人","Shared")]
			stats=[seat,[t.tr2("总步数","Moves"),str(v.replay.size())],[t.tr2("结束原因","Reason"),reason]]
	if spectator:stats=[players,[t.tr2("状态","Status"),t.tr2("旁观","Watching")],[t.tr2("胜方人数","Winners"),str(names.size())]]
	if id==0:
		caption=t.holdem.title(t,v.freezeout)
		if p.get("pending",false):
			heading=t.holdem.choice(t,p)+"?"
			footer=t.tr2("可补 %d 次 · 每次 %d","%d left · %d per rebuy")%[p.left,v.buy]
			if t.net.mode=="LAN":footer+=t.tr2(" · %d 秒内选择，超时放弃"," · Decide in %ds or forfeit")%v.timer
		elif v.champion>=0 or (p.place>1 and p.out_hand==v.hand):
			mood=1 if me==v.champion else -1
			accent=GOLD if mood==1 else RED
			heading=t.tr2("比赛冠军","Champion") if mood==1 else t.tr2("比赛结束","Event over") if v.champion>=0 else t.tr2("本场淘汰","Eliminated")
			stats=[[t.tr2("最终排名","Rank"),"#%d / %d"%[p.place,v.field_size]],[t.tr2("参与手数","Played"),str(int(p.played))],[t.tr2("赢池手数","Pots won"),str(int(p.won))]]
			footer=t.tr2("冠军 · ","Champion · ")+v.seats[int(v.champion)].name if v.champion>=0 else t.tr2("第 %d 手出局 · 可留下观战","Out on hand %d · Watch the rest")%v.hand
		elif not v.freezeout:
			footer=t.tr2("累计买入 %d · 净盈亏 %+d","Total in %d · Net %+d")%[p.invested,p.chips+p.cashed-p.invested+p.get("cover_balance",0)]
			if p.chips<v.entry and not p.retired:heading=t.tr2("筹码不足","Low stack")

		if v.champion>=0:standings(t,v)

func holdem_actions(t,v,me):
	var h=t.holdem
	button(t,"退出",-390,150,99,t.confirm_leave,PANE,19)
	if me.get("pending",false):
		button(t,t.tr2("放弃并观战","Decline & watch"),-278,150,310,h.watch.bind(t),SKY,19)
		button(t,h.choice(t,me),59,150,331,h.rebuy.bind(t),GOLD,21)
		return
	if v.champion<0 and me.chips<v.entry and not me.retired:
		button(t,t.tr2("立即结算","Settle now"),-278,150,202,h.personal.bind(t),JADE,20)
		button(t,t.tr2("直接观战","Watch"),-63,150,208,h.watch.bind(t),SKY,20)
		if me.can_rebuy:button(t,t.tr2("重新买入","Rebuy"),158,150,232,h.rebuy.bind(t),GOLD,21)
		else:button(t,t.tr2("整场战绩","Standings"),158,150,232,h.show_stats.bind(t),GOLD,21)
		return
	button(t,"记录",-278,150,109,t.toggle_log,PANE,20)
	button(t,t.tr2("查看终局","Review"),-156,150,202,inspect.bind(t),JADE,21)
	if v.champion>=0 or me.retired:
		button(t,t.tr2("整场战绩","Standings"),59,150,331,h.show_stats.bind(t),GOLD,21)
	elif t.net.host:
		if not v.freezeout and v.seats.any(func(s):return s.bot and s.can_rebuy):
			button(t,t.tr2("人机重买","Bot rebuy"),59,150,157,h.rebuy.bind(t,true),SKY,18)
			button(t,"下一手",229,150,161,t.cmd.bind("start"),GOLD,20)
		else:button(t,"下一手",59,150,331,t.cmd.bind("start"),GOLD,23)
	elif v.freezeout:button(t,t.tr2("等待下一手","Wait for next hand"),59,150,331,inspect.bind(t),SKY,21)
	else:button(t,"取消准备" if me.ready else "准备",59,150,331,t.cmd.bind("ready"),GOLD,23)

func show_round(t,v):
	if not t.cfg.motion or t.cfg.eco:progress_fx=1
	var animate=not visible and t.cfg.motion and not t.cfg.eco
	dismiss()
	describe(t,v)
	visible=true
	var me=v.seats[int(v.me)]
	var chess=v.game_id>=10
	var next=t.tr2("交换执色再战","Rematch") if chess else "下一手"
	if not t.net.host:next="补码并准备" if me.chips==0 else "取消准备" if me.ready else "准备"
	if v.game_id==0:holdem_actions(t,v,me)
	else:
		button(t,"退出",-390,150,115,t.confirm_leave,PANE,20)
		button(t,"记录",-263,150,115,t.toggle_log,PANE,20)
		button(t,t.tr2("查看终局","Review"),-136,150,208,inspect.bind(t),JADE,21)
		button(t,next,84,150,306,t.cmd.bind("start" if t.net.host else "ready"),GOLD,23)
	button(t,"×",350,-216,48,inspect.bind(t),PANE,26)
	if v.game_id==0 and v.freezeout:
		side_label=t.tr2("在赛 %d / %d","In %d / %d")%[v.seats.filter(func(s):return s.chips>0).size(),v.field_size]
	elif t.net.mode!="SOLO":
		var guests=v.seats.filter(func(s):return not s.bot)
		var ready=guests.filter(func(s):return s.online and s.ready).size()
		if v.seats[int(v.owner)].online and not v.seats[int(v.owner)].ready:ready+=1
		side_label=t.tr2("就绪 %d / %d","Ready %d / %d")%[ready,guests.size()]
	var missing=v.seats.filter(func(s):return not s.online)
	if podium:side_label=t.tr2("比赛结束","Event over")
	if missing:side_label=t.tr2("离线 · ","Offline · ")+missing[0].name+(" +%d"%(missing.size()-1) if missing.size()>1 else "")
	scale=Vector2.ONE
	if animate:
		progress_fx=0
		scale=Vector2.ONE*0.84
		tween=create_tween()
		tween.tween_property(self,"scale",Vector2.ONE,0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()

func fit(text,x,y,width,font_size,col):
	var s=str(text)
	while font_size>16 and face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:font_size-=1
	if face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		while s.length()>1 and face.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:s=s.left(-1)
		s+="…"
	mid(s,x,y,width,font_size,col)

func _draw():
	box(-423,-231,846,492,Color("081315b0"),22)
	box(-423,-247,846,492,PANE,20)
	box(-417,-241,834,480,NIGHT,17)
	box(-408,-232,816,462,INK,13)
	box(-392,-216,259,342,NIGHT,11)
	var tint=Color("88512c") if mood>0 else Color("753941") if mood<0 else Color("245577")
	box(-385,-209,245,328,tint,7)
	for j in 14:
		var col=tint.lightened(0.07 if j%2 else 0.13)
		draw_line(Vector2(-375,-198+j*20),Vector2(-150,-176+j*20),col,3)
	for p in [Vector2(-364,-121),Vector2(-181,-179),Vector2(-200,43),Vector2(-359,8)]:
		pixels(["00100","00100","11111","00100","00100"],p.x,p.y,3,GOLD)
	if podium:trophy()
	else:
		draw_set_transform(Vector2(-263,-67),0.12 if mood<0 else -0.13,Vector2.ONE*1.53)
		jester_card(mood)
		draw_set_transform(Vector2.ZERO)
	if mood>0:skins.burst(self,Vector2(-263,-67),progress_fx*0.68,Vector2(72,90),accent,true)
	box(-357,53,189,46,NIGHT,6)
	fit(side_label,-352,84,179,21,CREAM)
	fit(caption,-110,-175,438,23,DIM)
	fit(heading,-110,-96,497,54,Color("131f23"))
	fit(heading,-110,-101,497,54,accent)
	if podium:draw_podium()
	for j in (0 if podium else stats.size()):
		var x=-109+j*170
		box(x,-64,158,104,NIGHT,8)
		fit(stats[j][0],x+4,-31,150,17,DIM)
		var value=stats[j][1]
		if progress_fx<1 and str(value).is_valid_int():
			value=("+" if str(value).begins_with("+") else "")+str(roundi(int(value)*(1-pow(1-progress_fx,3))))
		fit(value,x+5,13,148,26,CREAM)
	box(-109,54,498,64,NIGHT,7)
	fit(footer,-96,94,472,21,GOLD)
