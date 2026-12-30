extends Node2D
const CREAM=Color("fff8e9")
const GOLD=Color("ffb934")
const SKY=Color("1698ef")
const RED=Color("fa4b42")
const DIM=Color("c5d4cf")
const INK=Color("303d40")
const NIGHT=Color("19282b")
const PANE=Color("526567")
const JADE=Color("26865b")
var skins=preload("res://skins.gd").new()
var four_color=true
func ink(s):
	return skins.poker.suits[s if four_color else s%2]
const SUITS=[
["0001000","0011100","0111110","1111111","1111111","1101011","0001000","0011100"],
["01010","11111","11111","01110","00100"],
["0011100","0011100","0001000","1101011","1111111","1101011","0001000","0011100"],
["00100","01110","11111","11111","01110","00100"]]
var face=SystemFont.new()
var ui=Theme.new()
var retro=true
func init_style():
	face.font_names=PackedStringArray(["Microsoft YaHei","PingFang SC","Hiragino Sans GB","Noto Sans CJK SC","Droid Sans Fallback","Arial"])
	face.font_weight=800
	if OS.get_name() in ["macOS","iOS"]:
		face.font_names=PackedStringArray(["PingFang SC","Hiragino Sans GB","Heiti SC","Arial Unicode MS","Helvetica Neue"])
		face.font_weight=600
	face.antialiasing=TextServer.FONT_ANTIALIASING_NONE
	ui.default_font=face
	ui.default_font_size=20

func box(x,y,w,h,col,b=4):
	draw_rect(Rect2(x+b,y,w-2*b,h),col)
	draw_rect(Rect2(x,y+b,w,h-2*b),col)

func label(s,x,y,size=20,col=CREAM,w=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(face,Vector2(x,y),translate_ui(str(s)),align,w,size,col)

func translate_ui(s):
	return s

func mid(s,x,y,w,size=20,col=CREAM):
	label(s,x,y,size,col,w,HORIZONTAL_ALIGNMENT_CENTER)

func pixels(rows,x,y,k,col):
	for j in rows.size():
		for i in rows[j].length():
			if rows[j][i]=="1":draw_rect(Rect2(x+i*k,y+j*k,k,k),col)

var bg=ColorRect.new()
var paint=ShaderMaterial.new()
func install_background():
	bg.size=Vector2(1280,720)
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bg.z_index=-5
	paint.shader=preload("res://ink.gdshader")
	bg.material=paint
	add_child(bg)

func sky():
	paint.set_shader_parameter("lobby",get("menu"))

func suit(s,x,y,k):
	var pattern=SUITS[s]
	pixels(pattern,x-pattern[0].length()*k/2.0,y-pattern.size()*k/2.0,k,ink(s))

func card(c,x,y,scale_card=1.0,angle=0.0,lit=false,flip=1.0,dim=false):
	var skin=skins.poker
	draw_set_transform(Vector2(x,y),angle,Vector2(scale_card*flip,scale_card))
	box(-42,-54,90,124,Color("101e2177"),6)
	if lit:box(-49,-66,98,132,GOLD,8)
	box(-45,-62,90,124,skin.rim,6)
	box(-45,-62,90,120,skin.paper,6)
	draw_rect(Rect2(-38,-62,76,2),skin.paper.lightened(0.28))
	var gleam=not dim and scale_card>=0.6 and flip>=0.94
	var slot=c+roundi(x/24.0)
	if gleam and c>=0:skins.sheen(self,41,56,skin.foil,slot,lit or scale_card>1.3)
	if c<0:
		box(-40,-57,80,110,skin.back)
		for j in 8:
			for i in 5:
				var px=-37+15*i
				var py=-53+13*j
				if skins.deck_id==0:pixels(["010","101","010"],px,py,3,skin.thread)
				elif (i+j)%2:pixels(["010","111","010"],px,py,3,skin.thread)
				else:draw_rect(Rect2(px+3,py+3,3,3),skin.foil)
		box(-24,-26,48,48,skin.foil)
		box(-22,-24,44,44,skin.seal)
		pixels(skins.MARKS[skins.deck_id],-14,-16,4,skin.foil)
		if gleam:skins.sheen(self,38,51,skin.foil,slot,lit or scale_card>1.3)
	elif c>=52:
		var col=ink(1 if c==53 else 0)
		for k in 5:label("JOKER"[k],-42,-40+18*k,16,col)
		pixels(["100010001","110111011","111111111","011111110","001111100"],-21,-17,5,col)
		box(-14,12,31,6,skin.back if skins.deck_id!=2 else skin.foil)
	else:
		var s=int(c/13)
		var a=["2","3","4","5","6","7","8","9","10","J","Q","K","A"][int(c)%13]
		var col=ink(s)
		var rank=int(c)%13+2
		for k in 2:
			draw_set_transform(Vector2(x,y),angle+k*PI,Vector2(scale_card*flip,scale_card))
			mid(a,-44,-36,25,17 if rank==10 else 21,col)
			suit(s,-34,-24,2)
		draw_set_transform(Vector2(x,y),angle,Vector2(scale_card*flip,scale_card))
		if rank==14:
			suit(s,0,0,7)
		elif rank>10:
			box(-23,-45,46,86,skin.rim)
			box(-21,-43,42,82,skin.seal if s%2 else skin.back)
			for h in [-1,1]:
				pixels(["100010001","110111011","111111111","011111110","011111110"],-18,h*29-10,4,skin.foil)
			box(-18,-19,36,36,skin.paper)
			suit(s,0,-1,4)
		else:
			var rows=[0] if rank<4 else [-1,1]
			for dx in rows:
				for dy in ([-1,1] if rank<6 else ([-1,0,1] if rank<9 else [-1,-0.33,0.33,1])):
					suit(s,dx*14,dy*40-2,2 if rank>=7 and s%2==0 else 3)
			if rank in [3,5,9]:suit(s,0,-2,2 if rank==9 and s%2==0 else 3)
			if rank in [7,8,10]:suit(s,0,-25,2 if s%2==0 else 3)
			if rank in [8,10]:suit(s,0,21,2 if s%2==0 else 3)
	if dim:box(-45,-62,90,124,Color("15292f75"),6)
	elif gleam:skins.shimmer(self,Vector2(37,-56),skin.foil,slot,lit or scale_card>1.3)
	draw_set_transform(Vector2.ZERO)

# Shared block highlights for the card table and both boards.
func spark(p,r,col=GOLD):
	p=p.round()
	draw_rect(Rect2(p-Vector2.ONE*(r+2),Vector2.ONE*(2*r+4)),NIGHT)
	draw_rect(Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),col)

func brackets(p,r,col=GOLD):
	for dx in [-1,1]:
		for dy in [-1,1]:
			var corner=(p+Vector2(dx,dy)*r).round()
			for d in [Vector2(dx,0),Vector2(0,dy)]:
				draw_line(corner+d*3,corner-d*13,NIGHT,8)
				draw_line(corner+d*2,corner-d*11,col,4)

func chip(x,y,col=RED):
	for k in 3:
		draw_circle(Vector2(x,y-k*3),13,INK)
		draw_circle(Vector2(x,y-k*3),11,col)
	for k in 6:
		var v=Vector2.RIGHT.rotated(k*PI/3)
		draw_line(Vector2(x,y-6)+v*7,Vector2(x,y-6)+v*11,CREAM,3)
	draw_circle(Vector2(x,y-6),5,INK)

func style(c,depth=4):
	var a=StyleBoxFlat.new()
	a.bg_color=c
	a.set_corner_radius_all(9)
	a.shadow_color=Color(0.04,0.1,0.1,0.6)
	a.shadow_offset=Vector2(0,3)
	a.shadow_size=2
	a.border_width_bottom=depth
	a.border_color=c.darkened(0.39)
	a.content_margin_left=10
	a.content_margin_right=10
	return a

func logo(caption="好友牌桌"):
	var t=Time.get_ticks_msec()/1000.0 if paint.get_shader_parameter('motion') else 0.0
	for j in 4:
		var x=104+120*j
		var y=163+6*sin(2*t+j*1.2)+absf(j-1.5)*10
		draw_set_transform(Vector2(x,y),0.065*(j-1.5),Vector2(4,4))
		for d in [Vector2(0,3),Vector2(0,1),Vector2.ZERO]:
			draw_string_outline(face,Vector2(-13,9)+d,"超级小丑"[j],HORIZONTAL_ALIGNMENT_CENTER,26,25,3,NIGHT)
			draw_string(face,Vector2(-13,9)+d,"超级小丑"[j],HORIZONTAL_ALIGNMENT_CENTER,26,25,GOLD if d==Vector2.ZERO and j<2 else (CREAM if d==Vector2.ZERO else (RED if j<2 else SKY)))
	draw_set_transform(Vector2.ZERO)
	box(127,245,311,43,NIGHT,6)
	mid("S U P E R   J O K E R",127,275,311,21,CREAM)
	card(-1,171,433,1.71,-0.35)
	card(12,277,403+sin(t*2)*4,1.83,-0.064)
	card(25,394,431,1.73,0.26)
	box(98,586,369,58,NIGHT,7)
	mid(caption,98,624,369,24,CREAM)
func title_art():
	var t=Time.get_ticks_msec()*0.001 if paint.get_shader_parameter("motion") else 0.0
	var bob=sin(t*1.8)*5
	card(-1,525,336+bob,1.62,-0.38+0.023*cos(t))
	card(25,755,336-bob,1.62,0.38-0.023*cos(t))
	draw_set_transform(Vector2(640,323+bob),-0.07+0.04*sin(t),Vector2(1.94,1.94))
	jester_card()
	draw_set_transform(Vector2.ZERO)
	title_letters(t)

func jester_card(mood=0):
	box(-41,-55,91,125,Color("10242b99"),6)
	box(-45,-61,90,126,Color("b6bcb4"),6)
	box(-45,-62,90,123,CREAM,6)
	box(-39,-56,78,111,NIGHT,4)
	box(-37,-54,74,107,Color("204550"),3)
	for k in 7:
		for j in 5:
			pixels(["010","101","010"],-34+j*15,-50+k*15,2,Color("315866"))
	var sprite=[
		"........y........",
		".......yyy.......",
		"...rr..bbb..bb...",
		"..rrrr.bbb.bbbb..",
		".rr.rrrrrbbbb.bb.",
		".r..rrrrrbbbb..b.",
		"y...yyyyyyyyy...y",
		"...ywwwwwwwwwy...",
		"...wwnnwwwnnww...",
		"...wwwnwwwnwww...",
		"....wrwwywwrw....",
		"....wwnwwwnww....",
		".....wwnnnww.....",
		"...bb.wwwww.rr...",
		"....bbbbyrrrr....",
		".....y..r..y.....",
		"........y........"]
	if mood<0:
		sprite[9]="...wwnnwwwnnww..."
		sprite[10]="...wbwwwwwwwbw..."
		sprite[11]="....wwwnnnwww...."
		sprite[12]="....wwnwwwnww...."
	elif mood>0:
		sprite[9]="...wnwwnwnwwnw..."
		sprite[10]="...wwwwwwwwwww..."
	var palette={"r":RED,"b":SKY,"y":GOLD,"w":CREAM,"n":NIGHT}
	for y in sprite.size():
		for x in sprite[y].length():
			var ch=sprite[y][x]
			if ch!=".":draw_rect(Rect2(-34+x*4,-34+y*4,4,4),palette[ch])
	mid("J  O  K  E  R",-36,48,72,10,GOLD)

func title_letters(t):
	for j in 4:
		var x=640+(j-1.5)*148
		var y=133+absf(j-1.5)*13+sin(t*2+j)*3
		draw_set_transform(Vector2(x,y),(j-1.5)*0.067,Vector2(5.6,5.6))
		for d in [3,2,1,0]:
			var col=(GOLD if j<2 else CREAM) if not d else (Color("be3632") if j<2 else Color("147aae"))
			if d in [3,0]:draw_string_outline(face,Vector2(-13,9+d),"超级小丑"[j],HORIZONTAL_ALIGNMENT_CENTER,26,25,3,NIGHT)
			draw_string(face,Vector2(-13,9+d),"超级小丑"[j],HORIZONTAL_ALIGNMENT_CENTER,26,25,col)
	draw_set_transform(Vector2.ZERO)
	for pt in [Vector2(366,297),Vector2(894,365),Vector2(426,421),Vector2(933,284)]:
		pixels(["00100","00100","11111","00100","00100"],pt.x,pt.y,3+sin(t*2+pt.x),GOLD)

