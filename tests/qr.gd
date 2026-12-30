extends "lan_ui.gd"
func run():
	var t=game()
	t.cfg.motion=false
	t.enter_lobby()
	t.switch_tab(true)
	for invalid in ["https://example.org","8.8.8.8","127.0.0.1","172.32.1.2","10.1.0.1:123","192.168.1.1\n","10.0.0.01","::1"]:
		t.scan_result("qr:"+invalid)
		assert(not t.dialog.visible and not t.net.joining)
	for ip in ["10.1.2.3","192.168.255.254","172.16.1.101"]:
		t.scan_result("qr:"+ip)
		assert(t.dialog.visible and not t.net.joining and t.fields.addr.text==ip)
		await click(t,"取消")
		if "--fixture" in OS.get_cmdline_user_args():
			var code=preload("res://address_code.gd").encode(ip)
			var img=Image.create(290,290,false,Image.FORMAT_L8)
			img.fill(Color.WHITE)
			for y in 21:
				for x in 21:
					if code[y][x]:img.fill_rect(Rect2i(40+x*10,40+y*10,10,10),Color.BLACK)
			assert(img.save_png(ProjectSettings.globalize_path("res://../build/qrcheck/"+ip+".png"))==OK)
	print("PASS LAN QR: private address allowlist, explicit confirmation, cancel")
	quit()
