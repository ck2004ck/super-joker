extends "res://art.gd"
const Poker=preload("res://poker.gd")
const Mahjong=preload("res://mahjong.gd")
const C=preload("res://combo.gd")
const T=preload("res://thirteen.gd")
const Casino=preload("res://casino.gd")
const Cards=preload("res://catalog.gd")
const HANDS=["High card","Pair","Two pair","Trips","Straight","Flush","Full house","Quads","Straight flush","Five of a kind"]
const EXAMPLES=[[12,22,32,42,0],[8,21,38,50,6],[9,22,29,42,12],[5,18,31,50,1],[7,19,31,43,3],[25,22,19,16,13],[10,23,36,45,19],[7,20,33,46,11],[12,11,10,9,8]]
const NAMES=["高牌","一对","两对","三条","顺子","同花","葫芦","四条","同花顺","五同"]
var host
var holder=Control.new()
var shade=ColorRect.new()
var body=RichTextLabel.new()
var tab=0
var best_cards=[]
var state=""
var caption=""
var example=-1
var touch_y=-1.0

func setup(t):
	bg.free()
	host=t
	face=t.face
	visible=false
	shade.position=Vector2(-5000,-5000)
	shade.size=Vector2(10000,10000)
	shade.color=Color("09121ac0")
	add_child(shade)
	shade.show_behind_parent=true
	holder.theme=t.ui
	add_child(holder)
	body.bbcode_enabled=true
	body.add_theme_font_override("normal_font",face)
	body.add_theme_font_size_override("normal_font_size",21)
	body.add_theme_constant_override("line_separation",9)
	body.add_theme_color_override("default_color",CREAM)
	body.gui_input.connect(scroll_body)
	add_child(body)
	position=Vector2(640,360)

func scroll_body(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:touch_y=e.position.y if e.pressed else -1.0
	elif e is InputEventMouseMotion and touch_y>=0 and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		body.get_v_scroll_bar().value+=touch_y-e.position.y
		touch_y=e.position.y

func open_panel():
	if host.covered:return
	visible=true
	host.sliding=false
	if host.net.mode=="SOLO":host.net.solo_paused=true
	if host.cfg.motion and not host.cfg.eco:
		scale=Vector2.ONE*0.92
		create_tween().tween_property(self,"scale",Vector2.ONE,0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	select(0)

func close_panel():
	if not visible:return
	visible=false
	host.net.solo_paused=false

func button(text,x,y,w,h,fn,col):
	var b=host.btn(text,0,0,w,h,fn,col,18)
	b.reparent(holder,false)
	b.position=Vector2(x,y)

func select(i):
	tab=i
	example=8 if i==0 and host.game_id==0 else -1
	body.get_v_scroll_bar().value=0
	refresh()

func tr2(c,e):
	return host.tr2(c,e)

func refresh():
	var v=host.current
	if not visible or v.is_empty():return
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	var id=int(v.game_id)
	var titles=tr2(["棋子图鉴" if id>=10 else "牌型图鉴","玩法流程","本桌规则"],["Pieces" if id>=10 else "Hands","How to play","Table rules"])
	for j in 3:button(titles[j],-451+j*305,-236,293,50,select.bind(j),JADE if tab==j else PANE)
	button("×",402,-301,50,48,close_panel,RED)
	button(tr2("返回棋盘" if id>=10 else "返回出牌","Return"),202,250,249,48,close_panel,SKY)
	best_cards=[]
	caption=host.active_title()
	state=recognize(v,id) if tab==0 else ""
	var top=-73 if tab==0 else -157
	if id==0 and tab==0:
		for j in 9:
			var k=8-j
			if v.style==host.H.SHORT and k in [5,6]:k=11-k
			button(hand_name(k),-452+int(j%3)*304,-66+int(j/3)*56,292,43,show_hand.bind(k),SKY if example==k else PANE)
		if example<0:example=8
		top=117
		body.position=Vector2(-111,top)
		body.size=Vector2(558,116)
		body.text=hand_info(example)
	else:
		body.position=Vector2(-441,top)
		body.size=Vector2(884,227-top)
		body.text=content(v,id)
	queue_redraw()

func _process(_dt):
	if visible:queue_redraw()

func _draw():
	box(-483,-317,966,641,NIGHT,13)
	box(-475,-310,950,625,INK,9)
	mid(caption,-390,-266,780,28,GOLD)
	if tab==0:
		box(-450,-166,900,78,NIGHT,8)
		mid(state,-438,-118,875 if best_cards.is_empty() else 530,19,GOLD)
		for j in best_cards.size():card(best_cards[j],130+62*j,-128,0.53)
		if host.game_id==0 and example>=0:
			var sample=EXAMPLES[example]
			if host.current.get("style")==host.H.SHORT:
				sample=[[12,22,32,46,4],[8,21,38,50,6],[9,22,30,43,12],[5,18,31,50,7],[12,17,31,45,7],[25,22,19,18,17],[10,23,36,45,19],[7,20,33,46,11],[12,11,10,9,8]][example]
			for j in 5:card(sample[j],-407+j*62,165,0.61)
	var v=host.current
	if v.is_empty():return
	var left=0
	var line=tr2("单机已暂停","Paused") if host.net.mode=="SOLO" else tr2("联机不暂停","Online · Live")
	if host.net.mode!="SOLO" and v.turn>=0:
		if v.turn==v.me:line+="  ·  "+tr2("轮到你","Your turn")
		if host.game_id>=10:
			if v.clock_mode:left=ceili((v.clocks[int(v.turn)]+host.net.synced_at-Time.get_ticks_msec())/1000.0)
		else:left=ceili((host.net.until-Time.get_ticks_msec())/1000.0)
		if left>0:line+="  ·  "+str(left)+" s"
	label(line,-437,282,19,RED if left>0 and left<=5 else DIM)

func show_hand(k):
	example=k
	refresh()

func hand_name(k):
	return tr2(NAMES,HANDS)[k]

func hand_info(k):
	if host.current.get("style")==host.H.SHORT and k==4:return tr2("短牌最小顺子为 A6789，A 作 5。","A6789 is the lowest short-deck straight.")
	var text=tr2(["无其他组合，按点数由大到小比较。","两张同点，先比对子，再比三张踢脚牌。","两组对子，先比大对，再比小对与单张。","三张同点，再比两张踢脚牌。","连续五张。A2345 最小，按 5 高。","同花色五张，按点数逐张比较。","三条与一对。先比三条，再比对子。","四张同点，再比剩余一张。","同花色连续五张。图示是最大同花顺，又称皇家同花顺。"],["Compare highest cards in order.","Pair, then three kickers.","Higher pair, lower pair, kicker.","Three equal ranks, then kickers.","Five in sequence. A2345 plays low.","One suit. Compare ranks in order.","Trips and a pair. Compare trips first.","Four equal ranks, then the kicker.","Five in sequence of one suit. The royal flush is highest."])[k]
	return "[color=#ffb934]"+hand_name(k)+"[/color]  "+text

static func card_names(cards):
	var a=[]
	for c in cards:a.append("23456789TJQKA"[int(c)%13]+"♠♥♣♦"[int(c/13)])
	return " ".join(a)

static func best_five(cards,short_deck=false):
	if cards.size()==7:return Poker.rank7(cards,short_deck)[1]
	if cards.size()==5:return cards
	var best=[]
	var high=-1
	for i in 6:
		var copy=cards.duplicate()
		copy.remove_at(i)
		var score=Poker.five(copy,short_deck)
		if score>high:
			high=score
			best=copy
	return best

func recognize(v,id):
	if v.phase==0:return tr2("等待开局","Waiting to start")
	if id>=10:
		if v.phase==5:return v.result
		return v.seats[int(v.turn)].name+tr2(" 行棋"," to move")+(" · "+tr2("将军","Check") if v.checked else "")
	var i=int(v.me)
	var a=v.seats[i].cards.map(func(c):return int(c))
	if id==9:return tile_state(v,i,a)
	if a.is_empty():return tr2("暂无可见手牌","No visible cards")
	if id==0:
		if v.board.size()<3:
			best_cards=a
			return tr2("起手牌 · 等待翻牌","Hole cards · Preflop")
		var short_deck=v.style==host.H.SHORT
		best_cards=best_five(a+v.board.map(func(c):return int(c)),short_deck)
		if v.board_b:
			var b=best_five(a+v.board_b.map(func(c):return int(c)))
			return "① "+hand_name(int(Poker.five(best_cards)/759375))+"  ② "+hand_name(int(Poker.five(b)/759375))
		return tr2("最佳五张  /  ","Best five  /  ")+hand_name(int(Poker.five(best_cards)/759375))
	if id==4:return tr2(["高牌","对子","顺子","同花","同花顺","豹子"],["High","Pair","Run","Flush","Straight flush","Trips"])[int(Casino.score3(a)/10000)]
	if id==8:
		var hard=a.reduce(func(s,c):return s+(1 if c%13==12 else mini(10,c%13+2)),0)
		var points=Casino.total21(a)
		return tr2("当前手 · ","Current · ")+(tr2("软 ","Soft ") if hard!=points else tr2("硬 ","Hard "))+str(points)
	if id==7:
		var rows=v.rows[i] if v.phase==5 else T.split_rows(a,host.front_mask|(host.masks<<13))
		if not rows:return tr2("先选头道 3 张，再选中道 5 张","Choose 3 front, then 5 middle")
		return " / ".join([hand_name(int(T.front3(rows[0])/759375)),hand_name(int(Poker.five(rows[1])/759375)),hand_name(int(Poker.five(rows[2])/759375))])+(" · "+tr2("倒水","Foul") if T.evaluate(rows).is_empty() else "")
	var picked=C.pick(a,host.masks)
	if not picked:return tr2("选牌后查看组合","Select cards to identify a hand")
	if id==6:
		var model=preload("res://tractor.gd").new()
		model.trump=int(v.trump)
		model.level=int(v.level)
		if v.phase==3:return tr2("扣底 ","Bury ")+str(picked.size())+" / "+str(int(v.bury))
		return (tr2("单张","Single") if picked.size()==1 else tr2("对子","Pair") if picked.size()==2 else tr2("拖拉机","Tractor")) if model.formed(picked) else tr2("散牌跟牌","Mixed cards")
	var combo=C.classify(picked,id,int(v.level))
	return host.translate_ui(combo[0]) if combo else tr2("无法组成牌型","Not a combination")

func tile_state(v,i,a):
	if v.phase==5:return v.result
	if v.phase==4:return tr2("选择三张同花色牌交换","Exchange three of one suit")
	if v.phase==2:return tr2("选择定缺花色","Choose missing suit")
	var lack=int(v.missing[i])
	if lack>=0 and a.any(func(k):return int(k/9)==lack):return tr2("定缺未清 · 优先打缺门","Discard missing suit first")
	if "hu" in v.options:
		var details=Mahjong.score(a+[int(v.tile)] if v.phase==3 else a,lack,v.melds[i],int(v.region))
		if details:return tr2("可胡 · ","Win · ")+details[0]+" ×"+str(details[1])
	if not v.seats[i].active:return tr2("已胡牌","Already won")
	if a.size()%3==2:
		if host.selected<0:return tr2("选一张牌，查看打出后听牌","Select a discard to check waits")
		a.remove_at(host.selected)
	var waits=[]
	for c in (34 if v.region==3 else 27):
		if a.count(c)<4 and Mahjong.score(a+[c],lack,v.melds[i],int(v.region)):waits.append(Mahjong.tile_name(c))
	return tr2("听牌 · ","Waits · ")+" ".join(waits) if waits else tr2("尚未听牌","Not ready")

const ALBUM=[
	"",
	"单张、对子、三张、三带二、五张顺子、三连对、两连三张。\n例：334455 为连对，777888 为钢板。红桃级牌可配普通牌。\n炸弹按张数优先，五张同花顺压五炸、低于六炸，四王最大。",
	"单张、对子、三张、三带一、三带二、四带二、顺子、连对、飞机及带牌。\n例：33344456 为飞机带单。四张炸弹压普通组合，双王最大。",
	"单张、对子、三张、三带二、顺子、连对、飞机。\n例：33344 为三带二。同点四张起为炸弹，另有三王、四王炸。",
	"豹子 AAA ＞ 同花顺 9♠8♠7♠ ＞ 同花 A♥J♥4♥ ＞ 顺子 765 ＞ 对子 998 ＞ 高牌。\nA23 算最小顺子。比牌同点时发起方出局。",
	"单张、对子、三张、三带一或二、顺子、连对、飞机、炸弹。\n例：3344 为连对。下家报单时出单须用最大牌。",
	"单张、同花同点对子、同门连续对子（拖拉机）。\n例：两张黑桃 6 和两张黑桃 7 均为副牌且相邻时可组成拖拉机。\n大小王、级牌、主花色归主门。5 计 5 分，10 和 K 各计 10 分。",
	"头道：高牌、对子、三条；中道与尾道：常规五张牌。\n尾道 ≥ 中道 ≥ 头道，否则倒水。特殊牌型：一条龙、六对半、三同花。双副牌五同高于同花顺。",
	"A 可作 1 或 11，J Q K 为 10。A + 6 为软 17，10 + 7 为硬 17。\n未分牌时起手 A 加一张 10 点牌为天然 21 点。超过 21 点爆牌。",
	"四组顺子或刻子加一对将，或门清七对。字牌不能组成顺子。\n例：123 万、456 万、789 万、222 条、5 条，未定缺万或条时听 5 条。",
	"帅将：九宫内直走一步，不得照面。仕士：九宫内斜走一步。\n相象：斜走两格，不过河，象眼须空。马：走日，不能蹩腿。\n车：横竖任意步。兵卒：向前一步，过河后也可横走。\n炮：走空位与车相同，路上不能有子；吃子必须隔一个炮架，双方棋子都能当炮架。走后不能使己方将帅受攻或照面。",
	"王：周围一格，不可走进被攻击格。后：直线或斜线。\n车：横竖；象：斜线；马：日字跳跃。兵：直进斜吃，起始可进两格。\n兵到末排升后、车、象、马之一。对方兵刚走两格时，下一步可按条件吃过路兵。"
]
const FLOW=[
	"小盲、大盲 → 两张底牌 → 翻牌三张 → 转牌一张 → 河牌一张 → 摊牌。\n可过牌、跟注、弃牌或加注至本轮总额。可用零、一或两张底牌。\n平局平分有资格的底池。投入 30、80、80 时主池 90，后两人另争边池 100。",
	"交替组队，按同型同张数压过上家或用炸弹。无人再压则领出，已走完由队友接风。头游一方升级，末位队友名次决定升 1–3 级。",
	"轮流叫分，最高分得底牌并先出。地主先走完或任一农民走完即获胜。炸弹和春天翻倍。",
	"轮流叫分，地主拿底牌先出，一人对其余所有人。全部不叫则流局；炸弹和春天翻倍。",
	"下底注 → 闷牌或看牌 → 跟注、加注、比牌、弃牌。看牌后费用翻倍，最多十轮后摊牌。",
	"黑桃 3 持有者先出，有牌必压。率先走完获胜，按对手剩牌计分，一张未出翻倍。",
	"庄家选主、拿底牌、扣底、领出。必须跟足同门并优先跟对和拖拉机。闲家抓分，满 80 换庄，末墩可抠底。",
	"选三张头道 → 五张中道 → 剩余为尾道。全员确认后逐人逐道比较，三道全胜翻倍。可先用自动摆牌。",
	"先发两张 → 要牌、停牌、加倍或同点分牌一次 → 庄家补至 17 点 → 比点。平局退还，天然胜净赢 1.5 倍。",
	"摸牌 → 检查自摸、杠 → 打出一张 → 其他人依次响应胡、杠碰或吃 → 无人响应则下家摸牌。牌墙耗尽结束。",
	"红先黑后，不能让己方将帅受攻击。将死或困毙获胜。\n可提和、认输；悔棋须本桌允许，联机还需对手同意。",
	"白先黑后。将死胜，未被将军但无棋可走为逼和。\n王车易位需王和对应车均未移动，中间无子，王不在将军中且经过与落点均安全。"
]

const EN_ALBUM=["","Singles, pairs, triples, full houses, five-card runs, three pairs, two triples. Heart level cards are wild. Straight flush beats five of a kind; six beats it.","Singles, pairs, trips, runs, consecutive pairs, planes with wings, four of a kind, rocket. Example: 33344456.","Singles, pairs, triples, full houses, runs, planes and bombs. Four jokers are highest.","Trips > straight flush > flush > run > pair > high card. A23 plays low.","Singles, pairs, triples, runs, planes and bombs. Play the highest single against a last card.","Singles, identical pairs and consecutive pairs of the same suit. 5 is worth 5; 10 and K are worth 10.","Front: high, pair or trips. Back ≥ middle ≥ front. Five of a kind beats straight flush with two decks.","A is 1 or 11. J/Q/K are 10. A + 6 is soft 17. A + ten on an unsplit opening hand is natural.","Four sets and a pair, or seven pairs. Honors cannot form runs. 123 456 789 characters, 222 and 5 bamboo waits for 5 bamboo.","General and advisors stay in the palace. Elephants cannot cross the river. Horses can be blocked. Cannons capture over one screen. Soldiers may move sideways after crossing.","King moves one, queen slides, rooks straight, bishops diagonally, knights jump. Pawns advance, capture diagonally and promote on the last rank."]
const EN_FLOW=["Blinds → hole cards → flop → turn → river → showdown. Use any five cards. Only eligible players share side pots.","Alternating teams. Match type and length or use bombs. First finisher's team advances.","Bid, take the kitty, beat or pass. Landlord vs farmers. Bombs and springs double.","Bid, take the kitty, beat or pass. One vs all. Bombs and springs double.","Ante, peek or play blind, call, raise, duel or fold. Peeking doubles cost. Up to ten rounds.","Spade 3 starts. Must beat when possible. Score remaining cards; untouched hands pay double.","Choose trump, bury, lead. Follow suit and pairs if possible. Attack needs 80 to switch.","Arrange 3 / 5 / 5. Compare lanes against each opponent. Sweep doubles.","Hit, stand, double or split once. Dealer stands on 17. Natural pays 3:2.","Draw, win or discard. Win takes priority, then kong or pong, then chow. End at empty wall.","Red starts. Checkmate and stalemate win. Undo needs consent online.","White starts. Mate wins; stalemate draws. Castle only through safe squares. En passant is immediate."]

func content(v,id):
	var n=v.seats.size()
	var cn=not host.en
	if tab==0:
		var album=ALBUM[id] if cn else EN_ALBUM[id]
		if id==9:album+="\n\n"+local_rules(int(v.region))
		return album
	if tab==1:
		var flow=FLOW[id] if cn else EN_FLOW[id]
		if id==0:
			if v.style>=host.H.FLOP or v.style in [host.H.SHORT,host.H.BOMB]:return host.holdem.rules(host,v)
			flow+="\n"+host.holdem.rules(host,v)
		if id==9:flow=local_rules(int(v.region))+"\n\n"+flow
		return flow
	var text=tr2("已入座 %d / %d   ·   ","Seats %d / %d   ·   ")%[n,v.cap]
	if id>=10:
		text+=tr2(["不限时","5 分钟","10 分钟","10 分钟 + 每步 5 秒"],["Untimed","5 min","10 min","10 + 5"])[int(v.clock_mode)]
		text+="\n"+(tr2("允许悔棋","Takebacks allowed") if v.takebacks else tr2("不可悔棋","No takebacks"))
		if id==10:return text+tr2("\n好友房简化裁决：三次重复检查连续将军和追捉，单方长将或长捉判负，其他重复判和。连续 60 回合无吃子判和。","\nHouse rules: repeated checks or chases can lose. Other repetitions or 60 quiet moves each draw.")
		return text+tr2("\n三次重复或 50 回合无吃子、无动兵可申请和棋。五次重复或 75 回合自动和棋。","\nClaim after three repetitions or 50 quiet moves each. Five repetitions or 75 quiet moves each draw automatically.")
	text+=tr2("单机不限时","Solo · untimed") if host.net.mode=="SOLO" else tr2("每次 %d 秒 · 连续两次超时托管","%d s · Auto after two timeouts")%v.timer
	text+="\n\n"
	if v.phase==0 and id in Cards.EXTENDED:text+=tr2("按实际开局人数确定模式。\n","Mode depends on players at start.\n")
	match id:
		0:text+=host.holdem.rules(host,v)
		1:text+=tr2("双副牌 · 隔位同队。4 人每人 27 张，自动进还贡。6 人各 18 张，8 人移除四张非红桃 2 后各 13 张。扩展桌免进贡，头游先出。","Two decks · alternating teams. 4 × 27 with tribute. 6 × 18 or 8 × 13 (remove four non-heart twos); no tribute in extended games.")
		2:text+=tr2("单副 54 张，三张底牌。","54 cards · 3 in kitty.")
		3:text+=tr2("双副 108 张。4 / 5 / 6 人分别发 25 / 20 / 17 张，留 8 / 8 / 6 张底牌。","108 cards. 4 / 5 / 6 players get 25 / 20 / 17 cards, kitty 8 / 8 / 6.")
		4,8:text+=tr2("底注 ","Stake ")+str(int(v.bb))+" · "+tr2(FLOW,EN_FLOW)[id]
		5:text+=tr2("3 / 4 / 5 / 6 人分别发 16 / 13 / 10 / 8 张，不含大小王。","3 / 4 / 5 / 6 players get 16 / 13 / 10 / 8 cards. No jokers.")
		6:text+=tr2("两副牌，隔位组队。4 / 6 / 8 人分别扣 8 / 6 / 4 张底牌。","Two decks. Alternating teams. Bury 8 / 6 / 4 for 4 / 6 / 8 players.")
		7:text+=tr2("2–4 人一副牌；5–8 人两副牌。每人 13 张。","One deck for 2–4, two decks for 5–8. 13 cards each.")
		9:text+=local_rules(int(v.region))
	return text

func local_rules(i):
	var rules=tr2(["四川简版 · 先定缺，缺门先打。胡后离场，平分 1 分。","四川血战 · 换三张、定缺。胡后离场，最多三家胡。","四川血流 · 换三张、定缺。胡后锁听，摸打到牌墙耗尽，可多次胡。","广东推倒胡 · 136 张含字牌，不吃，无花无癞子。首胡结束。","长沙 · 108 张，可吃。小胡限二五八将，清一色、碰碰胡、七对不限将。首胡结束。"],["Classic: choose missing suit. Winners leave. One point.","Exchange, choose missing suit. Winners leave, up to three.","Exchange, choose missing suit. Lock after a win and keep playing.","136 tiles, honors, no chow, no flowers. First win ends.","108 tiles, chow allowed. Pair of 2/5/8 for basic wins. First win ends."])[i]
	if i:rules+=tr2("\n好友房计分：平胡 1，清一色、七对或碰碰胡及每杠各翻倍，封顶 16；自摸再翻倍，各在场对手支付，点炮由出牌者付。","\nHouse scoring: base 1. Double for flush, seven pairs or all trips and each kong, cap 16. Self-draw doubles again, all active opponents pay.")
	return rules
