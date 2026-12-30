extends RefCounted

# Project the three visible faces of a small cube into the existing pixel canvas.
# Opposite faces total seven; the first number on each row faces the player at rest.
const SIDES=[[1,2,3],[2,3,1],[3,1,2],[4,1,5],[5,3,6],[6,2,4]]
const DOTS=[[],[4],[0,8],[0,4,8],[0,2,6,8],[0,2,4,6,8],[0,2,3,5,6,8]]
const LENGTH=1.84
const HIT=0.32
var elapsed=LENGTH
var pair=[]
var moving=false

func observe(t,previous,v):
	if v.game_id!=9 or v.phase in [0,5] or v.river:
		elapsed=LENGTH
		return
	# An empty previous state means resume / reconnect, not a new deal.
	if previous.get("game_id")!=9 or previous.get("phase") not in [0,5]:return
	var values=v.get("dice",[])
	if values.size()!=2 or not values.all(func(pip):return int(pip) in range(1,7)):return
	pair=[int(values[0]),int(values[1])]
	moving=t.cfg.motion and not t.cfg.eco
	elapsed=0.0

func tick(t,dt):
	if elapsed>=LENGTH:return
	if t.menu or t.covered:
		elapsed=LENGTH
		return
	if moving and elapsed<HIT and elapsed+dt>=HIT and dt<0.5:
		var cue="" if t.current.auto or t.current.get("paused",false) else "capture"
		t.sfx.paired("dice",cue)
	elapsed+=dt

static func flat(p):
	return Vector2(p.x,p.y)

static func cube(t,point,size,number,angles):
	var rotation=Basis.from_euler(angles)
	var axes=[rotation.z,rotation.x,rotation.y]
	var faces=SIDES[number-1]
	for i in 3:
		var normal=axes[i]
		if absf(normal.z)<0.005:continue
		var value=faces[i]
		if normal.z<0:
			normal=-normal
			value=7-value
		var origin=point+flat(normal)*size*0.5
		var a=flat(axes[(i+1)%3])*size/64.0
		var b=flat(axes[(i+2)%3])*size/64.0
		t.draw_set_transform_matrix(Transform2D(a,b,origin))
		face(t,value,normal)
	t.draw_set_transform(Vector2.ZERO)

static func face(t,value,normal):
	var shade=clampf(0.28-0.28*normal.z+0.1*normal.y+0.06*normal.x,0,0.42)
	var ivory=Color("fff5dc").darkened(shade)
	t.box(-32,-32,64,64,Color("936d53").darkened(shade),4)
	t.box(-30,-30,60,60,ivory,4)
	t.draw_rect(Rect2(-24,-30,48,3),ivory.lightened(0.6))
	t.draw_rect(Rect2(-24,26,48,3),ivory.darkened(0.13))
	var color=Color("d32735") if value in [1,4] else Color("182a43")
	var r=10 if value==1 else 6
	for j in DOTS[value]:
		var x=(j%3-1)*16-r
		var y=(int(j/3)-1)*16-r
		t.box(x,y+1,2*r,2*r,Color("fffef1").darkened(shade),2)
		t.box(x,y-1,2*r,2*r,color.darkened(shade),2)
		t.draw_rect(Rect2(x+2,y+1,4,2),color.lightened(0.35))

static func hop(age):
	if age<0:return 0.0
	if age<HIT:return 59*sin(PI*age/HIT)
	if age<0.54:return 26*sin(PI*(age-HIT)/0.22)
	if age<0.70:return 9*sin(PI*(age-0.54)/0.16)
	return 0.0

func paint(t):
	if elapsed>=LENGTH or t.covered:return
	var size=1.0-smoothstep(1.52,LENGTH,elapsed) if moving else 1.0
	for i in 2:
		var side=2*i-1
		var age=elapsed-i*0.067 if moving else 1.0
		if age<0:continue
		var turns=pow(1.0-clampf(age/0.72,0.0,1.0),1.6)
		var lift=hop(age)
		var p=Vector2(640+side*(54+174*turns),312+11*side+30*turns)
		var spin=Vector3(-0.24+turns*TAU*1.5,side*(0.19+turns*TAU),side*(0.15-turns*4.8))
		t.box(p.x-36*size,p.y+27*size,76*size,19*size,Color(0.03,0.11,0.13,0.5-lift*0.005),5*size)
		cube(t,p-Vector2(0,lift),66*size,pair[i],spin)
		if moving and t.skins.strength and age>=0.67 and age<1.18:
			var pulse=sin((age-0.67)/0.51*PI)
			t.skins.star(t,p+Vector2(side*36,-29),t.GOLD,pulse,1.32)
			t.skins.star(t,p+Vector2(-side*27,26),t.CREAM,pulse,0.7)
	if not moving or elapsed>=0.8 and elapsed<1.58:
		t.box(571,370,138,33,t.NIGHT,6)
		t.mid(t.tr2("合计  %d 点","Total  %d")%(pair[0]+pair[1]),571,394,138,18,t.GOLD)
