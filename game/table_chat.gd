extends "res://dialog.gd"

const NAMES=["开心","大笑","惊讶","哭哭","生气","比心"]
const EN=["Smile","Haha","Wow","Cry","Angry","Love"]
const EYES=[
	["011000110","100101001","000000000"],
	["000000000","011000110","100101001"],
	["011000110","011000110","000000000"],
	["111000111","010000010","020000020"],
	["100000001","011000110","001000100"],
	["101000101","111000111","010000010"]]
const MOUTHS=[
	["010000010","001111100","000000000"],
	["011111110","001111100","000111000"],
	["000111000","000101000","000111000"],
	["020111020","021000120","020000020"],
	["000111000","001000100","000000000"],
	["010000010","001111100","000000000"]]
var icons=[]
var entry:LineEdit
var history:RichTextLabel
var toast_until=0
var host

func setup(t):
	super.setup(t)
	host=t
	t.net.chat_received.connect(received)
	for i in NAMES.size():
		var img=Image.create(52,52,false,Image.FORMAT_RGBA8)
		for y in 13:
			for x in 13:
				if Vector2(x-6,y-6).length()>6.4:continue
				var ink=RED if i==4 else GOLD
				if x>=2 and x<11 and y>=3 and y<=9 and y!=6:
					var bit=EYES[i][y-3][x-2] if y<6 else MOUTHS[i][y-7][x-2]
					if bit=="1":ink=RED if i==5 and y<6 else NIGHT
					if bit=="2":ink=SKY
				img.fill_rect(Rect2i(4*x,4*y,4,4),ink)
		icons.append(ImageTexture.create_from_image(img))

func open():
	var t=host
	if not t.net.active or t.net.mode!="LAN":return
	t.sliding=false
	toast_until=0
	present(t,t.tr2("牌桌聊天","Table chat"),"",[],dismiss)
	holder.get_child(0).position=Vector2(346,-238)
	history=RichTextLabel.new()
	history.position=Vector2(-380,-165)
	history.size=Vector2(760,210)
	history.scroll_following=true
	history.add_theme_font_override("normal_font",t.face)
	history.add_theme_font_size_override("normal_font_size",19)
	holder.add_child(history)
	render_history()
	for i in icons.size():
		var b=button(t,t.tr2(NAMES,EN)[i],-384+i*130,62,118,send.bind("",i),PANE,16)
		b.icon=icons[i]
		b.add_theme_constant_override("icon_max_width",35)
	entry=t.field("chat","","",0,0,610,t.net.CHAT_LENGTH)
	t.fields.erase("chat")
	entry.reparent(holder,false)
	entry.position=Vector2(-384,143)
	entry.placeholder_text=t.tr2("输入消息，最多 60 字","Type a message · 60 characters")
	entry.text_submitted.connect(send)
	button(t,t.tr2("发送","Send"),238,141,146,submit,JADE,20)
	if not OS.has_feature("mobile"):entry.grab_focus()

func submit():
	send(entry.text)

func send(text,icon=-1):
	if icon<0 and host.net.clean_chat(text).is_empty():return
	if host.net.send_chat(text,icon):dismiss()
	else:host.notify(host.tr2("发送太快，请稍后再试","Slow down and try again"))

func received(_message):
	if visible:render_history()
	else:toast_until=Time.get_ticks_msec()+3200

func render_history():
	history.clear()
	if host.net.messages.is_empty():
		history.add_text(host.tr2("只有本房间的玩家能收到消息。","Only players in this room receive messages."))
	for m in host.net.messages:
		history.push_color(GOLD)
		history.add_text(m.sender+"  ")
		history.pop()
		if m.icon>=0:history.add_image(icons[m.icon],30,30)
		else:history.add_text(m.chat)
		history.newline()

func toast():
	if host.net.messages.is_empty() or Time.get_ticks_msec()>=toast_until:return
	var m=host.net.messages.back()
	var canvas=host.overlay
	canvas.draw_rect(Rect2(360,77,560,48),Color("152427ed"))
	canvas.draw_string(face,Vector2(372,108),m.sender,HORIZONTAL_ALIGNMENT_LEFT,150,18,GOLD)
	if m.icon>=0:canvas.draw_texture_rect(icons[m.icon],Rect2(534,81,40,40),false)
	else:canvas.draw_string(face,Vector2(532,108),m.chat,HORIZONTAL_ALIGNMENT_LEFT,376,18,CREAM)

func _draw():
	box(-420,-258,840,518,NIGHT,15)
	box(-412,-250,824,502,INK,12)
	mid(heading,-312,-203,624,30,GOLD)
	box(-392,-176,784,230,NIGHT,8)
	mid(host.tr2("仅同桌可见 · 对局继续计时","Room only · Turn timer stays on"),-376,231,752,17,DIM)
