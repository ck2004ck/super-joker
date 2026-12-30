extends "res://poker.gd"

const Structure=preload("res://structure.gd")
var rules=Structure.read({})
var break_left=0
var breaks=0
var addon_done=false
var entries=0
var shown=0
var prize_pool=0
var session=Crypto.new().generate_random_bytes(12).hex_encode()
var pre_raises=0
const House=preload("res://house.gd")
const NL=0
const POT=1
const FIXED=2
const MIXED=3
const SHORT=4
const SHOVE=5
const SHOW=6
const DOUBLE=7
const BOMB=8
const TWICE=9
const FLOP=10
const STREETS=11
const CHOICE=12
const CN=["无限注","底池限注","固定限注","混合限注","短牌 6+","全下或弃牌","全员亮牌","双公共牌","双板炸弹底池","全下发两次","对庄 · 翻牌决胜","对庄 · 分街下注","对庄 · 择时加注"]
const EN=["No limit","Pot limit","Fixed limit","Mixed limit","Short deck","All-in or fold","Show hands","Two boards","Double bomb","Run it twice","House · Flop","House · Streets","House · One bet"]
var style=NL
const Protection=preload("res://protection.gd")
var offers=[]
var contracts=[]
var reserve=0
var rates=[]
var quoted=0
var reveal=false
var show_equity=false
var pace_runout=false
var running_out=false
var house_cards=[]
var actions_left=[]
var raises=0

func min_players():
	return 1 if style>=FLOP else 2

static func capacity(id,protect=0):
	# A second run needs room for two boards and both sets of burns.
	if id<DOUBLE and protect==Protection.TWO:return 10 if id==SHORT else 18
	if id==SHORT:return 14
	if id in [DOUBLE,BOMB,TWICE]:return 18
	return 21 if id>=FLOP else 22

static func settings_capacity(settings):
	return capacity(settings.style,0 if settings.freezeout else settings.get("protect",0))

func stop_runout():
	if phase==quoted or style>=FLOP:return false
	if not rules.protect and not show_equity and not pace_runout:return false
	var prior=quoted
	quoted=phase
	reveal=true
	if phase>=2 and style<DOUBLE and rules.protect!=Protection.TWO:
		if phase==2 or prior<2 or rules.protect==Protection.COVER:
			if calculate():return true
		elif pace_runout:
			var hands={}
			for j in live():hands[j]=seats[j].cards
			rates=Protection.evaluate(hands,board,split_pots(live()),short_pack(),0,0,stakes).rates
	if pace_runout:
		turn=-1
		running_out=true
		return true
	return false

func run_next():
	if not running_out or offers:return false
	running_out=false
	advance(dealer)
	return true

func calculate():
	var hands={}
	for j in live():hands[j]=seats[j].cards.duplicate()
	var data=Protection.evaluate(hands,board,split_pots(live()),short_pack(),rules.protect,rules.fee,stakes)
	rates=data.rates
	offers=data.offers
	reveal=true
	if offers.is_empty():return false
	turn=-1
	return true

func decide(i,accept,n=0):
	if not offers or offers[0].seat!=i:return false
	var o=offers[0]
	if accept:
		if o.mode==Protection.COVER:
			var q=Protection.quote(o,n)
			if q.is_empty():return false
			o.merge(q)
			o.index=board.size()
		contracts.append(o)
		note_player(seats[i],"锁定 EV %d"%o.credit if o.mode==2 else "保费 %d"%o.cost,"EV locked %d"%o.credit if o.mode==2 else "Premium %d"%o.cost)
	offers.pop_front()
	if offers.is_empty():advance(dealer)
	return true

func deal_street(all_in):
	var twice=style in [DOUBLE,BOMB] or ((style==TWICE or rules.protect==Protection.TWO) and all_in)
	if twice and board_b.is_empty():board_b=board.duplicate()
	super.deal_street(all_in)
	if twice:
		deck.pop_back()
		for k in (3 if phase==2 else 1):board_b.append(deck.pop_back())

func short_pack():
	return style==SHORT

func fixed():
	return style==FIXED or (style==MIXED and int(maxi(0,hand-1)/8)%2==0)

func unit():
	return stakes*(2 if phase>=3 else 1)

func minimum():
	if fixed():return target+unit() if target*2>=unit() else unit()
	return super.minimum()

func ceiling_for(i):
	var p=seats[i]
	var stack=p.chips+p.bet
	if fixed():return mini(stack,minimum())
	if style==POT:
		var pool=seats.reduce(func(sum,s):return sum+s.total,0)
		return mini(stack,target+pool+target-p.bet)
	return stack

func can_raise(i):
	if style>=FLOP:return false
	if not fixed():return super.can_raise(i)
	var p=seats[i]
	return raises<4 and (p.last<0 or (target-p.last)*2>=unit()) and live().any(func(j):return j!=i and seats[j].chips>0)

func act(i,op,n=0):
	if i<0 or i!=turn:return false
	if offers or running_out:return false
	if style>=FLOP:return House.act(self,i,op)
	if style==SHOVE and op=="call" and can_raise(i) and seats[i].chips+seats[i].bet>target:return false
	if op=="raise":
		if n>ceiling_for(i) or (style==SHOVE and n!=ceiling_for(i)):return false
	var street=phase
	var flags=seats[i].get("flags",{})
	var pays=target>seats[i].bet
	var opportunity=pre_raises==1 and can_raise(i) and ceiling_for(i)>target
	var full=op=="raise" and (n-target)*2>=unit()
	if not super.act(i,op,n):return false
	if street==1:
		if pays and op=="call" or op=="raise":flags.vpip=true
		if opportunity:flags.chance=true
		if op=="raise":
			flags.pfr=true
			if opportunity:flags.three=true
			pre_raises+=1
	if street!=phase:raises=0
	elif full:raises+=1
	return true

func post_blinds(ids):
	raises=1
	if style>=FLOP:
		House.begin(self,ids)
	elif style==BOMB:
		small=-1
		big=-1
		for i in ids:
			put(i,stakes*2)
			seats[i].bet=0
		note("第 %d 手 · 炸弹底池 前注 %d"%[hand,stakes*2],"Hand %d · Bomb ante %d"%[hand,stakes*2])
		phase=2
		target=0
		deal_street(false)
		advance(dealer)
	elif short_pack():
		small=-1
		big=dealer
		for i in ids:
			put(i,stakes/2)
			seats[i].bet=0
		put(dealer,stakes)
		note("第 %d 手 · 前注 %d · 庄盲 %d"%[hand,stakes/2,stakes],"Hand %d · Ante %d · Button %d"%[hand,stakes/2,stakes])
		advance(dealer)
	else:super.post_blinds(ids)

# Single-table event. All state is serializable for the existing solo checkpoint.
var freezeout=true # Tournament flag retained for existing saves.
var event_limit=0
var limit=-1 # -1 = unlimited
var level_ms=300000
var elapsed_ms=0
var level_index=0
var base_bb=0
var champion=-1
var field_size=0
const FACTORS=[1,2,3,4,6,8,10,12,16,20,30,40,60,80,100,150,200,300,400,600,800,1000,1500,2000,3000,4000,6000,8000,10000,15000,20000,30000,40000,60000]

func configure(settings):
	style=clampi(settings.get("style",NL),NL,CHOICE)
	freezeout=settings.get("freezeout",true) and style<FLOP
	limit=settings.get("limit",-1)
	event_limit=clampi(settings.get("event_limit",0),0,6)
	rules=Structure.read(settings)
	if freezeout or style>=DOUBLE:rules.protect=0
	level_ms=settings.get("minutes",5)*60000

func locked():
	return freezeout and hand>0

func late_open():
	return locked() and champion<0 and blind_index()<rules.late and not addon_done

func post_ante():
	if not freezeout or not rules.bba or level_index+1<rules.bba:return
	var p=seats[big]
	p.ante=mini(stakes,p.chips)
	p.chips-=p.ante
	p.total+=p.ante
	if p.chips==0:p.status="全下"
	note_player(p,"大盲前注 %d"%p.ante,"BBA %d"%p.ante)

func sit(n,key):
	if locked() and not late_open() and not seats.any(func(p):return p.key==key):return -1
	var i=super.sit(n,key)
	if i>=0 and not seats[i].has("invested"):
		if locked():
			for other in seats:
				if other.get("place",0)>1:other.place+=1
			field_size+=1
			entries+=1
			seats[i].status="下手入局"
		seats[i].merge({"buybacks":0,"entries":0,"bank":60,"invested":buy,"place":0,"out_hand":0,"played":0,"won":0,"cashed":0,"retired":false})
	return i

func left(p):
	return maxi(0,(mini(event_limit,rules.quota) if rules.quota else event_limit)-p.get("buybacks",int(p.invested/buy)-1))

func can_rebuy(p):
	if freezeout:return phase==5 and p.get("pending",false) and not p.place
	return not freezeout and phase in [0,5] and not p.retired and p.chips<entry() and (limit<0 or p.invested<(limit+1)*buy)

func entry():
	return stakes*[3,5,6][style-FLOP] if style>=FLOP else 1

func cash_out(p):
	if freezeout or phase!=5 or p.retired:return false
	p.cashed=p.chips
	p.chips=0
	p.retired=true
	p.ready=false
	note_player(p,"离桌结算 %+d"%(p.cashed-p.invested+p.get("cover_balance",0)),"Cashed out %+d"%(p.cashed-p.invested))
	return true

func rebuy(p):
	if not can_rebuy(p):return false
	if freezeout:
		match p.get("choice","rebuy"):
			"entry":
				p.entries=p.get("entries",0)+1
				entries+=1
				p.bank=60
				p.managed=false
				p.missed=0
			"addon":p.added=true
			_:p.buybacks=p.get("buybacks",int(p.invested/buy)-1)+1
		p.topup=p.get("topup",0)+buy
		p.pending=false
	p.invested+=buy
	p.chips+=buy
	p.ready=true
	note_player(p,"重新买入 %d · 累计 %d"%[buy,p.invested],"Rebuy %d · Invested %d"%[buy,p.invested])
	return true

func participants():
	if locked():return range(seats.size()).filter(func(i):return seats[i].chips>0)
	return super.participants().filter(func(i):return seats[i].chips>=entry())

func rotate_blinds(ids):
	if not freezeout or big<0 or short_pack():
		super.rotate_blinds(ids)
		return
	# The big blind always moves to the next surviving player. The previous
	# BB can leave a dead small blind, except heads-up, where the button pays.
	var previous=big
	big=nxt(big,ids)
	if ids.size()==2:
		dealer=nxt(big,ids)
		small=dealer
	else:
		dealer=small if small>=0 else previous
		small=previous if previous in ids else -1

func blind_index():
	return mini(int(elapsed_ms/level_ms),FACTORS.size()-1)

func start():
	if phase not in [0,5] or champion>=0 or waiting_rebuy() or break_left>0:return false
	var ids=participants()
	if ids.size()<min_players() or (freezeout and hand==0 and ids.size()!=seats.size()):return false
	if ids.size()>capacity(style,rules.protect):return false
	offers=[]
	shown=0
	pre_raises=0
	contracts=[]
	rates=[]
	reveal=false
	quoted=0
	if hand==0:
		base_bb=stakes
		field_size=ids.size()
		entries=field_size
	if freezeout:
		level_index=blind_index()
		var next_bb=base_bb*FACTORS[level_index]
		if stakes!=next_bb:
			stakes=next_bb
			note("升盲 %d / %d"%[stakes/2,stakes],"Blinds up %d / %d"%[stakes/2,stakes])
	for p in seats:
		p.flags={}
		p.cover_open=p.get("cover_balance",0)
		p.topup=0
		p.skip_break=false
	for i in ids:
		seats[i].played+=1
		if seats[i].played%10==0:seats[i].bank=mini(60,seats[i].get("bank",60)+15)
		seats[i].start_stack=seats[i].chips
	if not super.start():return false
	for p in seats:
		if p.place>1:p.status="淘汰"
	return true

func settle():
	super.settle()
	Protection.settle(self)
	for p in seats:
		if not freezeout and p.online and p.chips>=entry() and not p.retired and not p.get("away",false):p.ready=true
	for i in winners:seats[i].won+=1
	if not freezeout:return
	if level_index<rules.cutoff:
		for p in seats:
			if p.place or p.chips*100>buy*rules.threshold or not p.get("played",0):continue
			if left(p)>0:offer_buy(p,"rebuy")
			elif p.chips==0 and p.get("entries",0)<rules.reentry:offer_buy(p,"entry")
	if not waiting_rebuy():finish_choices()

func offer_buy(p,kind):
	p.pending=true
	p.choice=kind
	p.status={"entry":"重新报名","addon":"等待增购","rebuy":"等待补码"}[kind]
	if p.bot:rebuy(p)

func finish_choices():
	rank_busted()
	if champion>=0:return
	if rules.addon and not addon_done and blind_index()>=rules.cutoff:
		addon_done=true
		for p in seats:
			if p.chips>0:offer_buy(p,"addon")
	if rules.rest and elapsed_ms>=(breaks+1)*rules.rest*60000:
		breaks=int(elapsed_ms/(rules.rest*60000))
		break_left=300000

func skip_break(p):
	if not break_left or p.place or p.get("skip_break",false):return false
	p.skip_break=true
	if seats.all(func(s):return s.bot or s.place or not s.online or s.get("skip_break",false)):break_left=0
	return true

func waiting_rebuy():
	return freezeout and seats.any(func(p):return p.get("pending",false))

func resolve_rebuy(p,accept):
	if not freezeout or not can_rebuy(p):return false
	if accept and not rebuy(p):return false
	p.pending=false
	p.status="已补码" if accept else "已放弃"
	if not waiting_rebuy():finish_choices()
	return true

func rank_busted():
	var remaining=seats.filter(func(p):return p.chips>0).size()
	var busted=seats.filter(func(p):return p.chips==0 and not p.place)
	busted.sort_custom(func(a,b):
		if rules.ties and a.start_stack==b.start_stack:
			return posmod(seats.find(a)-dealer-1,seats.size())<posmod(seats.find(b)-dealer-1,seats.size())
		return a.start_stack>b.start_stack)
	var place=remaining+1
	for i in busted.size():
		var p=busted[i]
		if rules.ties or (i and p.start_stack!=busted[i-1].start_stack):place=remaining+i+1
		p.place=place
		p.out_hand=hand
		p.status="淘汰"
		note_player(p,"淘汰 · 第 %d 名"%place,"Out · #%d"%place)
	if remaining==1:
		champion=participants()[0]
		seats[champion].place=1
		note_player(seats[champion],"比赛冠军","Champion")
		prizes()

# Separate event points: never add prizes to the playable chip stacks.
func prizes():
	prize_pool=seats.reduce(func(total,p):return total+p.invested,0)
	var weights=[100] if field_size<4 else [70,30] if field_size<7 else [50,30,20]
	var remaining=prize_pool
	var amounts=[]
	for j in weights.size():
		var n=int(prize_pool*weights[j]/100)
		amounts.append(n)
		remaining-=n
	amounts[0]+=remaining
	for p in seats:p.reward=0
	for rank in range(1,weights.size()+1):
		var tied=seats.filter(func(p):return p.place==rank)
		if tied.is_empty():continue
		var total=0
		for j in range(rank-1,mini(rank-1+tied.size(),amounts.size())):total+=amounts[j]
		for j in tied.size():tied[j].reward=int(total/tied.size())+int(j<total%tied.size())

func can_show(i):
	return i>=0 and phase==5 and style<FLOP and style!=SHOW and live()==[i] and i in winners and seats[i].cards.size()==2 and shown!=3

func show_cards(i,mask):
	if mask not in [1,2,3] or not can_show(i) or (mask|shown)==shown:return false
	shown|=mask
	note_player(seats[i],"主动亮牌","Shows cards")
	return true

func view(i):
	var v=super.view(i)
	v.style=style
	v.session=session
	v.prize_pool=prize_pool
	v.can_show=can_show(i)
	v.shown=shown
	if shown and phase==5 and live().size()==1:
		var winner=live()[0]
		if winner!=i:
			v.seats[winner].cards=[]
			for k in 2:v.seats[winner].cards.append(seats[winner].cards[k] if shown&(1<<k) else -1)
	v.rules=rules.duplicate()
	v.rates=rates.duplicate(true)
	v.quoted=quoted
	v.running_out=running_out
	v.reserve=reserve
	v.offer=offers[0].duplicate(true) if offers else {}
	if reveal:
		for j in live():v.seats[j].cards=seats[j].cards.duplicate()
	v.base_bb=base_bb if base_bb else stakes
	v.break_left=break_left
	v.entries=entries
	v.late_open=late_open()
	v.event_limit=event_limit
	v.waiting_rebuy=waiting_rebuy()
	v.board_b=board_b.duplicate()
	v.entry=entry()
	v.fixed=fixed()
	v.ceiling=ceiling_for(i) if i==turn and i>=0 else 0
	if style==SHOW and phase==5:
		for j in seats.size():v.seats[j].cards=seats[j].cards.duplicate()
	if style>=FLOP:
		v.house_cards=house_cards.duplicate() if phase==5 else []
		v.house_actions=House.options(self,i) if i==turn and i>=0 else []
	v.merge({"freezeout":freezeout,"limit":limit,"level_ms":level_ms,"elapsed_ms":elapsed_ms,"level_index":level_index,
		"champion":champion,"small":small,"big":big,"locked":locked(),"field_size":field_size})
	for p in v.seats:
		p.can_rebuy=can_rebuy(p)
		p.left=left(p)
		p.bank=p.get("bank",60)
	return v
