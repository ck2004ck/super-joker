extends RefCounted

const Apple=preload("res://apple_bridge.gd")
const TEXTURES=[null,preload("res://landscapes/moon.png"),preload("res://landscapes/harbor.png"),preload("res://landscapes/aurora.png")]
const CUSTOM=4
const SHADE=[0.22,0.42,0.62]
const LIMIT=24*1024*1024
var path="user://table-background.jpg"
var photo:Texture2D
var pending=""
var next_poll=0
var request_at=0
var picker:FileDialog

func configure(t):
	t.cfg.wall=clampi(int(t.cfg.wall),0,CUSTOM)
	t.cfg.shade=clampi(int(t.cfg.shade),0,SHADE.size()-1)
	if FileAccess.file_exists(path):
		var img=decode(path)
		if img:photo=ImageTexture.create_from_image(img)
	if t.cfg.wall==CUSTOM and not photo:t.cfg.wall=0

static func crop(size,area):
	var visible=area/maxf(area.x/size.x,area.y/size.y)
	return Rect2((size-visible)/2.0,visible)

func paint(t):
	var id=t.cfg.wall
	t.bg.visible=id==0
	if not id:return
	var texture=photo if id==CUSTOM else TEXTURES[id]
	if not texture:return
	var area=t.surface.grow(1)
	t.draw_texture_rect_region(texture,area,crop(texture.get_size(),area.size))
	t.draw_rect(area,Color(0.02,0.055,0.09,SHADE[t.cfg.shade]))

func save(t,key,value):
	var before=t.cfg[key]
	t.prefs.set_value("options",key,value)
	if t.prefs.save(t.prefs_path)!=OK:
		t.prefs.set_value("options",key,before)
		t.notify(t.tr2("无法保存偏好","Could not save setting"))
		return false
	t.cfg[key]=value
	return true

func open(t):
	t.sliding=false
	t.felt.peeking=false
	if t.net.mode=="SOLO":t.net.solo_paused=true
	show_quick(t)

func close(t):
	t.dialog.dismiss()
	for b in t.panel.get_children():
		if b.has_meta("sound"):b.text=t.translate_ui("开声" if t.muted else "静音")
	if not t.menu and t.net.mode=="SOLO":t.net.solo_paused=false

func show_quick(t):
	var k=3 if t.game_id==11 else 2 if t.game_id==10 else 1 if t.game_id==9 else 0
	var key=t.skins.KEYS[k]
	var names=t.tr2(t.skins.CN,t.skins.EN)
	var areas=t.tr2(["扑克","麻将","中国象棋","国际象棋"],["Cards","Mahjong","Xiangqi","Chess"])
	var rows=[
		[t.tr2("总音量","Master")+"  ·  %d%%"%(t.cfg.volume*25),modify.bind(t,"volume",(t.cfg.volume+1)%5),t.JADE],
		[t.tr2("取消静音","Unmute") if t.muted else t.tr2("一键静音","Mute"),modify.bind(t,"mute",not t.muted),t.PANE],
		[t.tr2("分类音效与试听","Sound mixer"),t.sfx.settings.bind(t,show_quick.bind(t)),t.SKY],
	]
	if t.sfx.touch.supported():rows.append([t.sfx.touch.label(t),modify.bind(t,"buzz",0),t.JADE])
	rows.append([areas[k]+"  ·  "+names[t.cfg[key]],modify.bind(t,key,(t.cfg[key]+1)%names.size()),t.SKY])
	if k==0:rows.append([t.tr2("四色牌","Four colors") if t.four_color else t.tr2("经典双色","Two colors"),modify.bind(t,"four_color",not t.four_color),t.JADE])
	rows.append([t.tr2("闪光","Glints")+"  ·  "+t.tr2(["关","轻闪","璀璨"],["Off","Subtle","Bright"])[t.cfg.sparkle],modify.bind(t,"sparkle",(t.cfg.sparkle+1)%3),t.PANE])
	rows.append([t.tr2("更换背景","Backgrounds"),gallery.bind(t),t.GOLD])
	var note=t.tr2("单机已暂停 · 仅在本机保存","Solo paused · Saved on this device") if t.net.mode=="SOLO" else t.tr2("联机计时继续 · 仅在本机生效","Online timers keep running · Local settings only")
	t.dialog.present_grid(t,t.tr2("局内设置","Table settings"),note,rows,2,close.bind(t))
	t.dialog.local_options=true

func modify(t,key,value):
	match key:
		"mute":t.muted=value
		"buzz":t.sfx.touch.cycle(t)
		_:
			if not save(t,key,value):return
			if key=="volume":t.muted=false
	t.four_color=t.cfg.four_color
	t.skins.configure(t.cfg)
	t.sfx.configure(t.cfg,t.muted)
	if key=="volume":t.sfx.play("raise")
	show_quick(t)

func gallery(t):
	var d=t.dialog
	var back=d.dismiss if t.menu else show_quick.bind(t)
	var note=t.tr2("仅保存在本机 · 居中裁切 · 不会分享给其他玩家","Saved locally · Center crop · Never shared with other players")
	d.present_grid(t,t.tr2("更换背景","Backgrounds"),note,[],2,back)
	d.local_options=true
	var names=t.tr2(["经典","月照青山","暮港灯火","极光雪岭","我的照片"],["Classic","Moonrise","Dusk harbor","Aurora","My photo"])
	for i in 5:
		var x=-461+i*186
		var b=d.button(t,names[i],x,10,177,choose.bind(t,i),t.GOLD if i==t.cfg.wall else t.PANE,18)
		var preview=TextureRect.new()
		preview.size=Vector2(167,112)
		preview.position=Vector2(5,5)
		preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.position.y=-137
		b.size.y=181
		for style in ["normal","pressed","hover","focus"]:
			b.get_theme_stylebox(style).content_margin_top=116
		b.add_child(preview)
		if i==0:
			var classic=ColorRect.new()
			classic.material=t.paint
			classic.size=preview.size
			classic.mouse_filter=Control.MOUSE_FILTER_IGNORE
			preview.add_child(classic)
		elif i==CUSTOM and not photo:
			var plus=Label.new()
			plus.text="+"
			plus.add_theme_font_size_override("font_size",48)
			plus.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			plus.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			plus.size=preview.size
			preview.add_child(plus)
		else:preview.texture=photo if i==CUSTOM else TEXTURES[i]
	var brightness=t.tr2(["明亮","柔和","深色"],["Bright","Soft","Dark"])
	d.button(t,t.tr2("亮度","Light")+"  ·  "+brightness[t.cfg.shade],-461,81,304,shade.bind(t),t.PANE,19).disabled=t.cfg.wall==0
	d.button(t,t.tr2("从设备选图","Choose photo"),-145,81,300,pick.bind(t),t.SKY,19).disabled=not pending.is_empty()
	d.button(t,t.tr2("移除本机副本","Remove copy"),167,81,290,remove.bind(t),t.RED,18).disabled=not photo

func shade(t):
	save(t,"shade",(t.cfg.shade+1)%SHADE.size())
	gallery(t)

func choose(t,i):
	if i==CUSTOM and not photo:
		pick(t)
		return
	save(t,"wall",i)
	gallery(t)

func remove(t):
	var clear=func():
		if DirAccess.remove_absolute(path)==OK:
			if t.cfg.wall==CUSTOM:save(t,"wall",0)
			photo=null
		else:t.notify(t.tr2("移除失败","Could not remove copy"))
		gallery(t)
	t.dialog.present(t,t.tr2("移除照片背景？","Remove photo?"),t.tr2("只删除游戏内的副本，原图保留。","Only the game's copy will be removed."),[[t.tr2("取消","Cancel"),gallery.bind(t),t.PANE],[t.tr2("移除","Remove"),clear,t.RED]],gallery.bind(t))
	t.dialog.local_options=true

func pick(t):
	if not pending.is_empty():return
	pending=Crypto.new().generate_random_bytes(6).hex_encode()
	request_at=Time.get_ticks_msec()
	if OS.get_name()=="iOS":
		if not Apple.send("photo",{"id":pending}):complete(t,"error")
		return
	if OS.get_name()=="Android" and t.net.discovery.android and Engine.has_singleton("AndroidRuntime"):
		t.net.discovery.android.pickBackground(Engine.get_singleton("AndroidRuntime").getActivity())
		return
	picker=FileDialog.new()
	picker.access=FileDialog.ACCESS_FILESYSTEM
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	picker.use_native_dialog=true
	picker.title=t.tr2("选择背景图片","Choose background")
	picker.filters=PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; PNG, JPEG, WebP"])
	picker.file_selected.connect(func(selected):complete(t,"ok",selected),CONNECT_ONE_SHOT)
	picker.canceled.connect(func():complete(t,"cancel"),CONNECT_ONE_SHOT)
	t.add_child(picker)
	picker.popup_centered_ratio(0.8)

func tick(t):
	if pending.is_empty() or is_instance_valid(picker):return
	var now=Time.get_ticks_msec()
	if now<next_poll:return
	next_poll=now+250
	if OS.get_name()=="iOS":
		var response=Apple.read("photo",pending)
		if response:complete(t,response.state,OS.get_cache_dir().path_join("sj-image.jpg"),true)
	elif OS.get_name()=="Android":
		var state=t.net.discovery.android.backgroundStatus()
		if state!="pending":
			if state in ["error","cancel"]:complete(t,state)
			else:complete(t,"ok",state,true)
	if now-request_at>180000 and pending!="":complete(t,"error")

func complete(t,state,file="",temporary=false):
	if is_instance_valid(picker):
		picker.queue_free()
		picker=null
	pending=""
	var img=decode(file) if state=="ok" else null
	if temporary and file and FileAccess.file_exists(file):DirAccess.remove_absolute(file)
	if state=="cancel" or not t.dialog.local_options:return
	if not img:
		t.notify(t.tr2("无法读取图片，请换一张较小的 JPG 或 PNG","Choose a smaller JPG or PNG"))
		return
	var edge=maxi(img.get_width(),img.get_height())
	if edge>2048:
		var size=Vector2(img.get_size())*2048.0/edge
		img.resize(maxi(1,roundi(size.x)),maxi(1,roundi(size.y)),Image.INTERPOLATE_BILINEAR)
	var tmp=path+".new.jpg"
	if img.save_jpg(tmp,0.93)!=OK or DirAccess.rename_absolute(tmp,path)!=OK:
		t.notify(t.tr2("无法保存图片","Could not save picture"))
		return
	photo=ImageTexture.create_from_image(img)
	choose(t,CUSTOM)

static func decode(file):
	var f=FileAccess.open(file,FileAccess.READ)
	if not f or f.get_length()<12 or f.get_length()>LIMIT:return null
	var bytes=f.get_buffer(f.get_length())
	var img=Image.new()
	var result=ERR_INVALID_DATA
	if bytes.slice(0,8).hex_encode()=="89504e470d0a1a0a":result=img.load_png_from_buffer(bytes)
	elif bytes[0]==255 and bytes[1]==216:result=img.load_jpg_from_buffer(bytes)
	elif bytes.slice(8,12).get_string_from_ascii()=="WEBP":result=img.load_webp_from_buffer(bytes)
	if result!=OK or img.is_empty():return null
	return img

