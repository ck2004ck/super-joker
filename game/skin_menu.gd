extends RefCounted

# Each preview uses the real game renderer; no thumbnail textures or network state.
static func controls(t):
	var skins=t.skins
	var names=t.tr2(skins.CN,skins.EN)
	var levels=t.tr2(["关闭","轻闪","璀璨"],["Off","Subtle","Brilliant"])
	t.btn(t.tr2("四色牌","Four colors") if t.four_color else t.tr2("经典双色","Two colors"),642,53,205,51,change.bind(t,{"four_color":not t.four_color}),t.JADE,19)
	var next_fx=(t.cfg.sparkle+1)%3
	t.btn(t.tr2("闪光  /  ","Glints  /  ")+levels[t.cfg.sparkle],859,53,268,51,change.bind(t,{"sparkle":next_fx}),t.SKY if t.cfg.sparkle else t.PANE,19)
	for i in skins.KEYS.size():
		var key=skins.KEYS[i]
		var x=147+i%2*502
		var y=120+int(i/2)*226
		var n=t.cfg[key]
		t.btn("‹",x+188,y+10,53,48,change.bind(t,{key:posmod(n-1,names.size())}),t.PANE,30)
		t.btn(names[n],x+249,y+10,161,48,change.bind(t,{key:(n+1)%names.size()}),t.INK,19)
		t.btn("›",x+418,y+10,53,48,change.bind(t,{key:(n+1)%names.size()}),t.PANE,30)
	for n in names.size():
		var preset={}
		var same=true
		for key in skins.KEYS:
			preset[key]=n
			if t.cfg[key]!=n:same=false
		t.btn(names[n],236+137*n,602,126,53,change.bind(t,preset),t.GOLD if same else t.PANE,19)
	t.btn(t.tr2("返回设置","Settings"),936,602,191,53,t.go.bind("settings"),t.RED,21)

static func change(t,selection):
	for key in selection:
		t.prefs.set_value("options",key,selection[key])
	if t.prefs.save(t.prefs_path)!=OK:
		for key in selection:t.prefs.set_value("options",key,t.cfg[key])
		t.notify(t.tr2("外观保存失败","Could not save appearance"))
		return
	t.cfg.merge(selection,true)
	t.skins.configure(t.cfg)
	t.four_color=t.cfg.four_color
	t.clear_ui()
	controls(t)

static func paint(t):
	var skins=t.skins
	t.box(110,35,1060,655,t.NIGHT,14)
	t.box(115,34,1050,643,t.INK,12)
	t.label(t.tr2("皮肤工坊","Skins"),149,93,34,t.GOLD)
	var paused=not t.cfg.motion or t.cfg.eco
	var note=t.tr2("本机自动保存","Saved on this device")
	if paused and t.cfg.sparkle:note=t.tr2("动态背景已关或省电中 · 闪光暂停","Glints paused · Motion off or Eco")
	t.mid(note,299,88,336,17,t.DIM)
	var categories=t.tr2(["扑克","麻将","中国象棋","国际象棋"],["Cards","Mahjong","Xiangqi","Chess"])
	for i in 4:
		var x=147+i%2*502
		var y=120+int(i/2)*226
		t.box(x,y,482,215,t.NIGHT,9)
		t.label(categories[i],x+18,y+43,23,t.CREAM)
		preview(t,i,x+241,y+135)
	t.label(t.tr2("整套","Set"),153,637,22,t.GOLD)

static func preview(t,index,x,y):
	match index:
		0:
			for i in 5:t.card([12,24,38,47,-1][i],x+(i-2)*90,y,0.94)
		1:
			for i in 5:t.tile_art([4,16,25,31,32][i],x+(i-2)*87,y,1.12)
		2:
			var skin=t.skins.xiangqi
			t.box(x-225,y-64,450,128,skin.wood,6)
			for side in [-1,1]:
				t.draw_line(Vector2(x-186,y+side*31),Vector2(x+186,y+side*31),skin.grid,2)
			for i in 7:
				var px=x+(i-3)*62
				t.draw_line(Vector2(px,y-31),Vector2(px,y+31),skin.grid,2)
				if i!=3:t.chess_ui.draw_piece(t,Vector2(px,y-31),-[3,5,4,2,1,2,7][i])
				if i!=2:t.chess_ui.draw_piece(t,Vector2(px,y+31),[7,3,4,1,2,5,6][i],i==3)
		3:
			var skin=t.skins.chess
			for i in 7:
				for j in 2:
					var p=Vector2(x+(i-3)*64,y+j*64-32)
					t.draw_rect(Rect2(p-Vector2(32,32),Vector2(64,64)),skin.shade if (i+j)%2 else skin.light)
					var token=[[-3,-5,-4,-2,-1,0,-6],[6,0,2,1,4,5,3]][j][i]
					if token:t.chess_ui.western_piece(t,p,token,i==3 and j==0)
