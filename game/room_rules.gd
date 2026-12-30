extends RefCounted
const Catalog=preload("res://catalog.gd")
const H=preload("res://holdem.gd")
const BUY=[1000,2000,5000,10000,1500,3000,20000]
const STAKES=[10,20,50,100]
const TIME=[30,15,60,90]
const LEVELS=[1,2,3,5,10,15]
const REBUYS=[-1,1,2,3]

static func read(room,id):
	var g=room.g
	var d={"id":id,"buy":g.buy,"bb":g.base_bb if room.game_id==0 and g.base_bb else g.stakes,
		"timer":g.timer,"cap":Catalog.MAX[id],"region":0,"clock":0,"side":0,"undo":false,
		"event_limit":0,"freezeout":true,"minutes":5,"limit":-1,"style":0}
	if id==0:d.merge(H.Structure.read(g.rules if room.game_id==0 else {}))
	if id!=room.game_id:
		if id==0 and g.seats.size()==1:
			d.freezeout=false
			d.style=H.FLOP
			d.cap=H.capacity(d.style)
		return d
	d.cap=g.cap
	if id==0:
		d.event_limit=g.event_limit
		d.freezeout=g.freezeout
		d.minutes=int(g.level_ms/60000)
		d.limit=g.limit
		d.style=g.style
	elif id==9:d.region=room.region
	elif id>=10:
		d.clock=g.clock_mode
		d.side=g.preferred
		d.undo=g.takebacks
	return d

static func styles(count,event):
	return range(H.FLOP if event else H.CN.size()).filter(func(i):
		return count<=H.capacity(i) and (count>=2 or i>=H.FLOP))

static func fits(id,count):
	return not styles(count,false).is_empty() if id==0 else Catalog.allowed(id,count)

static func caps(d,count):
	var maximum=H.capacity(d.style) if d.id==0 else Catalog.MAX[d.id]
	if d.id==0 and not d.freezeout and d.get("protect",0)==3 and d.style<7:maximum=mini(10 if d.style==H.SHORT else 18,maximum)
	var minimum=1 if d.id==0 and d.style>=H.FLOP else Catalog.MIN[d.id]
	return range(maximum,maxi(minimum,count)-1,-1).filter(func(n):
		return d.id==0 or Catalog.allowed(d.id,n))

static func valid(d,count,old):
	if d.id not in Catalog.OPEN or d.buy not in BUY or d.bb not in STAKES or d.timer not in TIME:return false
	if d.id!=old.id and not fits(d.id,count):return false
	if d.id==0:
		if d.style not in range(H.CN.size()) or (d.freezeout and d.style>=H.FLOP):return false
		if d.get("event_limit",0) not in range(7):return false
		for k in H.Structure.VALUES:
			if d.get(k,H.Structure.VALUES[k][0]) not in H.Structure.VALUES[k]:return false
		if d.minutes not in LEVELS or d.limit not in REBUYS:return false
		if d.id!=old.id or d.style!=old.style or d.freezeout!=old.freezeout:
			if d.style not in styles(count,d.freezeout):return false
	if d.id==9 and (d.region not in range(Catalog.REGIONS.size()) or (d.region!=old.region and count!=4)):return false
	if d.id>=10 and (d.clock not in range(4) or d.side not in range(3)):return false
	return d.cap in caps(d,count)
